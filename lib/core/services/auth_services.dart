import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:sportify_amateur/core/common/app_config.dart';
import 'package:sportify_amateur/core/common/dio_client.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:sportify_amateur/core/services/auth_storage_services.dart';
import 'package:sportify_amateur/core/services/biometric_auth_service.dart';
import 'package:sportify_amateur/core/services/notification_service.dart';
import 'package:sportify_amateur/core/services/push_registration_service.dart';
import 'package:sportify_amateur/core/services/team_service.dart';
import 'package:sportify_amateur/core/services/user_profile_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:provider/provider.dart';
import 'package:sportify_amateur/core/common/active_workspace_provider.dart';

class AuthService {
  //final String backendUrl = AppConfig.apiBaseUrl;
  static String get backendUrl => AppConfig.apiBaseUrl;
  final AuthStorageService storageService = AuthStorageService();
  final UserProfileService profileService = UserProfileService();
  final secureStorage = FlutterSecureStorage();
  final BiometricAuthService biometricService = BiometricAuthService.instance;
  final Dio _dio = DioClient.instance;

  Future<bool> signInWithGoogle() async {
    try {
      print('Inicia el proceso de autenticación con Google');
      print('kIsWeb: $kIsWeb');
      print('kDebugMode: $kDebugMode');
      print('backendUrl: $backendUrl');

      GoogleSignIn googleSignIn;

      if (kIsWeb) {
        // 🔑 En Web hay que pasar el clientId explícito
        googleSignIn = GoogleSignIn(
          clientId: AppConfig.googleClientId,
        );
      } else {
        // En Android/iOS se usa la configuración de Firebase/Google Console
        googleSignIn = GoogleSignIn();
      }

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      print('googleUser');
      if (googleUser == null) {
        // El usuario canceló el inicio de sesión
        return false;
      }

      print('Obtén el token de autenticación de Google');
      final googleAuth = await googleUser.authentication;

      // print(googleAuth);

      // Envía el token al backend
      final String finalUrl = kIsWeb ? 'http://localhost:3000' : backendUrl;
      print('URL final: $finalUrl/auth/google/token');
      final response = await http.post(
        Uri.parse('$finalUrl/auth/google/token'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'accessToken': googleAuth.accessToken,
        }),
      );

      if (response.statusCode == 200) {
        // Procesar la respuesta del backend y guardar tokens
        final data = json.decode(response.body);
        final token = data['accessToken'];
        final refreshToken = data['refreshToken'];
        final userId = data['userId'];
        final userName = data['userName'];
        final role = data['role'];

        // Guardar los tokens y datos del usuario en almacenamiento seguro
        await secureStorage.write(key: 'authToken', value: token);
        await secureStorage.write(key: 'refreshToken', value: refreshToken);
        await secureStorage.write(key: 'userId', value: userId.toString());
        await secureStorage.write(key: 'userName', value: userName);
        await secureStorage.write(key: 'role', value: role);

        print('Tokens guardados exitosamente');
        print('userId: $userId, userName: $userName, role: $role');

        await PushRegistrationService.instance.registerAfterLogin();
        NotificationService().startBackgroundSync();

        return true;
      } else {
        print('Error en autenticación con Google: ${response.body}');
        return false;
      }
    } catch (e, st) {
      print('Error en autenticación con Google: $e');
      print(st);
      return false;
    }
  }

  Future<bool> signInWithFacebook() async {
    try {
      final LoginResult result = await FacebookAuth.instance.login(
        permissions: ['public_profile'],
      );
      if (result.status == LoginStatus.success) {
        final response = await http.post(
          Uri.parse('$backendUrl/facebook-login'),
          body: jsonEncode({'token': result.accessToken!.tokenString}),
          headers: {'Content-Type': 'application/json'},
        );

        // Verifica si la respuesta del servidor es exitosa
        if (response.statusCode == 200) {
          return true; // Autenticación exitosa
        } else {
          print('Error en autenticación con Facebook: ${response.body}');
          return false; // Error en la autenticación
        }
      } else {
        print('Error en el inicio de sesión de Facebook: ${result.status}');
        return false; // El usuario canceló el inicio de sesión o hubo otro error
      }
    } catch (e) {
      print('Error en autenticación con Facebook: $e');
      return false; // Error en la solicitud
    }
  }

  static bool _isConnectionTimeout(DioException e) =>
      ApiErrorMessages.isColdStartLike(e);

  static String loginErrorMessage(Object error) {
    return ApiErrorMessages.from(error,
        fallback: 'No pudimos iniciar sesión. Intentá de nuevo.');
  }

  Future<bool> signInWithEmail(String email, String password) async {
    print('🔐 Iniciando login con email: $email');
    print('🌐 URL base configurada: ${_dio.options.baseUrl}');

    final payload = {
      'email': email.trim(),
      'password': password,
    };
    Response<dynamic> response;
    try {
      response = await _dio.post('/auth/login', data: payload);
    } on DioException catch (e) {
      if (_isConnectionTimeout(e)) {
        print('⏳ Cold start / red lenta; reintentando login…');
        await Future<void>.delayed(const Duration(seconds: 3));
        try {
          response = await _dio.post('/auth/login', data: payload);
        } on DioException catch (retryError) {
          throw AppException(loginErrorMessage(retryError));
        }
      } else {
        throw AppException(loginErrorMessage(e));
      }
    }

    print('📡 Respuesta del servidor: ${response.statusCode}');

    if (response.statusCode != 200) {
      throw const AppException('No pudimos iniciar sesión. Intentá de nuevo.');
    }

    final data = Map<String, dynamic>.from(response.data as Map);
    final token = data['accessToken']?.toString();
    final refreshToken = data['refreshToken']?.toString();
    if (token == null || token.isEmpty || refreshToken == null) {
      throw const AppException(ApiErrorMessages.badResponse);
    }

    await secureStorage.write(key: 'authToken', value: token);
    await secureStorage.write(key: 'refreshToken', value: refreshToken);
    await secureStorage.write(key: 'userId', value: '${data['userId']}');
    await secureStorage.write(key: 'userName', value: data['userName']?.toString());
    await secureStorage.write(key: 'role', value: data['role']?.toString());

    print('✅ Login OK — rol: ${data['role']}');

    try {
      await PushRegistrationService.instance.registerAfterLogin();
      NotificationService().startBackgroundSync();
    } catch (e) {
      print('FCM post-login (no bloquea): $e');
    }

    return true;
  }

  /// Desbloqueo rápido con huella / Face ID (cualquier rol).
  /// Devuelve false si se canceló la verificación; lanza [AppException]
  /// si la sesión venció o no hay conexión.
  Future<bool> tryBiometricUnlock() async {
    final userId = await storageService.getUserId();
    if (userId == null || !await storageService.hasSession()) {
      throw const AppException(ApiErrorMessages.sessionExpired,
          statusCode: 401);
    }
    if (!await biometricService.isEnabledForUser(userId)) return false;
    if (!await biometricService.authenticate()) return false;
    await storageService.renewToken();
    resumeSessionServices();
    return true;
  }

  void resumeSessionServices() {
    PushRegistrationService.instance.registerAfterLogin();
    NotificationService().startBackgroundSync();
  }

  Future<void> maybeOfferBiometricEnrollment(BuildContext context) async {
    if (!context.mounted) return;
    if (!await biometricService.isBiometricUnlockAvailable()) return;

    final userId = await storageService.getUserId();
    if (userId == null) return;
    if (await biometricService.isEnabledForUser(userId)) return;

    final types = await biometricService.availableBiometrics();
    final label = biometricService.biometricLabel(types);

    if (!context.mounted) return;
    final accept = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Activar $label?'),
        content: Text(
          'La próxima vez podés entrar más rápido sin escribir la contraseña.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Activar'),
          ),
        ],
      ),
    );
    if (accept == true) {
      await biometricService.setEnabledForUser(userId, true);
    }
  }

  Future<void> signOut() async {
    DioClient.sessionActive = false;
    try {
      await PushRegistrationService.instance.unregisterOnLogout();
    } catch (e) {
      debugPrint('FCM logout: $e');
    }
    NotificationService().disconnectOnLogout();
    await storageService.logout();
  }

  Future<Map<String, dynamic>> getProfile() async {
    try {
      final response = await _dio.get('/users/profile');
      return Map<String, dynamic>.from(response.data as Map);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<String?> getUserRole() async {
    final profile = await getProfile();
    return profile['role']?.toString();
  }

  /// Actualiza el rol local si el servidor reporta uno distinto (p. ej. tras fix en BD).
  Future<String?> syncStoredRoleFromServer() async {
    try {
      final profile = await profileService.getProfile();
      final serverRole = profile.role?.trim();
      if (serverRole == null || serverRole.isEmpty) {
        return await storageService.getRole();
      }
      final local = await storageService.getRole();
      if (local != serverRole) {
        await storageService.saveRole(serverRole);
      }
      return serverRole;
    } catch (_) {
      return await storageService.getRole();
    }
  }

  Future<Map<String, dynamic>> checkAuthStatus() async {
    try {
      if (!await storageService.hasSession()) {
        return {'isAuthenticated': false, 'needsOnboarding': false};
      }

      final profile = await profileService.getProfile();
      final completion = profile.profileCompletion;
      final onboardingDone = profile.estadoRegistro == 'completed';
      var role = profile.role?.trim();
      if (role == null || role.isEmpty) {
        role = await storageService.getRole();
      } else {
        final local = await storageService.getRole();
        if (local != role) {
          await storageService.saveRole(role);
        }
      }
      const staffRoles = {'dt', 'super_admin', 'manager', 'admin'};
      final isStaff = staffRoles.contains(role);
      final hasBasicIdentity = (profile.firstName?.trim().isNotEmpty ?? false) &&
          (profile.lastName?.trim().isNotEmpty ?? false);

      var hasTeams = false;
      var teamsUnknown = false;
      try {
        final teams = await TeamService().getMyTeams();
        hasTeams = teams.isNotEmpty;
      } catch (_) {
        teamsUnknown = true;
      }

      final isPlatformAdmin =
          role == 'super_admin' || role == 'manager' || role == 'admin';
      final skippedTeamSetup = await storageService.hasSkippedTeamSetup();

      var needsOnboarding = !onboardingDone && completion < 80;
      if (hasTeams) {
        needsOnboarding = false;
      } else if (hasBasicIdentity) {
        // Con nombre/apellido puede usar la app y completar perfil en /profile/info.
        needsOnboarding = false;
      }

      // Solo DT debe unirse con código; platform admin crea equipos desde Gestión.
      var needsTeamSetup =
          role == 'dt' && !hasTeams && !teamsUnknown && !skippedTeamSetup;

      return {
        'isAuthenticated': true,
        'needsOnboarding': needsOnboarding,
        'needsTeamSetup': needsTeamSetup,
        'isPlatformAdmin': isPlatformAdmin,
        'isStaffRole': isStaff,
        'profileCompletion': completion,
        'estadoRegistro': profile.estadoRegistro,
        'role': role,
      };
    } catch (e) {
      print('Error checking auth status: $e');
      final transient = ApiErrorMessages.statusOf(e) != 401 &&
          await storageService.hasSession();
      return {
        'isAuthenticated': false,
        'needsOnboarding': false,
        'transientError': transient,
        'error': ApiErrorMessages.from(e),
      };
    }
  }

  /// Navegación post-login/registro según onboarding y alta en equipo.
  Future<void> navigateAfterAuth(
    BuildContext context, {
    Map<String, dynamic>? status,
  }) async {
    final authStatus = status ?? await checkAuthStatus();
    if (!context.mounted) return;
    if (authStatus['isAuthenticated'] != true) {
      final transient = authStatus['transientError'] == true;
      throw AppException(
        transient
            ? (authStatus['error']?.toString() ?? ApiErrorMessages.connection)
            : ApiErrorMessages.sessionExpired,
        statusCode: transient ? null : 401,
      );
    }
    DioClient.sessionActive = true;
    if (authStatus['needsTeamSetup'] == true) {
      Navigator.pushReplacementNamed(context, '/staff-team-setup');
    } else if (authStatus['needsOnboarding'] == true) {
      Navigator.pushReplacementNamed(context, '/onboarding');
    } else {
      await maybeOfferBiometricEnrollment(context);
      if (!context.mounted) return;
      await context.read<ActiveWorkspaceProvider>().ensureResolved(context);
      if (!context.mounted) return;
      Navigator.pushReplacementNamed(context, '/dashboard');
    }
  }

  Future<bool> registerWithEmail({
    required String email,
    required String password,
    String? firstName,
    String? lastName,
  }) async {
    try {
      print('📝 Iniciando registro con email: $email');
      print('🌐 URL base configurada: ${_dio.options.baseUrl}');

      final response = await _dio.post('/auth/register', data: {
        'email': email,
        'password': password,
        if (firstName != null) 'firstName': firstName,
        if (lastName != null) 'lastName': lastName,
      });

      print('📡 Respuesta del servidor: ${response.statusCode}');

      if (response.statusCode == 201) {
        // Procesar la respuesta del backend y guardar tokens
        final data = Map<String, dynamic>.from(response.data as Map);
        final token = data['accessToken'];
        final refreshToken = data['refreshToken'];
        final userId = data['userId'];
        final userName = data['userName'];
        final role = data['role'];

        // Guardar los tokens y datos del usuario en almacenamiento seguro
        await secureStorage.write(key: 'authToken', value: token);
        await secureStorage.write(key: 'refreshToken', value: refreshToken);
        await secureStorage.write(key: 'userId', value: userId.toString());
        await secureStorage.write(key: 'userName', value: userName);
        await secureStorage.write(key: 'role', value: role);

        print('✅ Usuario registrado y tokens guardados exitosamente');
        print('👤 Nuevo usuario: $userName, Rol: $role');

        await PushRegistrationService.instance.registerAfterLogin();
        NotificationService().startBackgroundSync();

        return true;
      } else {
        print('❌ Error de registro: ${response.data}');
        return false;
      }
    } catch (e) {
      print('💥 Error en registro con Email: $e');
      throw AppException.from(e,
          fallback: 'No pudimos crear la cuenta. Intentá de nuevo.');
    }
  }
}
