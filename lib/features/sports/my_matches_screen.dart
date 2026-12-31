import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:intl/intl.dart';
import 'package:sportify_amateur/core/services/convocations_service.dart';
import 'package:sportify_amateur/features/sports/post_match_screen.dart';
import 'package:sportify_amateur/models/sport_event.dart';
import 'package:sportify_amateur/models/event_location.dart';
import 'package:sportify_amateur/widgets/event_location_display.dart';
import 'package:sportify_amateur/widgets/participation_response_actions.dart';

/// Partidos del jugador (convocado) con acceso a votación post-partido.
class MyMatchesScreen extends StatefulWidget {
  const MyMatchesScreen({super.key});

  @override
  State<MyMatchesScreen> createState() => _MyMatchesScreenState();
}

class _MyMatchesScreenState extends State<MyMatchesScreen> {
  final _service = ConvocationsService();
  List<SportEvent> _matches = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _service.getMyConvocations();
      if (!mounted) return;
      setState(() {
        _matches = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiErrorMessages.from(e)), backgroundColor: KeepSyncColors.flare),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis partidos'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _matches.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 80),
                        Center(child: Text('No tenés convocatorias')),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _matches.length,
                      itemBuilder: (_, i) {
                        final m = _matches[i];
                        final dateStr =
                            DateFormat('dd/MM/yyyy HH:mm').format(m.eventDate);
                        final canPost = canOpenPostMatch(m);
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              children: [
                                ListTile(
                                  leading: Icon(
                                    m.isOfficialMatch
                                        ? Icons.emoji_events
                                        : Icons.sports_soccer,
                                    color: Colors.green,
                                  ),
                                  title: Text(m.title),
                                  subtitle: Text(
                                    '${m.opponentName ?? 'Rival'} · $dateStr',
                                  ),
                                  trailing: canPost
                                      ? const Icon(Icons.how_to_vote)
                                      : null,
                                  onTap: canPost
                                      ? () async {
                                          await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => PostMatchScreen(
                                                eventId: m.id,
                                                eventTitle: m.title,
                                              ),
                                            ),
                                          );
                                          if (mounted) await _load();
                                        }
                                      : null,
                                ),
                                if (m.location != null ||
                                    m.locationLat != null ||
                                    (m.locationUrl != null &&
                                        m.locationUrl!.isNotEmpty))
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
                                        location: m.location,
                                        locationLat: m.locationLat,
                                        locationLng: m.locationLng,
                                        locationUrl: m.locationUrl,
                                      ),
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: ParticipationResponseActions(
                                    event: m,
                                    status: m.myParticipationStatus,
                                    useConvocationApi: true,
                                    onChanged: _load,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
