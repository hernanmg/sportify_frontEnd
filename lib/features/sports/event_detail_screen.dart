import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/core/services/auth_storage_services.dart';
import 'package:sportify_amateur/core/services/sport_events_service.dart';
import 'package:sportify_amateur/core/utils/user_capabilities.dart';
import 'package:sportify_amateur/models/sport_event.dart';
import 'package:sportify_amateur/models/event_location.dart';
import 'package:sportify_amateur/widgets/event_location_display.dart';
import 'package:sportify_amateur/widgets/participation_response_actions.dart';
import 'package:sportify_amateur/widgets/player_avatar.dart';
import 'package:sportify_amateur/features/sports/event_form_screen.dart';
import 'package:sportify_amateur/features/sports/social_event_expenses_screen.dart';
import 'package:sportify_amateur/features/sports/event_attendance_screen.dart';
import 'package:sportify_amateur/features/sports/widgets/training_event_finance_card.dart';
import 'package:sportify_amateur/features/sports/post_match_screen.dart';
import 'package:sportify_amateur/features/sports/convocation_form_screen.dart';

class EventDetailScreen extends StatefulWidget {
  final SportEvent event;

  const EventDetailScreen({Key? key, required this.event}) : super(key: key);

  @override
  _EventDetailScreenState createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  late SportEvent _event;
  bool _isManager = false;
  bool _canTakeAttendance = false;
  bool _canEdit = false;
  bool _canDelete = false;
  bool _canManageConvocation = false;
  final _eventsService = SportEventsService();
  int? _userId;

  @override
  void initState() {
    super.initState();
    _event = widget.event;
    _loadRole();
  }

