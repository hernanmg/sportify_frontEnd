import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/services/auth_storage_services.dart';
import 'package:sportify_amateur/core/services/sport_events_service.dart';
import 'package:sportify_amateur/core/utils/user_capabilities.dart';
import 'package:sportify_amateur/features/sports/event_detail_screen.dart';
import 'package:sportify_amateur/features/sports/social_event_expenses_screen.dart';
import 'package:sportify_amateur/features/sports/event_form_screen.dart';
import 'package:sportify_amateur/features/sports/team_calendar_screen.dart';
import 'package:sportify_amateur/models/sport_event.dart';
import 'package:sportify_amateur/models/event_location.dart';
import 'package:sportify_amateur/widgets/empty_state_hint.dart';
import 'package:sportify_amateur/widgets/event_location_display.dart';
import 'package:sportify_amateur/widgets/participation_response_actions.dart';

class MyEventsScreen extends StatefulWidget {
  const MyEventsScreen({super.key});

  @override
  State<MyEventsScreen> createState() => _MyEventsScreenState();
}

class _MyEventsScreenState extends State<MyEventsScreen> {
  final SportEventsService _eventsService = SportEventsService();
  List<SportEvent> _events = [];
  bool _loading = true;
  String? _error;
  String? _userRole;

  @override
  void initState() {
    super.initState();
    _loadRole();
    _load();
  }

  Future<void> _loadRole() async {
    final role = await AuthStorageService().getRole();
    if (mounted) setState(() => _userRole = role);
  }

  void _openCreateSocialEvent() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => const EventFormScreen(
          initialEventType: SportEventType.social,
          socialOnly: true,
        ),
      ),
    ).then((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final events = await _eventsService.getMyEvents();
      if (!mounted) return;
      setState(() {
        _events = events;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ApiErrorMessages.from(e);
        _loading = false;
      });
    }
  }

  void _openEvent(SportEvent event) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => EventDetailScreen(event: event),
      ),
    ).then((_) => _load());
  }

  void _openExpenses(SportEvent event) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => SocialEventExpensesScreen(
          eventId: event.id,
          eventTitle: event.title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis eventos'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'calendar') {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (context) => const TeamCalendarScreen(),
                  ),
                );
              } else if (value == 'create_event') {
                _openCreateSocialEvent();
              }
            },
            itemBuilder: (context) => [
              if (UserCapabilities.canOnlyCreateSocialEvents(_userRole) ||
                  UserCapabilities.canManageSportsEvents(_userRole))
                const PopupMenuItem(
                  value: 'create_event',
                  child: ListTile(
                    leading: Icon(Icons.add_circle_outline),
                    title: Text('Crear evento social'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              const PopupMenuItem(
                value: 'calendar',
                child: ListTile(
                  leading: Icon(Icons.calendar_month),
                  title: Text('Ver calendario'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      floatingActionButton: UserCapabilities.canManageSportsEvents(_userRole)
          ? null
          : FloatingActionButton.extended(
              onPressed: _openCreateSocialEvent,
              icon: const Icon(Icons.celebration),
              label: const Text('Evento social'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : _events.isEmpty
                  ? EmptyStateHint(
                      icon: Icons.event_available,
                      title: 'Sin invitaciones todavía',
                      subtitle:
                          'Cuando te convoquen a un partido o te inviten a un '
                          'evento social, aparece acá.',
                      actionLabel: 'Crear evento social',
                      onAction: _openCreateSocialEvent,
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                        itemCount: _events.length,
                        itemBuilder: (context, index) {
                          final event = _events[index];
                          final status = event.myParticipationStatus;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              children: [
                                ListTile(
                                  leading: Icon(
                                    event.type == SportEventType.social
                                        ? Icons.celebration
                                        : Icons.sports_soccer,
                                    color: event.type == SportEventType.social
                                        ? Colors.deepPurple
                                        : Colors.green,
                                  ),
                                  title: Text(event.title),
                                  subtitle: Text(
                                    '${event.teamName ?? 'Equipo'} · ${event.formattedDate}',
                                  ),
                                  trailing: _statusChip(context, status),
                                  onTap: () => _openEvent(event),
                                ),
                                if (event.location != null &&
                                    event.location!.trim().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      4,
                                    ),
                                    child: EventLocationDisplay(
                                      compact: true,
                                      location: EventLocationValue.fromEvent(
                                        location: event.location,
                                        locationLat: event.locationLat,
                                        locationLng: event.locationLng,
                                        locationUrl: event.locationUrl,
                                      ),
                                    ),
                                  ),
                                const Divider(height: 1),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  child: ParticipationResponseActions(
                                    event: event,
                                    status: status,
                                    onChanged: _load,
                                  ),
                                ),
                                if (event.type == SportEventType.social &&
                                    status != 'declined') ...[
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      0,
                                      12,
                                      12,
                                    ),
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        onPressed: () => _openExpenses(event),
                                        icon: const Icon(
                                          Icons.account_balance_wallet_outlined,
                                        ),
                                        label: const Text('Gastos del evento'),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }

  Widget _statusChip(BuildContext context, String? status) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    switch (status) {
      case 'confirmed':
        return Chip(
          label: Text(
            'Confirmado',
            style: TextStyle(
              color: isDark ? Colors.green.shade900 : Colors.green.shade900,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          backgroundColor:
              isDark ? Colors.green.shade300 : Colors.green.shade100,
          side: BorderSide(
            color: isDark ? Colors.green.shade600 : Colors.green.shade300,
          ),
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
        );
      case 'declined':
        return Chip(
          label: Text(
            'Rechazado',
            style: TextStyle(
              color: isDark ? Colors.red.shade900 : Colors.red.shade900,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          backgroundColor: isDark ? Colors.red.shade300 : Colors.red.shade100,
          side: BorderSide(
            color: isDark ? Colors.red.shade600 : Colors.red.shade300,
          ),
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
        );
      default:
        return Chip(
          label: Text(
            'Pendiente',
            style: TextStyle(
              color: isDark ? Colors.orange.shade900 : Colors.orange.shade900,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          backgroundColor:
              isDark ? Colors.orange.shade300 : Colors.orange.shade100,
          side: BorderSide(
            color: isDark ? Colors.orange.shade700 : Colors.orange.shade300,
          ),
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
        );
    }
  }
}
