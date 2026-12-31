import 'package:dio/dio.dart';
import 'package:sportify_amateur/core/common/dio_client.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:sportify_amateur/core/utils/map_link_parser.dart';

class MapLinksService {
  final Dio _dio = DioClient.instance;

  Future<ParsedMapLocation> resolve(String url) async {
    try {
      final response = await _dio.post('/map-links/resolve', data: {'url': url});
      final data = Map<String, dynamic>.from(response.data as Map);
      return ParsedMapLocation(
        lat: _asDouble(data['lat']),
        lng: _asDouble(data['lng']),
        name: data['name']?.toString(),
        url: (data['url'] ?? url).toString(),
        isShortLink: true,
      );
    } catch (e) {
      throw AppException.from(e);
    }
  }

  double? _asDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
