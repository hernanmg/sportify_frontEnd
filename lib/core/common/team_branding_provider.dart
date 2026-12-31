import 'package:flutter/foundation.dart';
import 'package:sportify_amateur/core/services/team_service.dart';
import 'package:sportify_amateur/models/my_team_option.dart';
import 'package:sportify_amateur/models/team.dart';

/// Escudo/colores del equipo activo para cabeceras de la app.
/// Solo usa equipos a los que pertenece el usuario.
class TeamBrandingProvider extends ChangeNotifier {
  final TeamService _teamService = TeamService();

  Team? _team;
  Set<int> _myTeamIds = {};
  bool _loading = false;

  Team? get team => _team;
  String? get logoUrl => _team?.logoUrl;
  bool get hasLogo => logoUrl != null && logoUrl!.trim().isNotEmpty;

  static bool _teamHasLogo(Team team) {
    final logo = team.logoUrl;
    return logo != null && logo.trim().isNotEmpty;
  }

  static Team? _pickBrandingTeam(List<Team> teams) {
    for (final team in teams) {
      if (_teamHasLogo(team)) return team;
    }
    return teams.isNotEmpty ? teams.first : null;
  }

  /// Actualiza al instante tras guardar escudo/colores en el formulario de equipo.
  /// Si el equipo no figura entre los del usuario, vuelve a consultarlos.
  void applyTeam(Team team) {
    if (!_myTeamIds.contains(team.id)) {
      load(force: true);
      return;
    }
    _setTeam(team);
  }

  void _setTeam(Team? team) {
    if (_team?.id == team?.id &&
        _team?.logoUrl == team?.logoUrl &&
        _team?.name == team?.name &&
        _team?.colors == team?.colors) {
      return;
    }
    _team = team;
    notifyListeners();
  }

  Future<void> load({bool force = false}) async {
    if (_loading && !force) return;
    _loading = true;
    try {
      final myOptions =
          MyTeamOption.dedupeByTeamId(await _teamService.getMyTeams());
      final myTeams = myOptions.map((t) => t.team).toList();
      _myTeamIds = myOptions.map((t) => t.teamId).toSet();
      _setTeam(_pickBrandingTeam(myTeams));
    } catch (_) {
      // Sin sesión o sin equipos: mantener degradado por defecto.
    } finally {
      _loading = false;
    }
  }

  void clear() {
    _team = null;
    _myTeamIds = {};
    notifyListeners();
  }
}
