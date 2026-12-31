import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportify_amateur/core/utils/user_capabilities.dart';

/// Catálogo de accesos rápidos de Inicio. [id] se persiste: no cambiarlo.
enum QuickAccess {
  sports('sports'),
  finance('finance'),
  myEvents('my_events'),
  calendar('calendar'),
  myMatches('my_matches'),
  convocations('convocations'),
  playerStatus('player_status'),
  attendance('attendance'),
  teamPanel('team_panel'),
  quotas('quotas'),
  reports('reports'),
  sponsors('sponsors'),
  invite('invite'),
  audit('audit'),
  teams('teams'),
  adminConfig('admin_config'),
  joinTeam('join_team'),
  notifications('notifications'),
  profile('profile'),
  help('help');

  const QuickAccess(this.id);

  final String id;

  static QuickAccess? fromId(String id) {
    for (final access in values) {
      if (access.id == id) return access;
    }
    return null;
  }

  /// Mismos permisos que usan el shell y Gestión deportiva.
  bool isAllowedFor(String? role) {
    switch (this) {
      case QuickAccess.sports:
      case QuickAccess.finance:
      case QuickAccess.myEvents:
      case QuickAccess.calendar:
      case QuickAccess.myMatches:
      case QuickAccess.notifications:
      case QuickAccess.profile:
      case QuickAccess.help:
        return true;
      case QuickAccess.convocations:
        return UserCapabilities.canManageConvocations(role);
      case QuickAccess.playerStatus:
        return UserCapabilities.canManageSportsEvents(role);
      case QuickAccess.attendance:
      case QuickAccess.audit:
        return UserCapabilities.isStaff(role);
      case QuickAccess.invite:
        return UserCapabilities.canInviteToTeam(role);
      case QuickAccess.teamPanel:
        return UserCapabilities.canAccessTeamAdminPanel(role);
      case QuickAccess.quotas:
        return UserCapabilities.canManageTeamFinance(role);
      case QuickAccess.reports:
        return UserCapabilities.canAccessTeamReports(role);
      case QuickAccess.sponsors:
        return UserCapabilities.canManageTeamFinance(role) ||
            UserCapabilities.isStaff(role);
      case QuickAccess.teams:
        return UserCapabilities.isPlatformAdmin(role);
      case QuickAccess.adminConfig:
        // AdminConfigScreen solo admite estos dos roles.
        return role == 'super_admin' || role == 'manager';
      case QuickAccess.joinTeam:
        return !UserCapabilities.isPlatformAdmin(role);
    }
  }
}

abstract final class QuickAccessConfig {
  static List<QuickAccess> available(String? role) =>
      QuickAccess.values.where((a) => a.isAllowedFor(role)).toList();

  static List<QuickAccess> defaults(String? role) {
    final List<QuickAccess> base;
    if (UserCapabilities.isStaff(role)) {
      base = const [QuickAccess.sports, QuickAccess.finance];
    } else if (UserCapabilities.isFinanceRole(role)) {
      base = const [QuickAccess.finance];
    } else if (role == 'guest') {
      base = const [QuickAccess.myEvents];
    } else {
      base = const [QuickAccess.sports];
    }
    return filter(base, role);
  }

  /// Descarta accesos no permitidos y duplicados, conservando el orden.
  static List<QuickAccess> filter(Iterable<QuickAccess> items, String? role) =>
      items.where((a) => a.isAllowedFor(role)).toSet().toList();

  /// Resuelve lo guardado contra los permisos actuales.
  /// Una lista vacía guardada a propósito se respeta; si todo lo guardado
  /// quedó inválido, se vuelve a los valores por defecto.
  static List<QuickAccess> resolve(List<String>? storedIds, String? role) {
    if (storedIds == null) return defaults(role);
    final parsed = storedIds.map(QuickAccess.fromId).whereType<QuickAccess>();
    final result = filter(parsed, role);
    if (result.isEmpty && storedIds.isNotEmpty) return defaults(role);
    return result;
  }

  static bool isDefault(List<QuickAccess> items, String? role) {
    final base = defaults(role);
    if (items.length != base.length) return false;
    for (var i = 0; i < base.length; i++) {
      if (items[i] != base[i]) return false;
    }
    return true;
  }
}

/// Persistencia de la selección por usuario y por rol.
class QuickAccessStore {
  const QuickAccessStore();

  static String keyFor(String userId, String? role) {
    final r = (role == null || role.isEmpty) ? 'none' : role;
    return 'quick_access_v1:${Uri.encodeComponent(userId)}:'
        '${Uri.encodeComponent(r)}';
  }

  static bool _canPersist(String? userId) =>
      userId != null && userId.isNotEmpty && userId != 'null';

  Future<List<QuickAccess>> load(String? userId, String? role) async {
    if (!_canPersist(userId)) return QuickAccessConfig.defaults(role);
    try {
      final prefs = await SharedPreferences.getInstance();
      return QuickAccessConfig.resolve(
        prefs.getStringList(keyFor(userId!, role)),
        role,
      );
    } catch (_) {
      return QuickAccessConfig.defaults(role);
    }
  }

  Future<void> save(
    String? userId,
    String? role,
    List<QuickAccess> items,
  ) async {
    if (!_canPersist(userId)) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      keyFor(userId!, role),
      QuickAccessConfig.filter(items, role).map((a) => a.id).toList(),
    );
  }

  Future<void> reset(String? userId, String? role) async {
    if (!_canPersist(userId)) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyFor(userId!, role));
  }
}
