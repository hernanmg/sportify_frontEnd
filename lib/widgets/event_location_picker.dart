import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:sportify_amateur/core/services/map_links_service.dart';
import 'package:sportify_amateur/core/services/nominatim_service.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:sportify_amateur/core/utils/map_link_parser.dart';
import 'package:sportify_amateur/models/event_location.dart';
import 'package:url_launcher/url_launcher.dart';

const _cordoba = LatLng(-31.4201, -64.1888);
const _osmPackage = 'ar.com.myscode.keepsync';

class EventLocationPicker extends StatefulWidget {
  final EventLocationValue value;
  final ValueChanged<EventLocationValue> onChanged;
  final String label;
  final bool requiredField;
  final TextEditingController? textController;

  const EventLocationPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Ubicación',
    this.requiredField = false,
    this.textController,
  });

  @override
  State<EventLocationPicker> createState() => _EventLocationPickerState();
}

class _EventLocationPickerState extends State<EventLocationPicker> {
  late final TextEditingController _controller;
  late final bool _ownsController;
  final _mapLinks = MapLinksService();
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.textController == null;
    _controller = widget.textController ?? TextEditingController(text: widget.value.text);
    if (widget.textController != null &&
        widget.textController!.text.isEmpty &&
        widget.value.text.isNotEmpty) {
      widget.textController!.text = widget.value.text;
    }
  }

  @override
  void didUpdateWidget(covariant EventLocationPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value.text != _controller.text &&
        widget.value.text != oldWidget.value.text) {
      _controller.text = widget.value.text;
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  void _emit(EventLocationValue next) {
    if (_controller.text != next.text) {
      _controller.text = next.text;
    }
    widget.onChanged(next);
  }

  Future<void> _pickOnMap() async {
    final result = await Navigator.push<EventLocationValue>(
      context,
      MaterialPageRoute(
        builder: (_) => _MapPickScreen(initial: widget.value),
      ),
    );
    if (result != null) _emit(result);
  }

  Future<void> _openGoogleAndPaste() async {
    final query = widget.value.text.trim().isNotEmpty
        ? widget.value.text.trim()
        : 'Córdoba, Argentina';
    try {
      await launchUrl(
        mapsSearchUri(query),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiErrorMessages.from(e))),
      );
    }
    if (!mounted) return;
    await _pasteFromClipboard();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (raw.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El portapapeles está vacío. Copiá el link de Maps y volvé.'),
        ),
      );
      return;
    }
    await _applyParsed(raw);
  }

  Future<void> _applyParsed(String raw) async {
    setState(() => _resolving = true);
    try {
      var parsed = parseMapInput(raw);
      if (parsed.isShortLink && parsed.url != null) {
        try {
          final resolved = await _mapLinks.resolve(parsed.url!);
          parsed = ParsedMapLocation(
            lat: resolved.lat ?? parsed.lat,
            lng: resolved.lng ?? parsed.lng,
            name: parsed.name ?? resolved.name,
            url: parsed.url,
            isShortLink: true,
          );
        } catch (_) {
          // Conservamos el URL aunque no se puedan extraer coordenadas.
        }
      }
      final nextText = (parsed.name?.trim().isNotEmpty == true)
          ? parsed.name!.trim()
          : (widget.value.text.trim().isNotEmpty
              ? widget.value.text.trim()
              : (parsed.url ?? raw));
      _emit(
        EventLocationValue(
          text: nextText,
          lat: parsed.lat,
          lng: parsed.lng,
          url: parsed.url ?? widget.value.url,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            parsed.hasCoordinates
                ? 'Ubicación tomada del mapa'
                : 'Guardamos el link. Si no hay pin, igual podés usarlo para llegar.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _controller,
          decoration: InputDecoration(
            labelText: widget.requiredField ? '${widget.label} *' : widget.label,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.location_on),
          ),
          validator: widget.requiredField
              ? (v) => v == null || v.trim().isEmpty ? 'Requerido' : null
              : null,
          onChanged: (text) {
            widget.onChanged(
              widget.value.copyWith(
                text: text,
                clearCoords: true,
                clearUrl: true,
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _resolving ? null : _pickOnMap,
              icon: const Icon(Icons.map_outlined),
              label: const Text('Elegir en el mapa'),
            ),
            OutlinedButton.icon(
              onPressed: _resolving ? null : _openGoogleAndPaste,
              icon: const Icon(Icons.travel_explore),
              label: const Text('Abrir Google Maps'),
            ),
            TextButton.icon(
              onPressed: _resolving ? null : _pasteFromClipboard,
              icon: const Icon(Icons.content_paste),
              label: const Text('Pegar link'),
            ),
          ],
        ),
        if (_resolving)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),
        if (widget.value.hasCoordinates)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Pin: ${widget.value.lat!.toStringAsFixed(5)}, ${widget.value.lng!.toStringAsFixed(5)}',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _MapPickScreen extends StatefulWidget {
  final EventLocationValue initial;

  const _MapPickScreen({required this.initial});

  @override
  State<_MapPickScreen> createState() => _MapPickScreenState();
}

class _MapPickScreenState extends State<_MapPickScreen> {
  final _searchController = TextEditingController();
  final _nominatim = NominatimService();
  final _mapController = MapController();
  late LatLng _pin;
  String? _name;
  bool _searching = false;
  List<NominatimPlace> _results = [];

  @override
  void initState() {
    super.initState();
    _pin = widget.initial.hasCoordinates
        ? LatLng(widget.initial.lat!, widget.initial.lng!)
        : _cordoba;
    _name = widget.initial.text.trim().isEmpty ? null : widget.initial.text.trim();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _searchController.text.trim();
    if (q.length < 3) return;
    setState(() => _searching = true);
    try {
      final results = await _nominatim.search(q);
      if (!mounted) return;
      setState(() => _results = results);
      if (results.isNotEmpty) {
        _goTo(LatLng(results.first.lat, results.first.lng), results.first.displayName);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No encontramos ese lugar')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiErrorMessages.from(e))),
      );
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _goTo(LatLng point, String? name) {
    setState(() {
      _pin = point;
      if (name != null && name.trim().isNotEmpty) _name = name.trim();
    });
    _mapController.move(point, 16);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Elegir ubicación'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(
                context,
                EventLocationValue(
                  text: _name ??
                      '${_pin.latitude.toStringAsFixed(5)}, ${_pin.longitude.toStringAsFixed(5)}',
                  lat: _pin.latitude,
                  lng: _pin.longitude,
                  url: widget.initial.url,
                ),
              );
            },
            child: const Text('Listo'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'Buscar lugar (Enter)',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: _searching
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                  onPressed: _searching ? null : _search,
                ),
              ),
            ),
          ),
          if (_results.isNotEmpty)
            SizedBox(
              height: 88,
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (_, i) {
                  final place = _results[i];
                  return ListTile(
                    dense: true,
                    title: Text(
                      place.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _goTo(
                      LatLng(place.lat, place.lng),
                      place.displayName,
                    ),
                  );
                },
              ),
            ),
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _pin,
                initialZoom: widget.initial.hasCoordinates ? 16 : 13,
                onTap: (_, point) => _goTo(point, _name),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: _osmPackage,
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _pin,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.location_on,
                        color: KeepSyncColors.flare,
                        size: 40,
                      ),
                    ),
                  ],
                ),
                SimpleAttributionLayer.singleLink(
                  text: '© OpenStreetMap contributors',
                  onTap: () => launchUrl(
                    Uri.parse('https://www.openstreetmap.org/copyright'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
