// Parseo puro de links y texto compartido de mapas (Google / Apple / geo).
// Sin dependencias de Flutter para poder testearlo en unit tests.

class ParsedMapLocation {
  final double? lat;
  final double? lng;
  final String? name;
  final String? url;
  final bool isShortLink;

  const ParsedMapLocation({
    this.lat,
    this.lng,
    this.name,
    this.url,
    this.isShortLink = false,
  });

  bool get hasCoordinates => lat != null && lng != null;
}

final _urlPattern = RegExp(
  r'''https?://[^\s<>"']+''',
  caseSensitive: false,
);

final _rawPair = RegExp(
  r'^\s*(-?\d{1,3}(?:\.\d+)?)\s*,\s*\+?(-?\d{1,3}(?:\.\d+)?)\s*$',
);

final _geoPattern = RegExp(
  r'^geo:(-?\d{1,3}(?:\.\d+)?),(-?\d{1,3}(?:\.\d+)?)',
  caseSensitive: false,
);

final _atPair = RegExp(r'@(-?\d{1,3}(?:\.\d+)?),(-?\d{1,3}(?:\.\d+)?)');
final _bangPair = RegExp(r'!3d(-?\d{1,3}(?:\.\d+)?)!4d(-?\d{1,3}(?:\.\d+)?)');
final _placePath = RegExp(r'/maps/(?:place|search|dir)/([^/?#]+)');

const _shortHosts = {'maps.app.goo.gl', 'maps.apple', 'goo.gl'};

bool isShortMapLink(String? raw) {
  if (raw == null || raw.trim().isEmpty) return false;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.host.isEmpty) return false;
  final host = uri.host.toLowerCase();
  if (host == 'goo.gl') return uri.path.startsWith('/maps/');
  return _shortHosts.contains(host) && uri.path.length > 1;
}

bool isHttpUrl(String? raw) {
  if (raw == null) return false;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null) return false;
  return (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;
}

String? extractFirstUrl(String text) {
  final match = _urlPattern.firstMatch(text);
  if (match == null) return null;
  return match.group(0)!.replaceAll(RegExp(r'[),.;]+$'), '');
}

({double lat, double lng})? parseLatLngPair(String? raw) {
  if (raw == null) return null;
  var cleaned =
      raw.trim().replaceFirst(RegExp(r'^loc:', caseSensitive: false), '');
  try {
    cleaned = Uri.decodeComponent(cleaned);
  } catch (_) {}
  final match = _rawPair.firstMatch(cleaned.split('(').first.trim());
  if (match == null) return null;
  return _validPair(match.group(1)!, match.group(2)!);
}

({double lat, double lng})? _validPair(String latRaw, String lngRaw) {
  final lat = double.tryParse(latRaw);
  final lng = double.tryParse(lngRaw);
  if (lat == null || lng == null) return null;
  if (lat.abs() > 90 || lng.abs() > 180) return null;
  return (lat: lat, lng: lng);
}

String? _cleanName(String? raw) {
  if (raw == null) return null;
  var name = raw.replaceAll('+', ' ').trim();
  try {
    name = Uri.decodeComponent(name);
  } catch (_) {}
  name = name.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (name.isEmpty) return null;
  if (parseLatLngPair(name) != null) return null;
  if (RegExp(r'''^[\d°'"′″.,\s NSEWO+-]+$''', caseSensitive: false)
      .hasMatch(name)) {
    return null;
  }
  return name.length > 255 ? name.substring(0, 255) : name;
}

String? _queryValue(Uri uri, List<String> keys) {
  for (final key in keys) {
    final value = uri.queryParameters[key];
    if (value != null && value.trim().isNotEmpty) return value;
  }
  return null;
}

