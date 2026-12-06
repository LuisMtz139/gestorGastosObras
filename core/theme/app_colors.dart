import 'package:flutter/material.dart';

/// Paleta de colores principal (modo claro estilo iOS minimalista).
abstract final class AppColors {
  static const Color primary = Color(0xFF000000);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF5F5F7);

  /// Fondo gris superior del login (efecto backdrop iOS).
  static const Color loginBackdrop = Color(0xFF8E8E93);
  static const Color doodleStroke = Color(0xFF424246);
  static const Color logoFill = Color(0xFF3A3A3E);

  /// Tipografía.
  static const Color textPrimary = Color(0xFF111111);
  static const Color textSecondary = Color(0xFF8E8E93);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  /// Bordes y controles.
  static const Color inputBorder = Color(0xFFDADADE);
  static const Color inputBorderFocused = Color(0xFF111111);
  static const Color iconMuted = Color(0xFF4A4A4F);
  static const Color iconSubtle = Color(0xFF76767C);
  static const Color closeButtonBg = Color(0xFFF2F2F7);

  /// Estados.
  static const Color error = Color(0xFFD92D20);
  static const Color success = Color(0xFF12B76A);
}
