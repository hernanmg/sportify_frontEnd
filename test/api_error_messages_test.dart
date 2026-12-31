import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';

DioException _http(int status, dynamic message, {String path = '/teams'}) {
  final opts = RequestOptions(path: path);
  return DioException(
    requestOptions: opts,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: opts,
      statusCode: status,
      data: {'message': message},
    ),
  );
}

void main() {
  test('traduce errores HTTP genéricos', () {
    expect(ApiErrorMessages.from(_http(401, 'Unauthorized')),
        ApiErrorMessages.sessionExpired);
    expect(
        ApiErrorMessages.from(_http(403, 'User does not have the required role')),
        ApiErrorMessages.forbidden);
    expect(ApiErrorMessages.from(_http(500, 'Internal server error')),
        ApiErrorMessages.server);
    expect(ApiErrorMessages.from(_http(400, ['name must be a string'])),
        ApiErrorMessages.invalidData);
    expect(
        ApiErrorMessages.from(
            _http(401, 'Contraseña incorrecta', path: '/auth/login')),
        contains('email o la contraseña'));
  });

  test('conserva mensajes de negocio en español', () {
    const msg = 'El jugador ya está registrado en Libre';
    expect(ApiErrorMessages.from(_http(409, msg)), msg);
    expect(AppException.from(_http(409, msg)).toString(), msg);
    expect(AppException.from(_http(409, msg)).statusCode, 409);
    expect(ApiErrorMessages.from(Exception('Elegí una categoría')),
        'Elegí una categoría');
  });

  test('limpia textos técnicos', () {
    expect(ApiErrorMessages.from('Unauthorized'),
        ApiErrorMessages.sessionExpired);
    expect(
        ApiErrorMessages.from(Exception(
            'Error de conexión: DioException [bad response]: status code of 401')),
        ApiErrorMessages.sessionExpired);
    expect(ApiErrorMessages.from(Exception('Error al guardar: Null check operator')),
        'Error al guardar. Intentá de nuevo.');
    expect(ApiErrorMessages.from(const FormatException('x')),
        ApiErrorMessages.badResponse);
  });
}
