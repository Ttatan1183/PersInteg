//El Repositorio de Autenticación (Data Layer)
//Ahora necesitamos el "obrero" que tomará el correo y la contraseña de la pantalla
// y los enviará a las rutas /auth/login y /auth/register de tu API.

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

// Proveedor del repositorio
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final dio = ref.watch(dioProvider);
  return AuthRepository(dio);
});

class AuthRepository {
  final Dio _dio;

  AuthRepository(this._dio);

  Future<String> login(String email, String password) async {
    try {
      final response = await _dio.post(
        '/auth/login',
        data: {'email': email, 'password': password},
      );

      // Retornamos el token JWT que nos da NestJS
      return response.data['access_token'];
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<String> register(String email, String password, String name) async {
    try {
      final response = await _dio.post(
        '/auth/register',
        data: {'email': email, 'password': password, 'name': name},
      );

      // Retornamos el token JWT
      return response.data['access_token'];
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  String _handleError(DioException e) {
    if (e.response != null && e.response?.data != null) {
      return e.response?.data['message'] ?? 'Error de servidor';
    }
    return 'Error de conexión. Verifica tu internet o el servidor.';
  }
}
