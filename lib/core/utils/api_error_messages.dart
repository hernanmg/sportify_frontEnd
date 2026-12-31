import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';

/// Error con un mensaje listo para mostrar al usuario.
class AppException implements Exception {
  final String message;
  final int? statusCode;

  const AppException(this.message, {this.statusCode});

  factory AppException.from(Object error, {String? fallback}) {
    return AppException(
      fallback == null
          ? ApiErrorMessages.from(error)
          : ApiErrorMessages.from(error, fallback: fallback),
      statusCode: ApiErrorMessages.statusOf(error),
    );
  }

  @override
  String toString() => message;
}

/// Traduce cualquier error a un mensaje entendible en español.
class ApiErrorMessages {
  ApiErrorMessages._();

  static const generic = 'Algo salió mal. Intentá de nuevo.';

  static const coldStart =
      'El servidor está tardando en responder. Esperá unos segundos e intentá de nuevo.';

  static const connection =
      'No pudimos conectarnos. Revisá tu conexión a internet e intentá de nuevo.';

  static const sessionExpired =
      'Tu sesión venció. Volvé a iniciar sesión para continuar.';

  static const forbidden = 'No tenés permisos para hacer esto.';

  static const notFound =
      'No encontramos lo que buscabas. Puede que ya no exista.';

  static const server =
      'Tuvimos un problema en el servidor. Intentá de nuevo en unos minutos.';

  static const invalidData =
      'Hay datos incompletos o incorrectos. Revisalos e intentá de nuevo.';

  static const badResponse =
      'No pudimos leer la información recibida. Intentá de nuevo.';

  static bool isColdStartLike(DioException e) {
    return e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.connectionError;
  }

  static int? statusOf(Object? error) {
    if (error is DioException) return error.response?.statusCode;
    if (error is AppException) return error.statusCode;
    return null;
  }

  /// Falla transitoria de red o del servidor.
  static bool isTransient(Object? error) {
    if (error is TimeoutException) return true;
    if (error is DioException) {
      if (isColdStartLike(error)) return true;
      final status = error.response?.statusCode;
      if (status == null) return error.type != DioExceptionType.cancel;
      return status >= 500 || status == 429;
    }
    final text = error?.toString() ?? '';
    return text.contains(connection) ||
        text.contains(coldStart) ||
        text.contains(server) ||
        text.contains('SocketException') ||
        text.contains('ClientException');
  }

  static String from(Object? error, {String fallback = generic}) {
    if (error == null) return fallback;
    if (error is AppException) return error.message;
    if (error is DioException) return _fromDio(error, fallback);
    if (error is TimeoutException) return coldStart;
    if (error is FormatException || error is TypeError) return badResponse;
    if (error is PlatformException) {
      final code = error.code.toLowerCase();
      if (code.contains('denied') || code.contains('permission')) {
        return 'Falta un permiso. Habilitalo en los ajustes del teléfono.';
      }
      return fallback;
    }
    return _fromText(error.toString(), fallback);
  }

  static String _fromDio(DioException error, String fallback) {
    if (error.type == DioExceptionType.connectionError) return connection;
    if (isColdStartLike(error)) return coldStart;
    if (error.type == DioExceptionType.cancel) {
      return 'La operación se canceló.';
    }

    final status = error.response?.statusCode;
    if (status == null) {
      final inner = error.error;
      if (inner is AppException) return inner.message;
      if (inner is FormatException || inner is TypeError) return badResponse;
      return connection;
    }

    final path = error.requestOptions.path;
    final serverMessage = _serverMessage(error.response?.data);

    if (status == 401) {
      if (path.contains('/auth/login')) {
        return 'El email o la contraseña son incorrectos.';
      }
      // Versiones anteriores del servidor respondían 401 ante una clave errónea.
      if (serverMessage != null &&
          serverMessage.toLowerCase().contains('contraseña')) {
        return serverMessage;
      }
      return sessionExpired;
    }
    if (status >= 500) {
      return (status == 502 || status == 503 || status == 504)
          ? coldStart
          : server;
    }

    final readable = serverMessage == null ? null : _readable(serverMessage);
    if (readable != null) return readable;

    switch (status) {
      case 400:
      case 422:
        return invalidData;
      case 403:
        return forbidden;
      case 404:
        return notFound;
      case 409:
        return 'Ese dato ya existe o cambió mientras lo editabas. Actualizá e intentá de nuevo.';
      case 413:
        return 'El archivo es demasiado grande. Probá con uno más liviano.';
      case 429:
        return 'Hiciste demasiados intentos. Esperá un momento y probá de nuevo.';
    }
    return fallback;
  }

