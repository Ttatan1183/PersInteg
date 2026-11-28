//Para hablar con tu servidor local, configuraremos Dio.
//Como se esta usando el emulador de Android, no podemos usar localhost
// (porque el emulador creería que es su propio localhost interno),
//debemos usar la IP especial de Android para alcanzar tu PC: 10.0.2.2.

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Proveedor global de Dio.
/// Al usar Riverpod, nos aseguramos de tener una sola instancia en toda la app.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      // 10.0.2.2 apunta al localhost de tu computadora desde el emulador Android
      baseUrl: 'http://192.168.40.124:3000',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  // Interceptor para logs en consola (súper útil para debuggear)
  dio.interceptors.add(LogInterceptor(requestBody: true, responseBody: true));

  return dio;
});
