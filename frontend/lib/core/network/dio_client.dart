import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session_expiration.dart';
import '../storage/secure_storage_service.dart';

const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

final dioProvider = Provider<Dio>((ref) {
  final baseUrl = apiBaseUrl.trim();
  if (baseUrl.isEmpty) {
    throw StateError(
      'API_BASE_URL is required. Pass it with --dart-define=API_BASE_URL=...',
    );
  }

  return createDioClient(
    baseUrl: baseUrl,
    secureStorage: ref.watch(secureStorageProvider),
    onUnauthorized: () => ref.read(sessionExpirationBusProvider).expire(),
  );
});

Dio createDioClient({
  required String baseUrl,
  required SecureStorageService secureStorage,
  required Future<void> Function() onUnauthorized,
}) {
  final uri = Uri.tryParse(baseUrl);
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    throw ArgumentError.value(baseUrl, 'baseUrl', 'Must be an HTTP(S) URL.');
  }

  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ),
  );
  dio.interceptors.add(
    AuthSessionInterceptor(
      secureStorage: secureStorage,
      onUnauthorized: onUnauthorized,
    ),
  );
  return dio;
}

class AuthSessionInterceptor extends Interceptor {
  AuthSessionInterceptor({
    required this.secureStorage,
    required this.onUnauthorized,
  });

  final SecureStorageService secureStorage;
  final Future<void> Function() onUnauthorized;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!options.uri.path.startsWith('/auth/')) {
      final token = await secureStorage.getToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401 &&
        err.requestOptions.headers.containsKey('Authorization')) {
      try {
        await onUnauthorized();
      } finally {
        handler.next(err);
      }
      return;
    }
    handler.next(err);
  }
}
