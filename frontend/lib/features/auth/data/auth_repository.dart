import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(dioProvider));
});

class AuthSession {
  const AuthSession({required this.accessToken, required this.userId});

  final String accessToken;
  final String userId;
}

class AuthUser {
  const AuthUser({required this.id});

  final String id;
}

class AuthRepository {
  AuthRepository(this._dio);

  final Dio _dio;

  Future<AuthSession> login(String email, String password) async {
    try {
      final response = await _dio.post(
        '/auth/login',
        data: {'email': email, 'password': password},
      );
      return _readAuthSession(response.data);
    } on DioException catch (error) {
      throw _handleError(error);
    }
  }

  Future<AuthSession> register(
    String email,
    String password,
    String name,
  ) async {
    try {
      final response = await _dio.post(
        '/auth/register',
        data: {'email': email, 'password': password, 'name': name},
      );
      return _readAuthSession(response.data);
    } on DioException catch (error) {
      throw _handleError(error);
    }
  }

  Future<AuthUser> getCurrentUser() async {
    final response = await _dio.get('/users/me');
    final user = _readMap(response.data, 'current user');
    final id = user['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('The current-user response has no user id.');
    }
    return AuthUser(id: id);
  }

  Future<void> deleteAccount() async {
    await _dio.delete<void>('/users/me');
  }

  AuthSession _readAuthSession(Object? value) {
    final response = _readMap(value, 'authentication');
    final accessToken = response['access_token'];
    final user = response['user'];
    if (accessToken is! String || accessToken.isEmpty) {
      throw const FormatException('The authentication response has no token.');
    }

    final userRecord = _readMap(user, 'user');
    final userId = userRecord['id'];
    if (userId is! String || userId.isEmpty) {
      throw const FormatException(
        'The authentication response has no user id.',
      );
    }
    return AuthSession(accessToken: accessToken, userId: userId);
  }

  Map<String, Object?> _readMap(Object? value, String fieldName) {
    if (value is Map<String, Object?>) {
      return value;
    }
    throw FormatException('The $fieldName response is not an object.');
  }

  String _handleError(DioException error) {
    final responseData = error.response?.data;
    if (responseData is Map<String, Object?>) {
      final message = responseData['message'];
      if (message is String) {
        return message;
      }
      if (message is List<Object?>) {
        return message.whereType<String>().join(', ');
      }
    }
    return 'Error de conexión. Verifica tu internet o el servidor.';
  }
}
