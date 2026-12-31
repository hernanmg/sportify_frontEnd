import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/services/team_captains_service.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';

/// Insignia de capitanía: "C" llena para el capitán y "C2"/"C3" con borde
/// para los suplentes.
class CaptainBadge extends StatelessWidget {
  final int rank;

  const CaptainBadge({super.key, required this.rank});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final first = rank == 1;
    final accent = rank == 2
        ? (isDark ? KeepSyncColors.codeKeyword : const Color(0xFF2448C8))
        : (isDark ? KeepSyncColors.codeString : const Color(0xFF9A4A00));

    return Tooltip(
      message: TeamCaptain.rankLabel(rank),
      child: Semantics(
        label: TeamCaptain.rankLabel(rank),
        excludeSemantics: true,
        child: Container(
          constraints: const BoxConstraints(minWidth: 24),
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: first ? KeepSyncColors.volt : accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(first ? 12 : 6),
            border: Border.all(
              color: first ? KeepSyncColors.onVoltMuted : accent,
              width: first ? 1 : 1.5,
            ),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              first ? 'C' : 'C$rank',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: first ? KeepSyncColors.onVolt : accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Resumen de la capitanía sobre la lista de buena fe.
class CaptaincySummary extends StatelessWidget {
  final TeamCaptaincy captaincy;
  final void Function(TeamCaptain captain)? onTap;

  const CaptaincySummary({super.key, required this.captaincy, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (captaincy.captains.isEmpty) {
      if (!captaincy.canManage) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            const CaptainBadge(rank: 1),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Elegí capitán, segundo y tercero desde el menú ⋮ de cada jugador.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                'Capitanía',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final c in captaincy.captains)
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                leading: CaptainBadge(rank: c.rank),
                title: Text(c.name),
                subtitle: Text(
                  c.acting ? c.actingLabel : TeamCaptain.rankLabel(c.rank),
                  style: c.acting
                      ? TextStyle(
                          color: context.ks.financePositive,
                          fontWeight: FontWeight.w600,
                        )
                      : null,
                ),
                trailing: captaincy.canManage && onTap != null
                    ? const Icon(Icons.chevron_right)
                    : null,
                onTap: captaincy.canManage && onTap != null
                    ? () => onTap!(c)
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

/// Abre la gestión de capitanía de un jugador.
Future<void> showCaptaincySheet(
  BuildContext context, {
  required int teamId,
  required int playerId,
  required String playerName,
  required bool hasAccount,
  required TeamCaptaincy captaincy,
  required ValueChanged<TeamCaptaincy> onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _CaptaincySheet(
      teamId: teamId,
      playerId: playerId,
      playerName: playerName,
      hasAccount: hasAccount,
      initial: captaincy,
      onChanged: onChanged,
    ),
  );
}

class _CaptaincySheet extends StatefulWidget {
  final int teamId;
  final int playerId;
  final String playerName;
  final bool hasAccount;
  final TeamCaptaincy initial;
  final ValueChanged<TeamCaptaincy> onChanged;

  const _CaptaincySheet({
    required this.teamId,
    required this.playerId,
    required this.playerName,
    required this.hasAccount,
    required this.initial,
    required this.onChanged,
  });

  @override
  State<_CaptaincySheet> createState() => _CaptaincySheetState();
}

class _CaptaincySheetState extends State<_CaptaincySheet> {
  final _service = TeamCaptainsService();
  late TeamCaptaincy _captaincy = widget.initial;
  bool _busy = false;
  String? _error;

  TeamCaptain? get _current => _captaincy.forPlayer(widget.playerId);

  Future<void> _run(Future<TeamCaptaincy> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final next = await action();
      widget.onChanged(next);
      if (mounted) setState(() => _captaincy = next);
    } catch (e) {
      if (mounted) setState(() => _error = ApiErrorMessages.from(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _setRank(int? rank) async {
    final occupant = rank == null ? null : _captaincy.forRank(rank);
    if (occupant != null && occupant.playerId != widget.playerId) {
      final extra = occupant.acting
          ? ' y va a perder sus permisos de capitán'
          : '';
      final ok = await _confirm(
        'Reemplazar a ${occupant.name}',
        '${occupant.name} deja de ser ${TeamCaptain.rankLabel(rank!).toLowerCase()}$extra.',
        'Reemplazar',
      );
      if (!ok) return;
    }
    if (rank == null && _current?.acting == true) {
      final ok = await _confirm(
        'Quitar de la capitanía',
        '${widget.playerName} también va a perder sus permisos de capitán.',
        'Quitar',
      );
      if (!ok) return;
    }
    await _run(() => _service.setRank(widget.teamId, widget.playerId, rank));
  }

  DateTime _endOfDay(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59);

  Future<void> _grant() async {
    final now = DateTime.now();
    final choice = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('¿Por cuánto tiempo?'),
        children: [
          for (final (value, label) in const [
            (7, '1 semana'),
            (14, '2 semanas'),
            (30, '1 mes'),
            (-1, 'Elegir fecha de fin…'),
            (0, 'Por tiempo indefinido'),
          ])
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              onPressed: () => Navigator.pop(ctx, value),
              child: Text(label),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;

    DateTime? until;
    if (choice > 0) {
      until = _endOfDay(now.add(Duration(days: choice)));
    } else if (choice == -1) {
      final picked = await showDatePicker(
        context: context,
        initialDate: now.add(const Duration(days: 14)),
        firstDate: now,
        lastDate: now.add(const Duration(days: 730)),
        helpText: 'Permisos vigentes hasta',
      );
      if (picked == null) return;
      until = _endOfDay(picked);
    }
    await _run(() => _service.setActing(
          widget.teamId,
          widget.playerId,
          acting: true,
          until: until,
        ));
  }

  Future<void> _revoke() async {
    final ok = await _confirm(
      'Quitar permisos',
      '${widget.playerName} vuelve a su perfil habitual.',
      'Quitar permisos',
    );
    if (!ok) return;
    await _run(() => _service.setActing(
          widget.teamId,
          widget.playerId,
          acting: false,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final current = _current;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Capitanía · ${widget.playerName}',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Marca al jugador en la lista de buena fe. Por sí sola no cambia sus permisos.',
            style: muted,
          ),
          const SizedBox(height: 8),
          for (final rank in const [1, 2, 3])
            _rankTile(rank, current),
          if (current != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: !_busy,
              leading: const Icon(Icons.close),
              title: const Text('Quitar de la capitanía'),
              onTap: () => _setRank(null),
            ),
          const Divider(height: 24),
          Text(
            'Permisos de capitán',
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          if (!widget.hasAccount)
            Text(
              'Este jugador no tiene cuenta en la app. Vinculalo a un usuario para poder darle permisos.',
              style: muted,
            )
          else if (current == null)
            Text(
              'Primero asignale un lugar en la capitanía.',
              style: muted,
            )
          else if (current.acting) ...[
            Text(
              current.actingLabel,
              style: TextStyle(
                color: context.ks.financePositive,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : _grant,
              child: const Text('Cambiar duración'),
            ),
            TextButton(
              onPressed: _busy ? null : _revoke,
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              child: const Text('Quitar permisos ahora'),
            ),
          ] else ...[
            Text(
              'Le da el perfil de capitán del equipo, por ejemplo si el capitán está lesionado. Al vencer el plazo vuelve solo a su perfil habitual.',
              style: muted,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _grant,
              icon: const Icon(Icons.verified_user_outlined),
              label: const Text('Dar permisos de capitán'),
            ),
          ],
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rankTile(int rank, TeamCaptain? current) {
    final selected = current?.rank == rank;
    final occupant = _captaincy.forRank(rank);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: !_busy,
      selected: selected,
      leading: CaptainBadge(rank: rank),
      title: Text(TeamCaptain.rankLabel(rank)),
      subtitle: !selected && occupant != null
          ? Text('Hoy: ${occupant.name}')
          : null,
      trailing: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_off,
      ),
      onTap: selected ? null : () => _setRank(rank),
    );
  }
}
