import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportify_amateur/core/common/app_config.dart';
import 'package:sportify_amateur/core/common/dio_client.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';

class AuthStorageService {
  final FlutterSecureStorage secureStorage = FlutterSecureStorage();
  //final String backendUrl = AppConfig.apiBaseUrl;
  static String get backendUrl => AppConfig.apiBaseUrl;
  // Guarda el token en almacenamiento
  Future<void> saveTokens(String accessToken, String refreshToken) async {
    // SharedPreferences prefs = await SharedPreferences.getInstance();
    // await prefs.setString("authToken", token);
    await secureStorage.write(key: 'authToken', value: accessToken);
    await secureStorage.write(key: 'refreshToken', value: refreshToken);
  }

  // Obtiene el token guardado
  Future<String?> getToken() async {
    // SharedPreferences prefs = await SharedPreferences.getInstance();
    // return prefs.getString("authToken");
    return await secureStorage.read(key: 'authToken');
  }

  // Borra el token guardado
  Future<void> clearStoredToken() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove("authToken");
  }

  Future<String?> _getRefreshToken() async {
    return await secureStorage.read(key: 'refreshToken');
  }

  static const _skippedTeamSetupKey = 'skipped_staff_team_setup';

  Future<void> setSkippedTeamSetup(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value) {
      await prefs.setBool(_skippedTeamSetupKey, true);
    } else {
      await prefs.remove(_skippedTeamSetupKey);
    }
  }

  Future<bool> hasSkippedTeamSetup() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_skippedTeamSetupKey) ?? false;
  }

  Future<void> logout() async {
    DioClient.sessionActive = false;
    await secureStorage.delete(key: 'authToken');
    await secureStorage.delete(key: 'refreshToken');
    await secureStorage.delete(key: 'role');
    await secureStorage.delete(key: 'userId');
    await secureStorage.delete(key: 'userName');
    await setSkippedTeamSetup(false);
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where(
      (k) =>
          k.startsWith('active_workspace_team_') ||
          k.startsWith('active_workspace_category_'),
    );
    for (final k in keys) {
      await prefs.remove(k);
    }
  }

  Future<Map<String, String>> getHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<bool> hasSession() async {
    final refreshToken = await _getRefreshToken();
    return refreshToken != null && refreshToken.isNotEmpty;
  }

  Future<void> renewToken() async {
    switch (await DioClient.refreshSession()) {
      case SessionRefreshResult.renewed:
        return;
      case SessionRefreshResult.expired:
        throw const AppException(ApiErrorMessages.sessionExpired,
            statusCode: 401);
      case SessionRefreshResult.unavailable:
        throw const AppException(ApiErrorMessages.connection);
    }
  }

  // Obtiene el rol del usuario guardado
  Future<String?> getRole() async {
    return await secureStorage.read(key: 'role');
  }

  Future<void> saveRole(String role) async {
    await secureStorage.write(key: 'role', value: role);
  }

  // Obtiene el userId guardado
  Future<String?> getUserId() async {
    return await secureStorage.read(key: 'userId');
  }

  // Obtiene el userName guardado
  Future<String?> getUserName() async {
    return await secureStorage.read(key: 'userName');
  }
}
