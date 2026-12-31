import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/widgets/smooth_header_gradient.dart';
import 'package:provider/provider.dart';
import 'package:sportify_amateur/core/common/season_provider.dart';
import 'package:sportify_amateur/core/services/auth_storage_services.dart';
import 'package:sportify_amateur/core/services/roster_service.dart';
import 'package:sportify_amateur/core/services/team_service.dart';
import 'package:sportify_amateur/core/services/user_service.dart';
import 'package:sportify_amateur/models/player_roster.dart';
import 'package:sportify_amateur/models/user.dart';
import 'package:sportify_amateur/features/sports/roster_form_improved_screen.dart';
import 'package:sportify_amateur/core/utils/category_label.dart';
import 'package:sportify_amateur/core/utils/user_capabilities.dart';
import 'package:sportify_amateur/widgets/player_avatar.dart';
import 'package:sportify_amateur/widgets/error_state_view.dart';
import 'package:sportify_amateur/core/services/team_captains_service.dart';
import 'package:sportify_amateur/features/sports/captaincy_widgets.dart';

class RosterManagementScreen extends StatefulWidget {
  final int? teamId;
  final String? season;

  const RosterManagementScreen({
    super.key,
    this.teamId,
    this.season,
  });

  @override
  State<RosterManagementScreen> createState() => RosterManagementScreenState();
}

class RosterManagementScreenState extends State<RosterManagementScreen> {
  /// Recarga el plantel (p. ej. tras agregar desde el FAB de Gestión Deportiva).
  void reloadRoster() => _loadRoster();
  final RosterService _rosterService = RosterService();
  final TeamService _teamService = TeamService();
  final UserService _userService = UserService();
  List<PlayerRoster> _roster = [];
  bool _isLoading = true;
  String _selectedSeason = '';
  String _searchQuery = '';
  String _filterStatus = 'all';
  String _categoryFilter = 'all';
  bool _filtersExpanded = false;
  bool _categoryFilterInitialized = false;
  bool _canManageRoster = false;
  Object? _loadError;
  final _captainsService = TeamCaptainsService();
  Map<int, TeamCaptaincy> _captaincy = {};

  Future<void> _loadCaptaincy(Iterable<int> teamIds) async {
    final entries = await Future.wait(teamIds.toSet().map((id) async {
      try {
        return MapEntry(id, await _captainsService.get(id));
      } catch (e) {
        debugPrint('Capitanía equipo $id: $e');
        return null;
      }
    }));
    if (!mounted) return;
    setState(() {
      _captaincy = Map.fromEntries(entries.whereType<MapEntry<int, TeamCaptaincy>>());
    });
  }

  TeamCaptain? _captainFor(_RosterGroup group) {
    final p = group.primary;
    return _captaincy[p.teamId]
        ?.forPlayer(p.playerId, userId: p.player?.userId);
  }

