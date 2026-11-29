import 'package:flutter/material.dart';

/// Paleta de la guía de marca («Guía de marca Herramientas Capilla.png»).
/// La guía manda sobre la paleta propuesta en el SPEC §4.
abstract final class AppColors {
  /// Azul principal — confianza, orden.
  static const brand = Color(0xFF0D3B66);

  /// Azul oscuro para fondos en modo oscuro y splash.
  static const brandDark = Color(0xFF0A2A4A);

  /// Dorado — servicio, luz.
  static const gold = Color(0xFFC89B3C);

  /// Crema — cercanía, calidez (fondo claro).
  static const cream = Color(0xFFF8F4E6);

  /// Azul claro — apoyo, claridad.
  static const lightBlue = Color(0xFFE6EEF7);

  static const success = Color(0xFF2E7D32);
  static const warning = Color(0xFFB26A00);
  static const error = Color(0xFFC62828);
}