ParsedMapLocation parseMapInput(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return const ParsedMapLocation();

  final geo = _geoPattern.firstMatch(text);
  if (geo != null) {
    final pair = _validPair(geo.group(1)!, geo.group(2)!);
    String? name;
    final q = Uri.tryParse(text)?.queryParameters['q'];
    if (q != null) {
      final labeled = RegExp(r'\(([^)]+)\)\s*$').firstMatch(q);
      name = _cleanName(labeled?.group(1) ?? q);
    }
    return ParsedMapLocation(
      lat: pair?.lat,
      lng: pair?.lng,
      name: name,
    );
  }

  final rawPair = parseLatLngPair(text);
  if (rawPair != null && !text.contains('http')) {
    return ParsedMapLocation(lat: rawPair.lat, lng: rawPair.lng);
  }

  final url = extractFirstUrl(text) ?? (isHttpUrl(text) ? text : null);
  String? sharedName;
  if (url != null && text.contains('\n')) {
    final firstLine = text.split('\n').first.trim();
    if (firstLine.isNotEmpty && extractFirstUrl(firstLine) == null) {
      sharedName = _cleanName(firstLine);
    }
  }

  if (url == null) {
    return ParsedMapLocation(name: _cleanName(text));
  }

  final parsedUrl = parseMapUrl(url);
  return ParsedMapLocation(
    lat: parsedUrl.lat,
    lng: parsedUrl.lng,
    name: sharedName ?? parsedUrl.name,
    url: url,
    isShortLink: isShortMapLink(url),
  );
}

ParsedMapLocation parseMapUrl(String rawUrl) {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null) {
    return ParsedMapLocation(url: rawUrl);
  }

  final full = '${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';
  ({double lat, double lng})? coords;
  String? name;

  final bang = _bangPair.firstMatch(full);
  if (bang != null) {
    coords = _validPair(bang.group(1)!, bang.group(2)!);
  }

  final place = _placePath.firstMatch(uri.path);
  if (place != null) {
    var segment = place.group(1)!;
    if (uri.path.contains('/maps/dir/')) {
      final parts = uri.path
          .split('/maps/dir/')
          .last
          .split('/')
          .where((s) => s.isNotEmpty && !s.startsWith('@') && !s.startsWith('data='))
          .toList();
      if (parts.isNotEmpty) segment = parts.last;
    }
    if (!segment.startsWith('@') && !segment.startsWith('data=')) {
      coords ??= parseLatLngPair(segment);
      name ??= _cleanName(segment);
    }
  }

  const coordKeys = [
    'q',
    'query',
    'destination',
    'daddr',
    'coordinate',
    'll',
    'center',
    'sll',
  ];
  for (final key in coordKeys) {
    final value = uri.queryParameters[key];
    if (value == null || value.isEmpty) continue;
    final pair = parseLatLngPair(value);
    if (pair != null) {
      coords ??= pair;
      final labeled = RegExp(r'\(([^)]+)\)\s*$').firstMatch(value);
      if (labeled != null) name ??= _cleanName(labeled.group(1));
    } else if (const {'q', 'query', 'destination', 'daddr'}.contains(key)) {
      name ??= _cleanName(value);
    }
  }

  name = _cleanName(_queryValue(uri, ['name', 'address'])) ?? name;

  if (coords == null) {
    final at = _atPair.firstMatch(full);
    if (at != null) coords = _validPair(at.group(1)!, at.group(2)!);
  }

  return ParsedMapLocation(
    lat: coords?.lat,
    lng: coords?.lng,
    name: name,
    url: rawUrl.trim(),
    isShortLink: isShortMapLink(rawUrl),
  );
}

Uri mapsSearchUri(String query) {
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': query,
  });
}

Uri mapsDirectionsUri({
  double? lat,
  double? lng,
  String? query,
  String? url,
}) {
  if (lat != null && lng != null) {
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '$lat,$lng',
    });
  }
  if (url != null && isHttpUrl(url)) {
    return Uri.parse(url);
  }
  return mapsSearchUri(query?.trim().isNotEmpty == true ? query!.trim() : 'mapa');
}
