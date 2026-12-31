double? parseLocationDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

class EventLocationValue {
  final String text;
  final double? lat;
  final double? lng;
  final String? url;

  const EventLocationValue({
    this.text = '',
    this.lat,
    this.lng,
    this.url,
  });

  bool get hasCoordinates => lat != null && lng != null;

  bool get canOpenMaps =>
      hasCoordinates ||
      (url != null && url!.trim().isNotEmpty) ||
      text.trim().isNotEmpty;

  EventLocationValue copyWith({
    String? text,
    double? lat,
    double? lng,
    String? url,
    bool clearCoords = false,
    bool clearUrl = false,
  }) {
    return EventLocationValue(
      text: text ?? this.text,
      lat: clearCoords ? null : (lat ?? this.lat),
      lng: clearCoords ? null : (lng ?? this.lng),
      url: clearUrl ? null : (url ?? this.url),
    );
  }

  Map<String, dynamic> toPayload() {
    return {
      'location': text.trim().isEmpty ? null : text.trim(),
      'locationLat': lat,
      'locationLng': lng,
      'locationUrl': (url == null || url!.trim().isEmpty) ? null : url!.trim(),
    };
  }

  factory EventLocationValue.fromEvent({
    String? location,
    double? locationLat,
    double? locationLng,
    String? locationUrl,
  }) {
    return EventLocationValue(
      text: location ?? '',
      lat: locationLat,
      lng: locationLng,
      url: locationUrl,
    );
  }
}
