import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:sportify_amateur/core/utils/map_link_parser.dart';
import 'package:sportify_amateur/models/event_location.dart';
import 'package:url_launcher/url_launcher.dart';

class EventLocationDisplay extends StatelessWidget {
  final EventLocationValue location;
  final bool compact;
  final Color? foreground;
  final bool showDirections;

  const EventLocationDisplay({
    super.key,
    required this.location,
    this.compact = false,
    this.foreground,
    this.showDirections = true,
  });

  Future<void> _open(BuildContext context) async {
    final uri = mapsDirectionsUri(
      lat: location.lat,
      lng: location.lng,
      query: location.text,
      url: location.url,
    );
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el mapa')),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiErrorMessages.from(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (location.text.trim().isEmpty &&
        !location.hasCoordinates &&
        (location.url == null || location.url!.isEmpty)) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final color = foreground ?? scheme.onSurface;
    final label = location.text.trim().isNotEmpty
        ? location.text.trim()
        : (location.hasCoordinates
            ? '${location.lat!.toStringAsFixed(5)}, ${location.lng!.toStringAsFixed(5)}'
            : 'Ubicación');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.location_on, size: compact ? 16 : 20, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: compact ? 13 : 16,
                ),
              ),
            ),
          ],
        ),
        if (showDirections && location.canOpenMaps)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _open(context),
              icon: Icon(
                Icons.directions,
                size: 18,
                color: foreground ?? KeepSyncColors.pitchBlue,
              ),
              label: Text(
                'Cómo llegar',
                style: TextStyle(color: foreground ?? KeepSyncColors.pitchBlue),
              ),
            ),
          ),
      ],
    );
  }
}
