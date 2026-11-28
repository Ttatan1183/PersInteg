import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Proveedor global para inyectar el servicio de almacenamiento
final secureStorageProvider = Provider<SecureStorageService>((ref) {
  // Instanciamos la bóveda nativa
  const storage = FlutterSecureStorage(
    // Configuraciones recomendadas para máxima seguridad en Android
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  return SecureStorageService(storage);
});

class SecureStorageService {
  final FlutterSecureStorage _storage;

  // Definimos la llave con la que guardaremos el token
  static const String _tokenKey = 'jwt_access_token';

  SecureStorageService(this._storage);

  /// Guarda el JWT de forma encriptada
  Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  /// Recupera el JWT (retorna null si no existe o la sesión expiró)
  Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  /// Elimina el JWT (Ideal para la función de "Cerrar Sesión")
  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }
}
