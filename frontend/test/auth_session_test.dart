import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:persinteg/core/network/dio_client.dart';
import 'package:persinteg/core/router/app_router.dart';
import 'package:persinteg/core/session_expiration.dart';
import 'package:persinteg/core/storage/secure_storage_service.dart';
import 'package:persinteg/features/auth/data/auth_repository.dart';
import 'package:persinteg/features/auth/presentation/session_controller.dart';

void main() {
  group('AuthSessionInterceptor', () {
    test('attaches the stored bearer token to protected requests', () async {
      final storage = _MemorySecureStorage()..token = 'test-token';
      final adapter = _FakeHttpClientAdapter(statusCode: 200);
      final dio = createDioClient(
        baseUrl: 'https://api.example.test',
        secureStorage: storage,
        onUnauthorized: () async {},
      )..httpClientAdapter = adapter;
      addTearDown(dio.close);

      await dio.get<void>('/users/me');

      expect(
        adapter.lastRequest?.headers['Authorization'],
        'Bearer test-token',
      );
    });

    test(
      'expires the session after an authorized request returns 401',
      () async {
        final storage = _MemorySecureStorage()..token = 'expired-token';
        final adapter = _FakeHttpClientAdapter(statusCode: 401);
        var sessionExpired = false;
        final dio = createDioClient(
          baseUrl: 'https://api.example.test',
          secureStorage: storage,
          onUnauthorized: () async {
            sessionExpired = true;
            await storage.deleteToken();
          },
        )..httpClientAdapter = adapter;
        addTearDown(dio.close);

        await expectLater(
          dio.get<void>('/users/me'),
          throwsA(isA<DioException>()),
        );

        expect(sessionExpired, isTrue);
        expect(storage.token, isNull);
      },
    );
  });

  test('redirects protected locations to login without a session', () {
    expect(
      sessionRedirect(location: '/notas/editor', isAuthenticated: false),
      '/login',
    );
    expect(sessionRedirect(location: '/login', isAuthenticated: false), isNull);
  });

  test(
    'rehydrates an unexpired token and validates its user with the API',
    () async {
      const userId = 'c5276c2d-3e22-4cf5-95ad-88790e8f9647';
      final storage = _MemorySecureStorage()
        ..token = _tokenFor(
          userId,
          DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
              1000,
        );
      final repository = _MemoryAuthRepository(userId);
      final controller = SessionController(
        authRepository: repository,
        secureStorage: storage,
        expirationBus: SessionExpirationBus(),
        closeDatabase: (_) async {},
        deleteDatabase: (_) async {},
      );
      addTearDown(controller.dispose);

      await controller.restore();

      expect(controller.isInitialized, isTrue);
      expect(controller.isAuthenticated, isTrue);
      expect(controller.userId, userId);
      expect(repository.validationCalls, 1);
      expect(storage.token, isNotNull);
    },
  );
}

String _tokenFor(String userId, int expirationSeconds) {
  final payload = base64Url.encode(
    utf8.encode(jsonEncode({'sub': userId, 'exp': expirationSeconds})),
  );
  return 'header.$payload.signature';
}

class _MemorySecureStorage implements SecureStorageService {
  String? token;

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> saveToken(String token) async {
    this.token = token;
  }

  @override
  Future<void> deleteToken() async {
    token = null;
  }
}

class _MemoryAuthRepository implements AuthRepository {
  _MemoryAuthRepository(this.userId);

  final String userId;
  int validationCalls = 0;

  @override
  Future<AuthUser> getCurrentUser() async {
    validationCalls++;
    return AuthUser(id: userId);
  }

  @override
  Future<AuthSession> login(String email, String password) {
    throw UnimplementedError();
  }

  @override
  Future<AuthSession> register(String email, String password, String name) {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteAccount() {
    throw UnimplementedError();
  }
}

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter({required this.statusCode});

  final int statusCode;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromString(
      '{}',
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
