import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/services/auth_storage_services.dart';
import 'package:sportify_amateur/core/services/convocations_service.dart';
import 'package:sportify_amateur/core/services/sport_events_service.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:sportify_amateur/models/sport_event.dart';

class ParticipationResponseActions extends StatefulWidget {
  final SportEvent event;
  final String? status;
  final VoidCallback? onChanged;
  final bool useConvocationApi;
  final bool compact;

  const ParticipationResponseActions({
    super.key,
    required this.event,
    this.status,
    this.onChanged,
    this.useConvocationApi = false,
    this.compact = false,
  });

  @override
  State<ParticipationResponseActions> createState() =>
      _ParticipationResponseActionsState();
}

class _ParticipationResponseActionsState
    extends State<ParticipationResponseActions> {
  final _events = SportEventsService();
  final _convocations = ConvocationsService();
  bool _busy = false;

  String? get _status => widget.status ?? widget.event.myParticipationStatus;

  bool get _pending =>
      _status == null || _status == 'pending' || _status == 'no_response';

  bool get _canChange {
    if (widget.event.status == SportEventStatus.cancelled) return false;
    if (widget.event.isPast) return false;
    return true;
  }

  Future<String?> _askDeclineReason() async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('No voy a ir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '¿Confirmás que no vas a ir? El cuerpo técnico va a recibir el aviso.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Motivo (opcional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('No voy a ir'),
          ),
        ],
      ),
    );
    final reason = controller.text.trim();
    controller.dispose();
    if (ok != true) return null;
    return reason;
  }

  Future<void> _submit(String status, {String? notes}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (widget.useConvocationApi) {
        if (status == 'confirmed') {
          await _convocations.confirmParticipation(
            widget.event.id,
            notes: notes,
          );
        } else if (status == 'declined') {
          await _convocations.declineParticipation(
            widget.event.id,
            notes: notes,
          );
        } else {
          await _convocations.undoParticipation(
            widget.event.id,
            notes: notes,
          );
        }
      } else {
        final userIdStr = await AuthStorageService().getUserId();
        final userId = int.tryParse(userIdStr ?? '');
        if (userId == null) {
          throw Exception('No se pudo identificar tu usuario');
        }
        await _events.updateParticipantResponse(
          widget.event.id,
          userId,
          status,
          notes: notes,
        );
      }
      widget.onChanged?.call();
      if (!mounted) return;
      final message = switch (status) {
        'confirmed' => 'Asistencia confirmada',
        'declined' => 'Avisamos que no vas a ir',
        _ => 'Volviste a pendiente',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ApiErrorMessages.from(e)),
          backgroundColor: KeepSyncColors.flare,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline() async {
    final reason = await _askDeclineReason();
    if (reason == null) return;
    await _submit('declined', notes: reason.isEmpty ? null : reason);
  }

  @override
  Widget build(BuildContext context) {
    if (!_canChange) return const SizedBox.shrink();

    if (_pending) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _decline,
              icon: const Icon(Icons.close),
              label: Text(widget.compact ? 'No voy' : 'No voy a ir'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: _busy ? null : () => _submit('confirmed'),
              icon: const Icon(Icons.check),
              label: const Text('Confirmo'),
            ),
          ),
        ],
      );
    }

    if (_status == 'confirmed') {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _busy ? null : () => _submit('pending'),
              child: const Text('Deshacer'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _decline,
              icon: const Icon(Icons.close),
              label: const Text('No voy a ir'),
            ),
          ),
        ],
      );
    }

    if (_status == 'declined') {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _busy ? null : () => _submit('pending'),
              child: const Text('Deshacer'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: _busy ? null : () => _submit('confirmed'),
              icon: const Icon(Icons.check),
              label: const Text('Confirmo'),
            ),
          ),
        ],
      );
    }

    return const SizedBox.shrink();
  }
}
