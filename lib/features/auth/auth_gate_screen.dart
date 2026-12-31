import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/services/auth_services.dart';
import 'package:sportify_amateur/core/services/auth_storage_services.dart';
import 'package:sportify_amateur/core/services/biometric_auth_service.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:sportify_amateur/widgets/keepsync_brand_logo.dart';

/// Arranque: sesión guardada y opcionalmente biometría antes del dashboard.
class AuthGateScreen extends StatefulWidget {
  const AuthGateScreen({super.key});

  @override
  State<AuthGateScreen> createState() => _AuthGateScreenState();
}

class _AuthGateScreenState extends State<AuthGateScreen> {
  final _auth = AuthService();
  final _storage = AuthStorageService();
  final _biometric = BiometricAuthService.instance;
  bool _unlocked = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    if (_error != null) setState(() => _error = null);
    try {
      await _bootstrapInner();
    } catch (e) {
      if (ApiErrorMessages.statusOf(e) == 401) {
        _goLogin(expired: true);
      } else {
        _showError(ApiErrorMessages.from(e));
      }
    }
  }

  Future<void> _bootstrapInner() async {
    final userId = await _storage.getUserId();
    if (!await _storage.hasSession()) {
      _goLogin(expired: userId != null);
      return;
    }

    if (!_unlocked &&
        userId != null &&
        await _biometric.isEnabledForUser(userId) &&
        await _biometric.isBiometricUnlockAvailable()) {
      // Da tiempo a que la app quede activa; iOS cancela Face ID si se pide antes.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (!await _biometric.authenticate()) {
        _goLogin();
        return;
      }
    }
    _unlocked = true;

    final status = await _auth.checkAuthStatus().timeout(
          const Duration(seconds: 100),
          onTimeout: () => {
            'isAuthenticated': false,
            'transientError': true,
            'error': ApiErrorMessages.coldStart,
          },
        );
    if (!mounted) return;
    if (status['isAuthenticated'] == true) {
      _auth.resumeSessionServices();
      await _auth.navigateAfterAuth(context, status: status);
    } else if (status['transientError'] == true) {
      _showError(status['error']?.toString() ?? ApiErrorMessages.connection);
    } else {
      _goLogin(expired: true);
    }
  }

  void _showError(String message) {
    if (mounted) setState(() => _error = message);
  }

  void _goLogin({bool expired = false}) {
    if (!mounted) return;
    Navigator.pushReplacementNamed(
      context,
      '/login',
      arguments: expired ? {'sessionExpired': true} : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KeepSyncColors.ink,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const KeepSyncBrandLogo.mark(height: 72),
              const SizedBox(height: 24),
              if (_error == null) ...[
                const CircularProgressIndicator(color: KeepSyncColors.volt),
                const SizedBox(height: 16),
                Text(
                  'Cargando KeepSync Sports…',
                  style: TextStyle(
                    color: KeepSyncColors.mutedDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else ...[
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _bootstrap,
                  style: FilledButton.styleFrom(
                    backgroundColor: KeepSyncColors.volt,
                    foregroundColor: KeepSyncColors.onVolt,
                  ),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
                TextButton(
                  onPressed: _goLogin,
                  child: const Text(
                    'Entrar con email y contraseña',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
