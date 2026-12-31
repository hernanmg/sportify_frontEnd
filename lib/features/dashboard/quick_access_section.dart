import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/common/themes.dart';
import 'package:sportify_amateur/core/services/auth_storage_services.dart';
import 'package:sportify_amateur/features/dashboard/quick_access_catalog.dart';
import 'package:sportify_amateur/features/dashboard/quick_access_config.dart';

/// Sección "Accesos rápidos" de Inicio, configurable por usuario y rol.
class QuickAccessSection extends StatefulWidget {
  const QuickAccessSection({
    super.key,
    required this.role,
    this.onRoleChanged,
    this.loadUserId,
  });

  final String? role;

  /// Se llama si el rol cambió tras usar un acceso (p. ej. al unirse a un equipo).
  final ValueChanged<String>? onRoleChanged;

  final Future<String?> Function()? loadUserId;

  @override
  State<QuickAccessSection> createState() => _QuickAccessSectionState();
}

class _QuickAccessSectionState extends State<QuickAccessSection> {
  static const _store = QuickAccessStore();

  String? _userId;
  List<QuickAccess> _selected = const [];
  bool _ready = false;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(QuickAccessSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role) {
      _ready = false;
      _load();
    }
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    final role = widget.role;
    String? userId;
    try {
      userId = await (widget.loadUserId ?? AuthStorageService().getUserId)();
    } catch (_) {
      userId = null;
    }
    final selected = await _store.load(userId, role);
    if (!mounted || token != _loadToken) return;
    setState(() {
      _userId = userId;
      _selected = selected;
      _ready = true;
    });
  }

  List<QuickAccess> get _visible =>
      QuickAccessConfig.filter(_selected, widget.role);

  Future<void> _update(List<QuickAccess> items) async {
    final role = widget.role;
    final next = QuickAccessConfig.filter(items, role);
    setState(() => _selected = next);
    try {
      if (QuickAccessConfig.isDefault(next, role)) {
        await _store.reset(_userId, role);
      } else {
        await _store.save(_userId, role, next);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No pudimos guardar tus accesos. Probá de nuevo.'),
        ),
      );
    }
  }

  Future<void> _open(QuickAccess access) async {
    final role = widget.role;
    if (!access.isAllowedFor(role)) return;
    await access.open(context);
    if (access != QuickAccess.joinTeam || widget.onRoleChanged == null) return;
    final stored = await AuthStorageService().getRole();
    if (!mounted || stored == null || stored.isEmpty || stored == role) return;
    widget.onRoleChanged?.call(stored);
  }

  void _openEditor() {
    final role = widget.role;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _QuickAccessEditor(
        role: role,
        initial: _visible,
        onChanged: (items) {
          if (mounted && widget.role == role) _update(items);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final accent = _accent(context);
    final visible = _visible;
    final canAddMore =
        visible.length < QuickAccessConfig.available(widget.role).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Accesos rápidos',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _openEditor,
              style: TextButton.styleFrom(foregroundColor: accent),
              icon: const Icon(Icons.tune, size: 18),
              label: const Text('Editar'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Todavía no tenés accesos rápidos. Sumá los que más usás.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final access in visible)
          _QuickAccessTile(
            key: ValueKey(access.id),
            info: access.info(widget.role),
            onTap: () => _open(access),
            onLongPress: _openEditor,
          ),
        if (canAddMore)
          OutlinedButton.icon(
            onPressed: _openEditor,
            style: OutlinedButton.styleFrom(
              foregroundColor: accent,
              minimumSize: const Size.fromHeight(44),
              side: BorderSide(color: context.ks.border),
            ),
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Agregar'),
          ),
      ],
    );
  }
}

/// El color primario (volt) no tiene contraste sobre fondo claro.
Color _accent(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? KeepSyncColors.volt
        : KeepSyncColors.pitchBlue;

class _QuickAccessIcon extends StatelessWidget {
  const _QuickAccessIcon(this.info);

  final QuickAccessInfo info;

  @override
  Widget build(BuildContext context) {
    final color = info.tone.resolve(context);
    return CircleAvatar(
      backgroundColor: color.withValues(alpha: 0.14),
      child: Icon(info.icon, color: color),
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({
    super.key,
    required this.info,
    required this.onTap,
    required this.onLongPress,
  });

  final QuickAccessInfo info;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: _QuickAccessIcon(info),
        title: Text(
          info.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(info.subtitle, style: TextStyle(color: muted)),
        trailing: Icon(Icons.chevron_right, color: muted),
        onTap: onTap,
        onLongPress: onLongPress,
      ),
    );
  }
}

class _QuickAccessEditor extends StatefulWidget {
  const _QuickAccessEditor({
    required this.role,
    required this.initial,
    required this.onChanged,
  });

  final String? role;
  final List<QuickAccess> initial;
  final ValueChanged<List<QuickAccess>> onChanged;

  @override
  State<_QuickAccessEditor> createState() => _QuickAccessEditorState();
}

class _QuickAccessEditorState extends State<_QuickAccessEditor> {
  late List<QuickAccess> _selected = List.of(widget.initial);

  void _apply(List<QuickAccess> items) {
    setState(() => _selected = items);
    widget.onChanged(items);
  }

  void _toggle(QuickAccess access, bool enabled) {
    _apply([
      for (final a in _selected)
        if (a != access) a,
      if (enabled) access,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final options = QuickAccessConfig.available(widget.role);
    final isDefault = QuickAccessConfig.isDefault(_selected, widget.role);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Personalizá tus accesos',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Activá los que querés ver en Inicio y desactivá los que no usás.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, i) {
                  final access = options[i];
                  final info = access.info(widget.role);
                  return SwitchListTile(
                    key: ValueKey('toggle_${access.id}'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    secondary: _QuickAccessIcon(info),
                    title: Text(info.title),
                    subtitle: Text(
                      info.subtitle,
                      style: TextStyle(color: muted),
                    ),
                    value: _selected.contains(access),
                    onChanged: (v) => _toggle(access, v),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 12),
              child: OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowAlignment: OverflowBarAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: isDefault
                        ? null
                        : () => _apply(QuickAccessConfig.defaults(widget.role)),
                    style: TextButton.styleFrom(
                      foregroundColor: _accent(context),
                    ),
                    icon: const Icon(Icons.restart_alt, size: 20),
                    label: const Text('Restablecer'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Listo'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
