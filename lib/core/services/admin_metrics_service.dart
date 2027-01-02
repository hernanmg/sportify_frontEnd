import 'package:dio/dio.dart';
import 'package:sportify_amateur/core/common/dio_client.dart';

class AdminMetricsService {
  final Dio _dio = DioClient.instance;

  Future<Map<String, dynamic>> getDashboardMetrics({
    String userRole = 'player',
  }) async {
    final response = await _dio.get(
      '/admin/metrics',
      queryParameters: {'context': userRole},
    );
    if (response.statusCode == 200 && response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }
    throw Exception('Error al obtener métricas');
  }
}