  static String? _serverMessage(dynamic data) {
    if (data is! Map) return null;
    final message = data['message'];
    if (message is List) {
      final parts = message.map((e) => e.toString().trim()).toList();
      return parts.isEmpty ? null : parts.join('\n');
    }
    final text = message?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  static final _technical = RegExp(
    r'(DioException|DioError|Exception\b|is not a subtype|Null check|NoSuchMethod|'
    r'Instance of|Bad state|RangeError|LateInitialization|status code|Status code|'
    r'\bmust be\b|\bmust not\b|\bshould not\b|\bshould be\b|^Cannot (GET|POST|PUT|PATCH|DELETE)|'
    r'Validation failed|duplicate key|violates|invalid input syntax|QueryFailed|'
    r'Cannot read|undefined|Unexpected|Failed to|<html|<!DOCTYPE|'
    r'^(Bad Request|Not Found|Conflict|Forbidden( resource)?|Internal server error|'
    r'Unauthorized|Too Many Requests|Payload Too Large|request entity too large)$|'
    r'^User (not authenticated|does not have)|Invalid (Google|Facebook|token)|'
    r'jwt |Token inválido|Refresh token|refreshToken|Database error)',
    caseSensitive: false,
  );

  /// Devuelve el texto si es apto para mostrar; si no, null.
  static String? _readable(String text) {
    final t = text.trim();
    if (t.isEmpty || t.length > 300) return null;
    if (_technical.hasMatch(t)) return null;
    // "Equipo con ID 12 no encontrado" -> "Equipo no encontrado"
    return t.replaceAll(RegExp(r'\s+con ID\s+\d+', caseSensitive: false), '');
  }

  static String _fromText(String raw, String fallback) {
    var text = raw.trim();
    while (text.startsWith('Exception: ')) {
      text = text.substring(11).trim();
    }
    if (text.isEmpty) return fallback;

    for (final known in const [sessionExpired, connection, coldStart, server]) {
      if (text.contains(known)) return known;
    }

    // Mensajes armados a mano con el error original adentro.
    if (RegExp(r'SocketException|ClientException|Failed host lookup|'
            r'connection error|XMLHttpRequest')
        .hasMatch(text)) {
      return connection;
    }
    if (RegExp(r'TimeoutException|timeout', caseSensitive: false)
            .hasMatch(text) &&
        text.contains('Exception')) {
      return coldStart;
    }
    if (RegExp(r'\bUnauthorized\b|status code of 401|Sesi[oó]n expirada')
        .hasMatch(text)) {
      return sessionExpired;
    }
    if (RegExp(r'status code of 403|Forbidden resource|required role')
        .hasMatch(text)) {
      return forbidden;
    }
    if (text.contains('status code of 404')) return notFound;
    if (RegExp(r'status code of 5\d\d|Internal server error').hasMatch(text)) {
      return server;
    }
    if (RegExp(r'is not a subtype|FormatException').hasMatch(text)) {
      return badResponse;
    }

    final inner = text.lastIndexOf('Exception: ');
    if (inner >= 0) {
      final tail = _readable(text.substring(inner + 11));
      if (tail != null) return tail;
    }

    final readable = _readable(text);
    if (readable != null) return readable;

    // "Error al guardar: <detalle técnico>" -> "Error al guardar."
    final cut = text.indexOf(':');
    if (cut > 0) {
      final head = _readable(text.substring(0, cut));
      if (head != null && !head.toLowerCase().contains('conexión')) {
        return '$head. Intentá de nuevo.';
      }
    }
    return fallback;
  }
}
