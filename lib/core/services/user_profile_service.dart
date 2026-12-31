import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:dio/dio.dart';
import 'package:sportify_amateur/core/common/dio_client.dart';
import 'package:sportify_amateur/models/user_profile.dart';

class UserProfileService {
  final Dio _dio = DioClient.instance;

  static String errorMessage(Object error) => ApiErrorMessages.from(error);

  Future<UserProfile> getProfile() async {
    try {
      final response = await _dio.get('/users/profile');
      if (response.statusCode == 200) {
        final data = Map<String, dynamic>.from(response.data as Map);
        return UserProfile.fromJson(data);
      }
      throw Exception('Error al obtener perfil');
    } on DioException {
      rethrow;
    } catch (e) {
      throw AppException.from(e, fallback: 'Error al obtener perfil. Intentá de nuevo.');
    }
  }

  Future<UserProfile> updateProfile(Map<String, dynamic> profileData) async {
    try {
      final response = await _dio.put('/users/profile', data: profileData);
      if (response.statusCode == 200) {
        final data = Map<String, dynamic>.from(response.data as Map);
        return UserProfile.fromJson(data);
      }
      throw Exception('Error al actualizar perfil');
    } on DioException {
      rethrow;
    } catch (e) {
      throw AppException.from(e, fallback: 'Error al actualizar perfil. Intentá de nuevo.');
    }
  }

  Future<String?> updateAvatar(String image) async {
    try {
      final response = await _dio.put(
        '/users/profile/avatar',
        data: {'image': image},
      );
      if (response.statusCode == 200) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final url = data['avatarUrl']?.toString().trim();
        return (url == null || url.isEmpty) ? null : url;
      }
      throw Exception('Error al actualizar la foto');
    } on DioException {
      rethrow;
    } catch (e) {
      throw AppException.from(
        e,
        fallback: 'Error al actualizar la foto. Intentá de nuevo.',
      );
    }
  }

  Future<void> removeAvatar() async {
    try {
      final response = await _dio.delete('/users/profile/avatar');
      if (response.statusCode == 200 || response.statusCode == 204) {
        return;
      }
      throw Exception('Error al quitar la foto');
    } on DioException {
      rethrow;
    } catch (e) {
      throw AppException.from(
        e,
        fallback: 'Error al quitar la foto. Intentá de nuevo.',
      );
    }
  }

  Future<Map<String, dynamic>> getProfileCompletion() async {
    try {
      final response = await _dio.get('/users/profile/completion');
      if (response.statusCode == 200) {
        final data = Map<String, dynamic>.from(response.data as Map);
        return <String, dynamic>{
          'completion': data['completion'] ?? 0,
          'missingFields': List<String>.from(data['missingFields'] ?? []),
        };
      }
      throw Exception('Error al obtener progreso del perfil');
    } catch (e) {
      throw AppException.from(e);
    }
  }

  // Métodos de utilidad para el onboarding
  Future<void> updateBasicInfo({
    String? firstName,
    String? lastName,
    String? phone,
    DateTime? fechaNacimiento,
    String? avatarUrl,
  }) async {
    final data = <String, dynamic>{};
    if (firstName != null) data['firstName'] = firstName;
    if (lastName != null) data['lastName'] = lastName;
    if (phone != null) data['phone'] = phone;
    if (fechaNacimiento != null)
      data['fechaNacimiento'] = fechaNacimiento.toIso8601String();
    if (avatarUrl != null) data['avatarUrl'] = avatarUrl;

    await updateProfile(data);
  }

  Future<void> updateLocationInfo({
    String? ciudad,
    String? provincia,
    String? pais,
  }) async {
    final data = <String, dynamic>{};
    if (ciudad != null) data['ciudad'] = ciudad;
    if (provincia != null) data['provincia'] = provincia;
    if (pais != null) data['pais'] = pais;

    await updateProfile(data);
  }

  Future<void> updateSportsInfo({
    String? bio,
    String? experienciaDeportiva,
  }) async {
    final data = <String, dynamic>{};
    if (bio != null) data['bio'] = bio;
    if (experienciaDeportiva != null)
      data['experienciaDeportiva'] = experienciaDeportiva;

    await updateProfile(data);
  }

  Future<void> completeOnboarding() async {
    await updateProfile({
      'estadoRegistro': 'completed',
      'profileCompletion': 100,
    });
  }
}
