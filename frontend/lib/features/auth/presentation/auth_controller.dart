import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/auth_repository.dart';
import '../../../../core/storage/secure_storage_service.dart';

/// Proveedor del controlador. Maneja un estado de tipo `AsyncValue<void>`
/// que representa si la petición está cargando, si falló o si tuvo éxito.
final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<void>>((ref) {
      return AuthController(
        ref.watch(authRepositoryProvider),
        ref.watch(secureStorageProvider),
      );
    });

class AuthController extends StateNotifier<AsyncValue<void>> {
  final AuthRepository _authRepository;
  final SecureStorageService _secureStorage;

  AuthController(this._authRepository, this._secureStorage)
    : super(const AsyncValue.data(null));

  /// Método unificado para autenticar (Login o Registro)
  Future<bool> authenticate({
    required String email,
    required String password,
    String? name,
    required bool isLogin,
  }) async {
    // 1. Notificamos a la UI que empezamos a cargar (mostrará spinner)
    state = const AsyncValue.loading();

    try {
      // 2. Ejecutamos la petición HTTP según el modo
      final token = isLogin
          ? await _authRepository.login(email, password)
          : await _authRepository.register(email, password, name!);

      // 3. Guardamos en la bóveda de alta seguridad
      await _secureStorage.saveToken(token);

      // 4. Éxito: devolvemos el estado a la normalidad
      state = const AsyncValue.data(null);
      return true;
    } catch (error, stackTrace) {
      // 5. Error: Guardamos el error en el estado para que la UI lo dibuje
      state = AsyncValue.error(error, stackTrace);
      return false;
    }
  }

  /// Elimina el token de la bóveda de seguridad
  Future<void> logout() async {
    await _secureStorage.deleteToken();
    // Reiniciamos el estado a data(null) por buena práctica
    state = const AsyncValue.data(null);
  }
}
