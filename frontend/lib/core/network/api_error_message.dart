import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

String apiErrorMessage(Object error, {bool isLogin = false}) {
  _debugPrintError(error);

  if (error is DioException) {
    final statusCode = error.response?.statusCode;
    if (statusCode != null) {
      if (statusCode >= 500 && statusCode <= 599) {
        return 'Algo salió mal en nuestro servidor. Inténtalo más tarde.';
      }

      switch (statusCode) {
        case 400:
          return 'Revisa los datos ingresados e inténtalo de nuevo.';
        case 401:
          return isLogin
              ? 'Correo o contraseña incorrectos.'
              : 'Ocurrió un error inesperado.';
        case 409:
          return 'Ese correo ya está registrado.';
        case 429:
          return 'Demasiados intentos. Espera un minuto e inténtalo de nuevo.';
      }
    } else {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.transformTimeout:
        case DioExceptionType.connectionError:
        case DioExceptionType.unknown:
          return 'No hay conexión con el servidor. Revisa tu internet e inténtalo de nuevo.';
        case DioExceptionType.badCertificate:
        case DioExceptionType.badResponse:
        case DioExceptionType.cancel:
          break;
      }
    }
  }

  return 'Ocurrió un error inesperado.';
}

void _debugPrintError(Object error) {
  if (!kDebugMode) {
    return;
  }

  final details = error is DioException
      ? 'Dio ${error.type}, HTTP ${error.response?.statusCode ?? 'sin respuesta'}'
      : error.runtimeType.toString();
  debugPrint('Error de API: $details');
}
