import 'package:dio/dio.dart';
import 'package:sportify_amateur/core/common/dio_client.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';

class PasswordService {
  final Dio _dio = DioClient.instance;

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _dio.put('/users/profile/change-password', data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });

      if (response.statusCode != 200) {
        throw Exception('Error al cambiar la contraseña');
      }
    } catch (e) {
      throw AppException.from(e,
          fallback: 'No pudimos cambiar la contraseña. Intentá de nuevo.');
    }
  }
}
