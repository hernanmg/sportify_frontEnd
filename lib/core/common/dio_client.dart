import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sportify_amateur/core/common/app_config.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';

enum SessionRefreshResult { renewed, expired, unavailable }

class DioClient {
  static String get backendUrl => AppConfig.apiBaseUrl;

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: backendUrl,
    // Render free tier puede tardar >30s en despertar (cold start).
    connectTimeout: const Duration(seconds: 90),
    receiveTimeout: const Duration(seconds: 60),
    headers: {'Content-Type': 'application/json'},
  ));
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  /// Se invoca una sola vez cuando la sesión ya no se puede renovar.
  static VoidCallback? onSessionExpired;

  /// Solo dentro de la app se redirige al login; en el arranque decide AuthGate.
  static bool sessionActive = false;

  static Future<SessionRefreshResult>? _refreshing;

  static bool _isPublicAuthPath(String path) {
    final p = path.split('?').first;
    const public = <String>{
      '/auth/login',
      '/auth/register',
      '/auth/refresh',
      '/auth/google/token',
    };
    return public.contains(p);
  }

  static void initialize() {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        if (!_isPublicAuthPath(options.path)) {
          var accessToken = await _storage.read(key: 'authToken');
          if (accessToken != null &&
              options.extra['auth_retry'] != true &&
              _isExpiring(accessToken)) {
            final result = await refreshSession();
            if (result == SessionRefreshResult.renewed) {
              accessToken = await _storage.read(key: 'authToken');
            } else if (result == SessionRefreshResult.unavailable) {
              return handler.reject(_friendly(DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              )));
            } else {
              _notifyExpired();
              return handler.reject(_friendly(DioException(
                requestOptions: options,
                type: DioExceptionType.badResponse,
                response: Response(
                  requestOptions: options,
                  statusCode: 401,
                ),
              )));
            }
          }
          if (accessToken != null && accessToken.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $accessToken';
          }
        }
        return handler.next(options);
      },
      onError: (error, handler) async {
        final failure = await _handleError(error, handler);
        if (failure != null) handler.next(_friendly(failure));
      },
    ));
  }

  /// Devuelve el error a propagar, o null si ya se resolvió con [handler].
  static Future<DioException?> _handleError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final opts = error.requestOptions;
    final status = error.response?.statusCode;
    final path = opts.path.split('?').first;
    if (_isPublicAuthPath(path)) return error;

    final isRead = opts.method.toUpperCase() == 'GET';
    final neverSent = error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.connectionError;

    // Un reintento ante cold start. Las escrituras solo si nunca llegaron.
    if (opts.extra['cold_start_retry'] != true &&
        ApiErrorMessages.isColdStartLike(error) &&
        (isRead || neverSent)) {
      await Future<void>.delayed(const Duration(seconds: 3));
      return _retryInto(opts, 'cold_start_retry', handler);
    }

    if (status != 401 || opts.extra['auth_retry'] == true) return error;

    final current = await _storage.read(key: 'authToken');
    final sent = opts.headers['Authorization'];
    final alreadyRenewed =
        current != null && sent != null && sent != 'Bearer $current';

    final result = alreadyRenewed
        ? SessionRefreshResult.renewed
        : await refreshSession();

    switch (result) {
      case SessionRefreshResult.renewed:
        return _retryInto(opts, 'auth_retry', handler);
      case SessionRefreshResult.unavailable:
        return DioException(
          requestOptions: opts,
          type: DioExceptionType.connectionError,
        );
      case SessionRefreshResult.expired:
        _notifyExpired();
        return error;
    }
  }

  static Future<DioException?> _retryInto(
    RequestOptions opts,
    String flag,
    ErrorInterceptorHandler handler,
  ) async {
    final data = opts.data;
    try {
      final response = await _dio.fetch<dynamic>(opts.copyWith(
        data: data is FormData ? data.clone() : data,
        extra: {...opts.extra, flag: true},
      ));
      handler.resolve(response);
      return null;
    } on DioException catch (e) {
      return e;
    }
  }

  static Dio get instance => _dio;

  /// Renueva la sesión. Las llamadas simultáneas comparten un único pedido.
  static Future<SessionRefreshResult> refreshSession() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  static Future<SessionRefreshResult> _doRefresh() async {
    final refreshToken = await _storage.read(key: 'refreshToken');
    if (refreshToken == null || refreshToken.isEmpty) {
      await _storage.delete(key: 'authToken');
      return SessionRefreshResult.expired;
    }
    try {
      final response = await _dio.post('/auth/refresh', data: {
        'refreshToken': refreshToken,
      });
      final data = response.data;
      final access = data is Map ? data['accessToken']?.toString() : null;
      final refresh = data is Map ? data['refreshToken']?.toString() : null;
      if (access == null || refresh == null) {
        return SessionRefreshResult.unavailable;
      }
      // Si el usuario cerró sesión mientras tanto, no la restauramos.
      if (await _storage.read(key: 'refreshToken') != refreshToken) {
        return SessionRefreshResult.unavailable;
      }
      await _storage.write(key: 'authToken', value: access);
      await _storage.write(key: 'refreshToken', value: refresh);
      final role = data['role']?.toString();
      if (role != null && role.isNotEmpty) {
        await _storage.write(key: 'role', value: role);
      }
      return SessionRefreshResult.renewed;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        await _storage.delete(key: 'authToken');
        await _storage.delete(key: 'refreshToken');
        return SessionRefreshResult.expired;
      }
      return SessionRefreshResult.unavailable;
    } catch (_) {
      return SessionRefreshResult.unavailable;
    }
  }

  static void _notifyExpired() {
    if (!sessionActive) return;
    sessionActive = false;
    onSessionExpired?.call();
  }

  static bool _isExpiring(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final exp = payload is Map ? payload['exp'] : null;
      if (exp is! num) return false;
      final now = DateTime.now().millisecondsSinceEpoch / 1000;
      return exp - now < 20;
    } catch (_) {
      return false;
    }
  }

  /// Reescribe el mensaje para que cualquier pantalla muestre texto legible.
  static DioException _friendly(DioException error) {
    final message = ApiErrorMessages.from(error);
    final response = error.response;
    if (response != null &&
        error.requestOptions.responseType == ResponseType.json) {
      final data = response.data;
      response.data = <String, dynamic>{
        if (data is Map) ...Map<String, dynamic>.from(data),
        'message': message,
      };
    }
    return _ReadableDioException(error, message);
  }
}

/// Mantiene el tipo DioException, pero su texto es apto para el usuario.
class _ReadableDioException extends DioException {
  _ReadableDioException(DioException source, String message)
      : super(
          requestOptions: source.requestOptions,
          response: source.response,
          type: source.type,
          error: source.error,
          stackTrace: source.stackTrace,
          message: message,
        );

  @override
  String toString() => message ?? ApiErrorMessages.generic;
}