  Future<void> _loadRole() async {
    final role = await AuthStorageService().getRole();
    final userIdStr = await AuthStorageService().getUserId();
    final staff = UserCapabilities.canManageSportsEvents(role);
    if (mounted) {
      setState(() {
        _isManager = staff;
        _canTakeAttendance = staff;
        _canEdit = staff;
        _canDelete = staff;
        _canManageConvocation =
            UserCapabilities.canManageConvocations(role);
        _userId = userIdStr != null ? int.tryParse(userIdStr) : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_event.title),
        actions: [
          if (_canEdit)
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: 'Editar evento',
              onPressed: _editEvent,
            ),
          if (_canDelete)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Eliminar evento',
              onPressed: _deleteEvent,
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildEventHeader(),
            _buildMyResponseSection(),
            _buildEventDetails(),
            _buildParticipantsSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildEventHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _getEventColor(_event.type),
            _getEventColor(_event.type).withOpacity(0.7),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _getEventIcon(_event.type),
                size: 32,
                color: Colors.white,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _event.title,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      _event.typeDisplayName,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStatusChip(_event.status),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.access_time, color: Colors.white70, size: 20),
              const SizedBox(width: 8),
              Text(
                _event.formattedDate,
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Text(
                _event.timeUntilEvent,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          if (_event.location != null ||
              _event.locationLat != null ||
              (_event.locationUrl != null && _event.locationUrl!.isNotEmpty)) ...[
            const SizedBox(height: 8),
            EventLocationDisplay(
              foreground: Colors.white,
              location: EventLocationValue.fromEvent(
                location: _event.location,
                locationLat: _event.locationLat,
                locationLng: _event.locationLng,
                locationUrl: _event.locationUrl,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? get _myStatus {
    if (_event.myParticipationStatus != null) {
      return _event.myParticipationStatus;
    }
    if (_userId == null) return null;
    for (final p in _event.participants) {
      if (p.userId == _userId) return p.status.value;
    }
    return null;
  }

  bool get _isParticipant {
    if (_userId == null) return _event.myParticipationStatus != null;
    return _event.participants.any((p) => p.userId == _userId) ||
        _event.myParticipationStatus != null;
  }

  Future<void> _reloadEvent() async {
    try {
      final refreshed = await _eventsService.getEventById(_event.id);
      if (mounted) setState(() => _event = refreshed);
    } catch (_) {}
  }

  Widget _buildMyResponseSection() {
    if (!_isParticipant) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ParticipationResponseActions(
        event: _event,
        status: _myStatus,
        useConvocationApi: _event.type == SportEventType.match,
        onChanged: _reloadEvent,
      ),
    );
  }

  Widget _buildEventDetails() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (_event.description != null) ...[
            _buildDetailCard(
              'Descripción',
              Icons.description,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _event.description!,
                    style: const TextStyle(fontSize: 16),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          _buildDetailCard(
            'Información General',
            Icons.info,
            Column(
              children: [
                _buildDetailRow(
                    'Duración',
                    _event.durationMinutes != null
                        ? '${_event.durationMinutes} minutos'
                        : 'No especificada'),
                _buildDetailRow('Participantes', '${_event.participantCount}'),
                if (_event.maxParticipants != null)
                  _buildDetailRow(
                      'Máximo participantes', '${_event.maxParticipants}'),
                _buildDetailRow('Requiere confirmación',
                    _event.requiresConfirmation ? 'Sí' : 'No'),
                if (_event.confirmationDeadline != null)
                  _buildDetailRow('Fecha límite confirmación',
                      '${_event.confirmationDeadline!.day.toString().padLeft(2, '0')}/${_event.confirmationDeadline!.month.toString().padLeft(2, '0')}/${_event.confirmationDeadline!.year} ${_event.confirmationDeadline!.hour.toString().padLeft(2, '0')}:${_event.confirmationDeadline!.minute.toString().padLeft(2, '0')}'),
              ],
            ),
          ),
          if (_event.type == SportEventType.training) ...[
            const SizedBox(height: 16),
            TrainingEventFinanceCard(
              event: _event,
              isManager: _isManager,
            ),
            if (_canTakeAttendance) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            EventAttendanceScreen(eventId: _event.id),
                      ),
                    );
                  },
                  icon: const Icon(Icons.fact_check),
                  label: const Text('Tomar asistencia'),
                ),
              ),
            ],
          ],
          if (_event.type == SportEventType.match) ...[
            const SizedBox(height: 16),
            _buildMatchDetails(),
            if (_canManageConvocation) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ConvocationFormScreen(
                          existing: _event,
                          isOfficial: _event.isOfficialMatch,
                          initialTeamId: _event.teamId,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.group_add_outlined),
                  label: const Text('1. Armar convocatoria'),
                ),
              ),
            ],
            if (_canTakeAttendance) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            EventAttendanceScreen(eventId: _event.id),
                      ),
                    );
                  },
                  icon: const Icon(Icons.fact_check),
                  label: const Text('Tomar asistencia'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PostMatchScreen(
                          eventId: _event.id,
                          eventTitle: _event.title,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.sports_soccer),
                  label: const Text('2. Cancha / Gestionar partido'),
                ),
              ),
            ],
          ],
          if (_event.type == SportEventType.social) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _openSocialExpenses,
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: const Text('Gastos del evento'),
              ),
            ),
            if (_event.hasExpenses) ...[
              const SizedBox(height: 16),
              _buildSocialDetails(),
            ],
          ],
          if (_event.notes != null) ...[
            const SizedBox(height: 16),
            _buildDetailCard(
              'Notas',
              Icons.note,
              Text(
                _event.notes!,
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMatchDetails() {
    return _buildDetailCard(
      'Detalles del Partido',
      Icons.sports_soccer,
      Column(
        children: [
          if (_event.opponentName != null)
            _buildDetailRow('Rival', _event.opponentName!),
          _buildDetailRow('Tipo', _event.isHomeMatch ? 'Local' : 'Visitante'),
          _buildDetailRow(
              'Modalidad', _event.isOfficialMatch ? 'Oficial' : 'Amistoso'),
          if (_event.isOfficialMatch)
            _buildDetailRow('Requisitos', 'Solo jugadores con cuotas al día'),
        ],
      ),
    );
  }

  Widget _buildSocialDetails() {
    return _buildDetailCard(
      'Detalles del Evento Social',
      Icons.celebration,
      Column(
        children: [
          _buildDetailRow(
              'Gastos compartidos', _event.hasExpenses ? 'Sí' : 'No'),
          if (_event.estimatedCost != null)
            _buildDetailRow('Costo estimado',
                '\$${_event.estimatedCost!.toStringAsFixed(2)}'),
        ],
      ),
    );
  }

  Widget _buildParticipantsSection() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: _buildDetailCard(
        'Participantes (${_event.participantCount})',
        Icons.people,
        Column(
          children: [
            if (_event.visibleParticipants.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildParticipantStat(
                      'Confirmados', _event.confirmedCount, Colors.green),
                  _buildParticipantStat(
                      'Pendientes', _event.pendingCount, Colors.orange),
                  _buildParticipantStat(
                      'Rechazados', _event.declinedCount, Colors.red),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              ..._event.visibleParticipants
                  .map((participant) => _buildParticipantTile(participant)),
            ] else ...[
              const Text(
                'No hay participantes registrados',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _addParticipants,
                icon: const Icon(Icons.person_add),
                label: const Text('Agregar Participantes'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailCard(String title, IconData icon, Widget content) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: _getEventColor(_event.type)),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            content,
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantStat(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildParticipantTile(EventParticipant participant) {
    return ListTile(
      leading: PlayerAvatar(
        avatarUrl: participant.avatarUrl,
        displayName: participant.userName,
        radius: 22,
        backgroundColor:
            _getParticipantStatusColor(participant.status).withOpacity(0.15),
      ),
      title: Text(participant.userName),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(participant.roleDisplayName),
          if (participant.playingPosition != null)
            Text('Posición: ${participant.playingPosition}'),
          if (participant.notes != null) Text('Nota: ${participant.notes}'),
        ],
      ),
      trailing: Chip(
        label: Text(
          participant.statusDisplayName,
          style: TextStyle(
            color: _getParticipantStatusColor(participant.status),
            fontSize: 12,
          ),
        ),
        backgroundColor:
            _getParticipantStatusColor(participant.status).withOpacity(0.1),
      ),
    );
  }

  Widget _buildStatusChip(SportEventStatus status) {
    Color color;
    String label;

    switch (status) {
      case SportEventStatus.draft:
        color = Colors.grey;
        label = 'Borrador';
        break;
      case SportEventStatus.scheduled:
        color = Colors.blue;
        label = 'Programado';
        break;
      case SportEventStatus.confirmed:
        color = Colors.green;
        label = 'Confirmado';
        break;
      case SportEventStatus.inProgress:
        color = Colors.amber;
        label = 'En progreso';
        break;
      case SportEventStatus.completed:
        color = Colors.teal;
        label = 'Completado';
        break;
      case SportEventStatus.cancelled:
        color = Colors.red;
        label = 'Cancelado';
        break;
      case SportEventStatus.postponed:
        color = Colors.orange;
        label = 'Pospuesto';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Color _getEventColor(SportEventType type) {
    switch (type) {
      case SportEventType.training:
        return Colors.orange;
      case SportEventType.match:
        return Colors.green;
      case SportEventType.social:
        return Colors.pink;
      case SportEventType.meeting:
        return Colors.blue;
    }
  }

  IconData _getEventIcon(SportEventType type) {
    switch (type) {
      case SportEventType.training:
        return Icons.fitness_center;
      case SportEventType.match:
        return Icons.sports_soccer;
      case SportEventType.social:
        return Icons.celebration;
      case SportEventType.meeting:
        return Icons.meeting_room;
    }
  }

  Color _getParticipantStatusColor(ParticipantStatus status) {
    switch (status) {
      case ParticipantStatus.confirmed:
        return Colors.green;
      case ParticipantStatus.pending:
        return Colors.orange;
      case ParticipantStatus.declined:
        return Colors.red;
      case ParticipantStatus.noResponse:
        return Colors.grey;
    }
  }

  IconData _getParticipantStatusIcon(ParticipantStatus status) {
    switch (status) {
      case ParticipantStatus.confirmed:
        return Icons.check_circle;
      case ParticipantStatus.pending:
        return Icons.schedule;
      case ParticipantStatus.declined:
        return Icons.cancel;
      case ParticipantStatus.noResponse:
        return Icons.help;
    }
  }

  void _openSocialExpenses() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => SocialEventExpensesScreen(
          eventId: _event.id,
          eventTitle: _event.title,
        ),
      ),
    );
  }

  void _editEvent() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EventFormScreen(event: _event),
      ),
    );

    if (result == true && mounted) {
      try {
        final refreshed = await _eventsService.getEventById(_event.id);
        setState(() => _event = refreshed);
      } catch (_) {}
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Evento actualizado'),
          backgroundColor: KeepSyncColors.turf,
        ),
      );
    }
  }

  Future<void> _deleteEvent() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar evento'),
        content: Text(
          '¿Eliminar "${_event.title}"?\n'
          'Se borrará aunque sea un evento pasado, junto con datos asociados.',
        ),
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
    if (ok != true) return;
    try {
      await _eventsService.deleteEvent(_event.id);
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Evento eliminado'),
          backgroundColor: KeepSyncColors.turf,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo eliminar: ${ApiErrorMessages.from(e)}'),
          backgroundColor: KeepSyncColors.flare,
        ),
      );
    }
  }

  void _addParticipants() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Agregar Participantes'),
        content:
            const Text('Funcionalidad de agregar participantes en desarrollo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}
