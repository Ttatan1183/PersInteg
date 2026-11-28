import 'package:flutter/material.dart';

class AppColors {
  // Fondos y Superficies
  static const Color background = Color(
    0xFF0D0A14,
  ); // Oscuro más profundo, con tinte violeta
  static const Color card = Color(0xFF151221);
  static const Color inputFill = Color(0xFF1E1A2D);

  // Textos
  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xFFA09DB0);

  // Paleta de Módulos (V2)
  static const Color brand = Color(0xFFCC29FF); // Violet eléctrico
  static const Color notes = Color(0xFFFF5500); // Naranja de tráfico
  static const Color calendar = Color(0xFF00BFFF); // Cyan cielo
  static const Color projects = Color(0xFF00E676); // Verde neón
  static const Color error = Color(0xFFFF1744); // Rojo-rosa

  // Gradientes
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFCC29FF), Color(0xFFFF1744)], // Violet -> Rose
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}
