import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/session_expiration.dart';
import '../../../../core/storage/app_database.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../data/auth_repository.dart';

final sessionControllerProvider = ChangeNotifierProvider<SessionController>((
  ref,
) {
  final controller = SessionController(
    authRepository: ref.watch(authRepositoryProvider),
    secureStorage: ref.watch(secureStorageProvider),
    expirationBus: ref.watch(sessionExpirationBusProvider),
    closeDatabase: AppDatabase.closeForUser,
    deleteDatabase: AppDatabase.deleteForUser,
  );
  unawaited(controller.restore());
  return controller;
});

class SessionController extends ChangeNotifier {
  SessionController({
    required this.authRepository,
    required this.secureStorage,
    required this.expirationBus,
    required this.closeDatabase,
    required this.deleteDatabase,
  }) {
    expirationBus.register(handleUnauthorized);
  }

  final AuthRepository authRepository;
  final SecureStorageService secureStorage;
  final SessionExpirationBus expirationBus;
  final Future<void> Function(String userId) closeDatabase;
  final Future<void> Function(String userId) deleteDatabase;

  String? _userId;
  bool _isInitialized = false;
  Object? _initializationError;

  String? get userId => _userId;
  bool get isAuthenticated => _userId != null;
  bool get isInitialized => _isInitialized;
  Object? get initializationError => _initializationError;

  String get requireUserId {
    final id = _userId;
    if (id == null) {
      throw StateError('A signed-in user is required for local data access.');
    }
    return id;
  }

  Future<void> restore() async {
    try {
      final token = await secureStorage.getToken();
      if (token != null) {
        final claims = _readValidClaims(token);
        if (claims == null) {
          await secureStorage.deleteToken();
        } else {
          _userId = claims.userId;
          notifyListeners();
          try {
            final currentUser = await authRepository.getCurrentUser();
            if (currentUser.id != claims.userId) {
              await logout();
            }
          } on DioException catch (error) {
            if (error.response?.statusCode == 404 && _userId != null) {
              await logout();
            }
          }
        }
      }
    } on Object catch (error) {
      _initializationError = error;
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> retryRestore() async {
    _isInitialized = false;
    _initializationError = null;
    notifyListeners();
    await restore();
  }

  Future<void> startSession(AuthSession session) async {
    final claims = _readValidClaims(session.accessToken);
    if (claims == null || claims.userId != session.userId) {
      throw const FormatException('The server returned an invalid session.');
    }
    await secureStorage.saveToken(session.accessToken);
    _userId = session.userId;
    _isInitialized = true;
    _initializationError = null;
    notifyListeners();
  }

  Future<void> logout() => _clearSession(deleteLocalData: false);

  Future<void> deleteAccountLocally() => _clearSession(deleteLocalData: true);

  Future<void> handleUnauthorized() => logout();

  Future<void> _clearSession({required bool deleteLocalData}) async {
    final userId = _userId;
    _userId = null;
    _isInitialized = true;
    _initializationError = null;
    notifyListeners();

    try {
      if (userId != null) {
        if (deleteLocalData) {
          await deleteDatabase(userId);
        } else {
          await closeDatabase(userId);
        }
      }
    } finally {
      await secureStorage.deleteToken();
    }
  }

  _SessionClaims? _readValidClaims(String token) {
    final parts = token.split('.');
    if (parts.length != 3) {
      return null;
    }

    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map<String, Object?>) {
        return null;
      }

      final userId = payload['sub'];
      final expiresAt = payload['exp'];
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (userId is! String ||
          userId.isEmpty ||
          expiresAt is! num ||
          expiresAt <= now) {
        return null;
      }
      return _SessionClaims(userId: userId);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  @override
  void dispose() {
    expirationBus.unregister();
    super.dispose();
  }
}

class _SessionClaims {
  const _SessionClaims({required this.userId});

  final String userId;
}
