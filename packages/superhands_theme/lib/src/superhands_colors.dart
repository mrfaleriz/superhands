import 'package:flutter/painting.dart';

/// Shared OLED color tokens for SuperHands mobile and desktop apps.
///
/// Surfaces rely strictly on tonal separation rather than borders or strokes.
abstract final class SuperHandsColors {
  /// Pure black OLED canvas.
  static const Color background = Color(0xFF000000);

  /// Primary card container surface.
  static const Color card = Color(0xFF121212);

  /// Subtle nested surface for pills, inputs, and secondary buttons.
  static const Color surfaceElevated = Color(0xFF1E1E1E);

  /// Pressed/hover tonal shift on elevated surfaces.
  static const Color surfacePressed = Color(0xFF282828);

  /// Single brand accent color (electric cyan).
  static const Color accent = Color(0xFF22D3EE);

  /// High-contrast foreground rendered on top of [accent].
  static const Color onAccent = Color(0xFF000000);

  /// Primary text color.
  static const Color textPrimary = Color(0xFFFFFFFF);

  /// Secondary body/subtitle text color.
  static const Color textSecondary = Color(0xFFB3B3B3);

  /// Muted label/hint text color (readable on pure black).
  static const Color textMuted = Color(0xFF7A7A7A);

  /// Error and destructive status color.
  static const Color error = Color(0xFFF87171);

  /// Soft error tint for borderless status panels.
  static const Color errorSurface = Color(0xFF261212);

  /// Warning status color (low light, firewall, admin/UAC notices).
  static const Color warning = Color(0xFFFBBF24);

  /// Soft warning tint for borderless status panels.
  static const Color warningSurface = Color(0xFF241D0E);

  /// Soft accent tint for active badges and success panels.
  static const Color accentSurface = Color(0xFF0C262B);
}