  void _openCaptaincy(int teamId, int playerId, String name, bool hasAccount) {
    final captaincy = _captaincy[teamId];
    if (captaincy == null) return;
    showCaptaincySheet(
      context,
      teamId: teamId,
      playerId: playerId,
      playerName: name,
      hasAccount: hasAccount,
      captaincy: captaincy,
      onChanged: (next) {
        if (mounted) setState(() => _captaincy[teamId] = next);
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _selectedSeason = RosterService.normalizeSeason(
      widget.season ?? RosterService.getCurrentSeason(),
    );
    _loadRole();
    _loadRoster();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.season != null) return;
      context.read<SeasonProvider>().addListener(_onGlobalSeason);
      _syncFromGlobalSeason();
    });
  }

  Future<void> _loadRole() async {
    final role = await AuthStorageService().getRole();
    if (mounted) {
      setState(() {
        _canManageRoster = UserCapabilities.canManageRoster(role);
      });
    }
  }

  void _onGlobalSeason() => _syncFromGlobalSeason();

  void _syncFromGlobalSeason() {
    if (widget.season != null || !mounted) return;
    final s = context.read<SeasonProvider>().season;
    if (s != _selectedSeason) {
      setState(() => _selectedSeason = s);
      _loadRoster();
    }
  }

  @override
  void dispose() {
    if (widget.season == null) {
      try {
        context.read<SeasonProvider>().removeListener(_onGlobalSeason);
      } catch (_) {}
    }
    super.dispose();
  }

  Future<List<int>> _teamIdsToLoad() async {
    if (widget.teamId != null) return [widget.teamId!];
    final role = await AuthStorageService().getRole();
    final isPlatformAdmin = role == 'super_admin' ||
        role == 'manager' ||
        role == 'admin';
    if (isPlatformAdmin) {
      final all = await _teamService.getAllTeams();
      return all.map((t) => t.id).toList();
    }
    final teams = await _teamService.getMyTeams();
    return teams.map((t) => t.teamId).toList();
  }

  Future<void> _loadRoster() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      List<PlayerRoster> roster;
      final teamIds = await _teamIdsToLoad();
      if (teamIds.isEmpty) {
        roster = [];
      } else if (widget.teamId != null && teamIds.length == 1) {
        roster = await _rosterService.getRosterByTeam(
          widget.teamId!,
          season: _selectedSeason,
        );
      } else {
        final seen = <int>{};
        roster = [];
        for (final teamId in teamIds) {
          try {
            final chunk = await _rosterService.getRosterByTeam(
              teamId,
              season: _selectedSeason,
            );
            for (final row in chunk) {
              if (seen.add(row.id)) {
                roster.add(row);
              }
            }
          } catch (e) {
            debugPrint('Roster equipo $teamId: $e');
            _loadError = e;
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('No se pudo cargar el plantel. ${RosterService.errorMessage(e)}'),
                  backgroundColor: KeepSyncColors.flare,
                ),
              );
            }
          }
        }
        roster.sort((a, b) {
          final c = a.teamId.compareTo(b.teamId);
          if (c != 0) return c;
          return a.jerseyNumber.compareTo(b.jerseyNumber);
        });
      }
      final categoryNames = roster
          .map((p) => p.categoryDisplay)
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      var nextFilter = _categoryFilter;
      if (!_categoryFilterInitialized && categoryNames.isNotEmpty) {
        nextFilter = 'all';
        _categoryFilterInitialized = true;
      } else if (nextFilter != 'all' &&
          !categoryNames.any((c) => CategoryLabels.matches(c, nextFilter))) {
        nextFilter = categoryNames.isNotEmpty ? categoryNames.first : 'all';
      }
      if (roster.isNotEmpty && nextFilter != 'all') {
        final visible = roster
            .where((p) => _matchesCategoryFilter(p, nextFilter))
            .length;
        if (visible == 0) nextFilter = 'all';
      }
      if (!mounted) return;
      setState(() {
        _roster = roster;
        _categoryFilter = nextFilter;
        _isLoading = false;
      });
      _loadCaptaincy(roster.map((r) => r.teamId));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = e;
      });
      if (_roster.isEmpty) return;
      print('Error loading roster: $e');
      print('Error type: ${e.runtimeType}');
      if (mounted) {
        final errorMessage = RosterService.errorMessage(e);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: KeepSyncColors.flare,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  List<String> get _rosterCategories {
    final names = _roster
        .map((p) => p.categoryDisplay)
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList();
    names.sort();
    return names;
  }

  List<PlayerRoster> get _filteredRoster {
    var filtered = _roster.where((player) {
      if (_categoryFilter != 'all' &&
          !_matchesCategoryFilter(player, _categoryFilter)) {
        return false;
      }

      // Filtro por búsqueda
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        if (!player.playerName.toLowerCase().contains(query) &&
            !player.jerseyNumber.toString().contains(query) &&
            !player.documentNumber.toLowerCase().contains(query)) {
          return false;
        }
      }

      // Filtro por estado
      switch (_filterStatus) {
        case 'enabled':
          return player.isEnabled;
        case 'disabled':
          return !player.isEnabled;
        case 'medical_pending':
          return player.medicalStatus == 'pending';
        case 'medical_expired':
          return player.medicalStatus == 'expired' ||
              !player.isMedicalCertificateValid;
        case 'can_play':
          return player.canPlay;
        default:
          return true;
      }
    }).toList();

    // Ordenar por número de camiseta
    filtered.sort((a, b) => a.jerseyNumber.compareTo(b.jerseyNumber));
    return filtered;
  }

  bool _matchesCategoryFilter(PlayerRoster player, String filter) {
    if (filter == 'all') return true;
    return CategoryLabels.matches(player.categoryDisplay, filter) ||
        CategoryLabels.matches(player.category, filter);
  }

  List<_RosterGroup> get _groupedRoster {
    final map = <String, List<PlayerRoster>>{};
    for (final row in _filteredRoster) {
      final uid = row.player?.userId;
      final key = uid != null ? 'u:$uid' : 'p:${row.playerId}';
      map.putIfAbsent(key, () => []).add(row);
    }
    final groups =
        map.values.map((rows) => _RosterGroup(rows: rows)).toList();
    groups.sort(
      (a, b) => a.primary.jerseyNumber.compareTo(b.primary.jerseyNumber),
    );
    return groups;
  }

  Future<void> _addPlayer() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RosterFormImprovedScreen(
          teamId: widget.teamId,
          season: _selectedSeason,
        ),
      ),
    );
    if (result == true) {
      _loadRoster();
    }
  }

  Future<void> _editPlayer(PlayerRoster player) async {
    final role = await AuthStorageService().getRole();
    final userIdStr = await AuthStorageService().getUserId();
    final userId = int.tryParse(userIdStr ?? '');

    if (!UserCapabilities.canManageRoster(role) &&
        player.player?.userId != userId) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Solo podés editar tu propia ficha'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RosterFormImprovedScreen(
          roster: player,
          teamId: widget.teamId,
          season: _selectedSeason,
        ),
      ),
    );
    if (result == true) {
      _loadRoster();
    }
  }

  Future<void> _linkPlayerAccount(PlayerRoster player) async {
    final teamId = player.teamId;
    List<User> users = [];
    try {
      users = await _userService.findForTeam(teamId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudieron cargar usuarios: ${ApiErrorMessages.from(e)}'),
            backgroundColor: KeepSyncColors.flare,
          ),
        );
      }
      return;
    }

    if (users.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No hay usuarios registrados vinculados a este equipo',
            ),
          ),
        );
      }
      return;
    }

    User? picked = await showDialog<User>(
      context: context,
      builder: (ctx) {
        User? selected = users.first;
        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              title: const Text('Vincular con cuenta'),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Asociar "${player.playerName}" con un usuario que ya tenga app:',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<User>(
                      value: selected,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Usuario registrado',
                        border: OutlineInputBorder(),
                      ),
                      items: users
                          .map(
                            (u) => DropdownMenuItem(
                              value: u,
                              child: Text(
                                u.email.isNotEmpty
                                    ? '${u.displayName} (${u.email})'
                                    : u.displayName,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setLocal(() => selected = v),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: selected == null
                      ? null
                      : () => Navigator.pop(ctx, selected),
                  child: const Text('Vincular'),
                ),
              ],
            );
          },
        );
      },
    );

    if (picked == null || !mounted) return;

    try {
      await _rosterService.linkRosterToUser(player.id, picked.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${player.playerName} vinculado a ${picked.displayName}',
            ),
            backgroundColor: KeepSyncColors.turf,
          ),
        );
      }
      _loadRoster();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(RosterService.errorMessage(e)),
            backgroundColor: KeepSyncColors.flare,
          ),
        );
      }
    }
  }

  Future<void> _deletePlayer(PlayerRoster player, {bool silent = false}) async {
    if (!silent) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirmar Eliminación'),
          content: Text(
            '¿Estás seguro de que quieres eliminar a "${player.playerName}" '
            'de la lista de buena fe?\n\nEsta acción no se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: KeepSyncColors.flare),
              child: const Text(
                'Eliminar',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    try {
      await _rosterService.deleteRoster(player.id);
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${player.playerName} eliminado de la lista'),
            backgroundColor: KeepSyncColors.turf,
          ),
        );
      }
      _loadRoster();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al eliminar: ${ApiErrorMessages.from(e)}'),
            backgroundColor: KeepSyncColors.flare,
          ),
        );
      }
      _loadRoster();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
            widget.teamId != null ? 'Lista de buena fe' : 'Gestión de plantel'),
        backgroundColor: KeepSyncColors.ink2,
        surfaceTintColor: Colors.transparent,
        actions: [
          _rosterAppBarAction(
            icon: Icons.add,
            tooltip: 'Agregar Jugador',
            onPressed: _addPlayer,
            primary: true,
          ),
          _rosterAppBarAction(
            icon: Icons.refresh,
            tooltip: 'Recargar',
            onPressed: _loadRoster,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Header con filtros (tema oscuro local: texto blanco sobre verde)
          SmoothHeaderGradient.ink(
            child: Theme(
              data: ThemeData.dark().copyWith(
                brightness: Brightness.dark,
                dropdownMenuTheme: const DropdownMenuThemeData(
                  textStyle: TextStyle(color: Colors.white),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.calendar_today,
                            color: Colors.white, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: DropdownButton<String>(
                            isExpanded: true,
                            isDense: true,
                            value: _selectedSeason,
                            dropdownColor: KeepSyncColors.ink3,
                            iconEnabledColor: Colors.white,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                            underline: Container(),
                            items: RosterService.seasonOptions(include: _selectedSeason)
                                .map((season) {
                              return DropdownMenuItem(
                                value: season,
                                child: Text(season),
                              );
                            }).toList(),
                            onChanged: (season) {
                              if (season != null) {
                                setState(() => _selectedSeason = season);
                                _loadRoster();
                              }
                            },
                          ),
                        ),
                        IconButton(
                          tooltip: _filtersExpanded
                              ? 'Ocultar filtros'
                              : 'Mostrar filtros',
                          icon: Icon(
                            _filtersExpanded
                                ? Icons.expand_less
                                : Icons.tune,
                            color: Colors.white,
                          ),
                          onPressed: () => setState(
                            () => _filtersExpanded = !_filtersExpanded,
                          ),
                        ),
                      ],
                    ),
                    if (!_filtersExpanded)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${_groupedRoster.length} jugador(es)'
                          '${_categoryFilter != 'all' ? ' · $_categoryFilter' : ''}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    if (_filtersExpanded) ...[
                      const SizedBox(height: 4),
                      if (_rosterCategories.length > 1)
                        DropdownButton<String>(
                          isExpanded: true,
                          value: _rosterCategories.any(
                                (c) => CategoryLabels.matches(c, _categoryFilter),
                              )
                              ? _categoryFilter
                              : 'all',
                          dropdownColor: KeepSyncColors.ink3,
                          iconEnabledColor: Colors.white,
                          style: const TextStyle(color: Colors.white),
                          underline: Container(),
                          items: [
                            const DropdownMenuItem(
                              value: 'all',
                              child: Text('Todas las categorías'),
                            ),
                            ..._rosterCategories.map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(c),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _categoryFilter = value);
                            }
                          },
                        ),
                      const SizedBox(height: 8),
                      TextField(
                        cursorColor: Colors.white,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Buscar nombre, número o DNI...',
                          hintStyle: TextStyle(
                            color: Colors.white.withValues(alpha: 0.75),
                            fontSize: 13,
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: Colors.white,
                            size: 20,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.2),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                      ),
                      const SizedBox(height: 8),
                      DropdownButton<String>(
                        isExpanded: true,
                        value: _filterStatus,
                        dropdownColor: KeepSyncColors.ink3,
                        iconEnabledColor: Colors.white,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        underline: Container(),
                        items: const [
                          DropdownMenuItem(
                              value: 'all', child: Text('Todos los estados')),
                          DropdownMenuItem(
                              value: 'can_play', child: Text('Habilitados')),
                          DropdownMenuItem(
                              value: 'enabled', child: Text('Activos')),
                          DropdownMenuItem(
                              value: 'disabled', child: Text('Inactivos')),
                          DropdownMenuItem(
                              value: 'medical_pending',
                              child: Text('Apto pendiente')),
                          DropdownMenuItem(
                              value: 'medical_expired',
                              child: Text('Apto vencido')),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _filterStatus = value);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _buildStatChip('Total',
                              _filteredRoster.length.toString(), Icons.people),
                          _buildStatChip(
                              'Hab.',
                              _filteredRoster
                                  .where((p) => p.canPlay)
                                  .length
                                  .toString(),
                              Icons.check_circle),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Lista de jugadores
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _roster.isEmpty && _loadError != null
                    ? ErrorStateView(
                        title: 'No pudimos cargar la lista de buena fe',
                        error: _loadError,
                        onRetry: _loadRoster,
                      )
                    : _groupedRoster.isEmpty
                    ? _buildEmptyState()
                    : Builder(builder: (context) {
                        final groups = _groupedRoster;
                        final summaryTeam = _captaincy.length == 1
                            ? _captaincy.keys.first
                            : null;
                        final offset = summaryTeam == null ? 0 : 1;
                        return ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: groups.length + offset,
                          itemBuilder: (context, index) {
                            if (summaryTeam != null && index == 0) {
                              return CaptaincySummary(
                                captaincy: _captaincy[summaryTeam]!,
                                onTap: (c) => _openCaptaincy(
                                  summaryTeam,
                                  c.playerId,
                                  c.name,
                                  c.userId != null,
                                ),
                              );
                            }
                            return _buildPlayerGroupCard(groups[index - offset]);
                          },
                        );
                      }),
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.sports_soccer,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          const Text(
            'No hay jugadores registrados',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchQuery.isNotEmpty ||
                _filterStatus != 'all' ||
                _categoryFilter != 'all'
                ? 'No se encontraron jugadores con los filtros aplicados.'
                : 'Agrega jugadores a la lista de buena fe para comenzar.',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _addPlayer,
            icon: const Icon(Icons.add),
            label: const Text('Agregar Primer Jugador'),
            style: ElevatedButton.styleFrom(
              backgroundColor: KeepSyncColors.turf,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerGroupCard(_RosterGroup group) {
    final player = group.primary;
    final captain = _captainFor(group);
    final canManageCaptaincy = _captaincy[player.teamId]?.canManage == true;
    final card = Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 3,
      child: InkWell(
        onTap: () => _editPlayer(player),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  PlayerAvatar(
                    avatarUrl: player.avatarUrl,
                    displayName: player.playerName,
                    radius: 25,
                    badgeText: player.jerseyNumber.toString(),
                    backgroundColor:
                        group.anyCanPlay ? KeepSyncColors.turf : Colors.grey,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              player.playerName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (captain != null)
                              CaptainBadge(rank: captain.rank),
                          ],
                        ),
                        if (captain?.acting == true)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              captain!.actingLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.ks.financePositive,
                              ),
                            ),
                          ),
                        if (group.categoryDisplays.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: group.categoryDisplays.map((cat) {
                              return Chip(
                                label: Text(
                                  cat,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              );
                            }).toList(),
                          ),
                        ],
                        if (group.rows.length > 1) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${group.rows.length} fichas (misma persona)',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                        if (player.isGuestPlayer) ...[
                          const SizedBox(height: 4),
                          Chip(
                            label: const Text(
                              'Sin app',
                              style: TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.orange.shade100,
                            padding: EdgeInsets.zero,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                        ],
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Icon(
                              _getPositionIcon(player.position),
                              size: 16,
                              color: Colors.grey[600],
                            ),
                            Text(
                              player.positionDisplayName,
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 14,
                              ),
                            ),
                            Icon(
                              Icons.badge,
                              size: 16,
                              color: Colors.grey[600],
                            ),
                            Text(
                              group.displayDocument,
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 14,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _buildStatusChip(group.statusRow),
                      const SizedBox(height: 8),
                      PopupMenuButton(
                        onSelected: (value) {
                          switch (value) {
                            case 'edit':
                              _editPlayer(player);
                              break;
                            case 'link':
                              _linkPlayerAccount(player);
                              break;
                            case 'captaincy':
                              _openCaptaincy(
                                player.teamId,
                                captain?.playerId ?? player.playerId,
                                player.playerName,
                                player.hasAppAccount,
                              );
                              break;
                            case 'delete':
                              _deletePlayer(player);
                              break;
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit, color: Colors.blue),
                                SizedBox(width: 8),
                                Text('Editar ficha'),
                              ],
                            ),
                          ),
                          if (canManageCaptaincy)
                            const PopupMenuItem(
                              value: 'captaincy',
                              child: Row(
                                children: [
                                  CaptainBadge(rank: 1),
                                  SizedBox(width: 8),
                                  Text('Capitanía'),
                                ],
                              ),
                            ),
                          if (player.isGuestPlayer)
                            const PopupMenuItem(
                              value: 'link',
                              child: Row(
                                children: [
                                  Icon(Icons.link, color: Colors.teal),
                                  SizedBox(width: 8),
                                  Text('Vincular cuenta'),
                                ],
                              ),
                            ),
                          if (_canManageRoster)
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete, color: Colors.red),
                                  SizedBox(width: 8),
                                  Text('Eliminar categoría'),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              if (player.medicalCertificateExpires != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: player.medicalSummaryPositive
                        ? KeepSyncColors.turf.withValues(alpha: 0.12)
                        : Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.medical_services,
                        color: player.medicalSummaryPositive
                            ? KeepSyncColors.turf
                            : Colors.orange,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${player.medicalSummaryLabel} · vence ${_formatDate(player.medicalCertificateExpires!)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: player.medicalSummaryPositive
                                ? KeepSyncColors.turf
                                : Colors.orange[900],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (!_canManageRoster) return card;

    return Dismissible(
      key: ValueKey('roster-${player.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 12),
        color: Colors.red.shade400,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Eliminar del plantel'),
            content: Text('¿Eliminar a "${player.playerName}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: KeepSyncColors.flare),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        );
        return ok == true;
      },
      onDismissed: (_) => _deletePlayer(player, silent: true),
      child: card,
    );
  }

  Widget _buildPlayerCard(PlayerRoster player) {
    return _buildPlayerGroupCard(_RosterGroup(rows: [player]));
  }

  Widget _buildStatusChip(PlayerRoster player) {
    Color color;
    String text;
    IconData icon;

    if (player.canPlay) {
      color = KeepSyncColors.turf;
      text = 'Habilitado';
      icon = Icons.check_circle;
    } else if (!player.isEnabled) {
      color = Colors.grey;
      text = 'Inactivo';
      icon = Icons.block;
    } else if (player.medicalStatus != 'approved') {
      color = Colors.orange;
      text = player.medicalSummaryLabel;
      icon = Icons.pending;
    } else if (!player.isMedicalCertificateValid) {
      color = Colors.red;
      text = 'Apto Vencido';
      icon = Icons.warning;
    } else {
      color = Colors.grey;
      text = 'Deshabilitado';
      icon = Icons.help;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rosterAppBarAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool primary = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor:
              primary ? KeepSyncColors.volt : KeepSyncColors.ink3,
          foregroundColor:
              primary ? KeepSyncColors.onVolt : KeepSyncColors.paper,
          side: primary
              ? BorderSide.none
              : const BorderSide(color: KeepSyncColors.borderDark),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Icon(icon),
      ),
    );
  }

  IconData _getPositionIcon(String position) {
    switch (position) {
      case 'goalkeeper':
        return Icons.sports_handball;
      case 'defender':
        return Icons.shield;
      case 'midfielder':
        return Icons.swap_horiz;
      case 'forward':
        return Icons.sports_soccer;
      default:
        return Icons.person;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

/// Varias fichas (categorías) del mismo jugador en un solo renglón.
class _RosterGroup {
  final List<PlayerRoster> rows;

  _RosterGroup({required this.rows});

  PlayerRoster get primary {
    return rows.reduce((a, b) {
      if (a.isPlaceholderDocument && !b.isPlaceholderDocument) return b;
      if (!a.isPlaceholderDocument && b.isPlaceholderDocument) return a;
      return a.updatedAt.isAfter(b.updatedAt) ? a : b;
    });
  }

  List<String> get categoryDisplays {
    return rows
        .map((r) => r.categoryDisplay)
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  String get displayDocument => primary.displayDocument;

  bool get anyCanPlay => rows.any((r) => r.canPlay);

  PlayerRoster get statusRow {
    final playable = rows.where((r) => r.canPlay).toList();
    if (playable.isNotEmpty) return playable.first;
    return primary;
  }
}
