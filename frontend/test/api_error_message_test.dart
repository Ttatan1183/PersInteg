import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:persinteg/core/network/api_error_message.dart';
import 'package:persinteg/core/session_expiration.dart';
import 'package:persinteg/core/storage/secure_storage_service.dart';
import 'package:persinteg/features/auth/data/auth_repository.dart';
import 'package:persinteg/features/auth/presentation/auth_controller.dart';
import 'package:persinteg/features/auth/presentation/session_controller.dart';
import 'package:persinteg/main.dart' as app;

void main() {
  group('apiErrorMessage', () {
    test('maps expected HTTP statuses without exposing server messages', () {
      final cases = <(int, bool, String)>[
        (400, false, 'Revisa los datos ingresados e inténtalo de nuevo.'),
        (401, true, 'Correo o contraseña incorrectos.'),
        (401, false, 'Ocurrió un error inesperado.'),
        (409, false, 'Ese correo ya está registrado.'),
        (
          429,
          false,
          'Demasiados intentos. Espera un minuto e inténtalo de nuevo.',
        ),
        (
          500,
          false,
          'Algo salió mal en nuestro servidor. Inténtalo más tarde.',
        ),
        (
          599,
          false,
          'Algo salió mal en nuestro servidor. Inténtalo más tarde.',
        ),
        (403, false, 'Ocurrió un error inesperado.'),
      ];

      for (final (statusCode, isLogin, expected) in cases) {
        expect(
          apiErrorMessage(
            _dioError(
              statusCode,
              data: {'message': 'DioException uri=http://internal.test'},
            ),
            isLogin: isLogin,
          ),
          expected,
          reason: 'HTTP $statusCode, isLogin=$isLogin',
        );
      }
    });

    test('maps connection failures without a response', () {
      for (final type in [
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.transformTimeout,
        DioExceptionType.unknown,
      ]) {
        expect(
          apiErrorMessage(
            DioException(
              requestOptions: RequestOptions(path: '/auth/login'),
              type: type,
            ),
          ),
          'No hay conexión con el servidor. Revisa tu internet e inténtalo de nuevo.',
          reason: '$type without a response',
        );
      }
    });

    test('uses the generic Spanish message for non-Dio errors', () {
      expect(
        apiErrorMessage(Exception('technical details')),
        'Ocurrió un error inesperado.',
      );
    });
  });

  testWidgets('shows a friendly message for a 429 login response', (
    tester,
  ) async {
    final repository = _FakeAuthRepository(loginError: _dioError(429));
    await _pumpApp(tester, repository);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'person@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Password123');
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text('Demasiados intentos. Espera un minuto e inténtalo de nuevo.'),
      findsOneWidget,
    );
    expect(find.textContaining('DioException'), findsNothing);
    expect(find.textContaining('http://'), findsNothing);
  });

  testWidgets('validates email, password and required name in Spanish', (
    tester,
  ) async {
    final repository = _FakeAuthRepository();
    await _pumpApp(tester, repository);

    final modeToggle = find.byType(GestureDetector).last;
    await tester.ensureVisible(modeToggle);
    await tester.tap(modeToggle);
    await tester.pumpAndSettle();
    final registerButton = find.text('Crear cuenta');
    await tester.ensureVisible(registerButton);
    await tester.tap(registerButton);
    await tester.pumpAndSettle();

    expect(find.text('El nombre es obligatorio.'), findsOneWidget);
    expect(find.text('Correo electrónico inválido.'), findsOneWidget);
    final passwordError = find.text('Mínimo 8 caracteres');
    expect(passwordError, findsOneWidget);
    final emailField = tester.element(find.byType(TextFormField).first);
    expect(Theme.of(emailField).inputDecorationTheme.errorMaxLines, 3);
    expect(
      tester.getRect(passwordError).bottom,
      lessThan(tester.getRect(registerButton).top),
    );
    expect(tester.takeException(), isNull);
    expect(repository.registerCalls, 0);
  });

  test(
    'preserves session and local data when account deletion fails',
    () async {
      final repository = _FakeAuthRepository(deleteError: _dioError(503));
      final storage = _MemorySecureStorage();
      var closeCalls = 0;
      var deleteCalls = 0;
      final session = SessionController(
        authRepository: repository,
        secureStorage: storage,
        expirationBus: SessionExpirationBus(),
        closeDatabase: (_) async {
          closeCalls++;
        },
        deleteDatabase: (_) async {
          deleteCalls++;
        },
      );
      final controller = AuthController(repository, session);
      addTearDown(controller.dispose);
      addTearDown(session.dispose);

      final userId = 'test-user';
      await session.startSession(
        AuthSession(
          accessToken: _tokenFor(
            userId,
            DateTime.now()
                    .add(const Duration(hours: 1))
                    .millisecondsSinceEpoch ~/
                1000,
          ),
          userId: userId,
        ),
      );

      await expectLater(
        controller.deleteAccount(),
        throwsA(isA<DioException>()),
      );

      expect(session.isAuthenticated, isTrue);
      expect(storage.token, isNotNull);
      expect(closeCalls, 0);
      expect(deleteCalls, 0);
    },
  );
}

Future<void> _pumpApp(
  WidgetTester tester,
  _FakeAuthRepository repository,
) async {
  final session = _createSessionController(repository);
  await session.restore();
  final controller = AuthController(repository, session);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith((ref) => session),
        authControllerProvider.overrideWith((ref) => controller),
      ],
      child: const app.PersIntegApp(),
    ),
  );
  await tester.pumpAndSettle();
}

DioException _dioError(int statusCode, {Object? data}) {
  final requestOptions = RequestOptions(path: '/auth/login');
  return DioException(
    requestOptions: requestOptions,
    response: Response(
      requestOptions: requestOptions,
      statusCode: statusCode,
      data: data,
    ),
    type: DioExceptionType.badResponse,
  );
}

String _tokenFor(String userId, int expirationSeconds) {
  final payload = base64Url.encode(
    utf8.encode(jsonEncode({'sub': userId, 'exp': expirationSeconds})),
  );
  return 'header.$payload.signature';
}

SessionController _createSessionController(AuthRepository repository) {
  return SessionController(
    authRepository: repository,
    secureStorage: _MemorySecureStorage(),
    expirationBus: SessionExpirationBus(),
    closeDatabase: (_) async {},
    deleteDatabase: (_) async {},
  );
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.loginError, this.deleteError});

  final DioException? loginError;
  final DioException? deleteError;
  int registerCalls = 0;

  @override
  Future<AuthSession> login(String email, String password) async {
    throw loginError ?? UnimplementedError();
  }

  @override
  Future<AuthSession> register(
    String email,
    String password,
    String name,
  ) async {
    registerCalls++;
    throw UnimplementedError();
  }

  @override
  Future<AuthUser> getCurrentUser() async => const AuthUser(id: 'test-user');

  @override
  Future<void> deleteAccount() async {
    final error = deleteError;
    if (error != null) {
      throw error;
    }
  }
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
