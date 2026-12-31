import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';

/// Estado de error para una pantalla o sección que no pudo cargar.
class ErrorStateView extends StatelessWidget {
  final Object? error;
  final String title;
  final VoidCallback? onRetry;

  const ErrorStateView({
    super.key,
    required this.error,
    this.title = 'No pudimos cargar la información',
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = ApiErrorMessages.from(error);
    final offline = message == ApiErrorMessages.connection ||
        message == ApiErrorMessages.coldStart;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
