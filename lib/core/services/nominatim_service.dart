import 'package:dio/dio.dart';

class NominatimPlace {
  final String displayName;
  final double lat;
  final double lng;

  const NominatimPlace({
    required this.displayName,
    required this.lat,
    required this.lng,
  });
}

/// Búsqueda de lugares. Solo se dispara al enviar, nunca en cada tecla.
class NominatimService {
  static const userAgent =
      'KeepSyncSports/1.0 (ar.com.myscode.keepsync; https://myscode.com.ar)';

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://nominatim.openstreetmap.org',
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
      headers: {
        'User-Agent': userAgent,
        'Accept': 'application/json',
      },
    ),
  );

  Future<List<NominatimPlace>> search(String query) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    final response = await _dio.get(
      '/search',
      queryParameters: {
        'q': q,
        'format': 'jsonv2',
        'limit': 6,
        'addressdetails': 0,
      },
    );
    final data = response.data;
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((row) {
          final lat = double.tryParse('${row['lat']}');
          final lng = double.tryParse('${row['lon']}');
          final name = row['display_name']?.toString();
          if (lat == null || lng == null || name == null) return null;
          return NominatimPlace(displayName: name, lat: lat, lng: lng);
        })
        .whereType<NominatimPlace>()
        .toList();
  }
}
