import 'package:flutter/material.dart';

/// Central color palette — Clinigoo Pro design tokens.
abstract final class AppColors {
  // ── Primary (Logo Turquoise & Dark Turquoise) ──
  static const Color primary = Color(0xFF00B4D8); // Turquoise du logo
  static const Color primaryDark = Color(0xFF0A7D99); // Turquoise foncé (boutons)
  static const Color primaryMid = Color(0xFF0096B8);
  static const Color primaryLight = Color(0xFFE3F7FA); // Aqua
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFFE3F7FA); // Aqua
  static const Color onPrimaryContainer = Color(0xFF0A7D99);

  static const Color secondary = Color(0xFF0A7D99);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFD3EEF4);
  static const Color onSecondaryContainer = Color(0xFF0E2F3D);

  // ── Surfaces ──
  static const Color background = Color(0xFFF3FBFD); // Soft aqua fallback
  static const Color surface = Color(0xFFFFFFFF); // White cards
  static const Color surfaceVariant = Color(0xFFEAF5F8);
  static const Color onSurface = Color(0xFF0E2F3D);
  static const Color border = Color(0xFFDCECF0);
  static const Color borderStrong = Color(0xFFBDDCE4);
  static const Color borderSage = Color(0xFFCEE4EA);

  // ── Text ──
  static const Color textPrimary = Color(0xFF0E2F3D); // Texte principal du logo
  static const Color textSecondary = Color(0xFF456370);
  static const Color textMuted = Color(0xFF6C8793);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  // ── Semantic ──
  static const Color success = Color(0xFF10B981);
  static const Color successContainer = Color(0xFFD1FAE5);
  static const Color onSuccessContainer = Color(0xFF065F46);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color onWarningContainer = Color(0xFF92400E);

  static const Color error = Color(0xFFFF6B6B); // Corail
  static const Color errorDark = Color(0xFFD63F45); // Corail foncé
  static const Color errorLight = Color(0xFFFFF0F0);
  static const Color errorContainer = Color(0xFFFFF0F0);
  static const Color onErrorContainer = Color(0xFFD63F45);

  static const Color info = Color(0xFF00B4D8);
  static const Color infoContainer = Color(0xFFE3F7FA);
  static const Color onInfoContainer = Color(0xFF0A7D99);

  static const Color coral = Color(0xFFFF6B6B);
  static const Color coralDark = Color(0xFFD63F45);
  static const Color onCoral = Color(0xFFFFFFFF);
  static const Color divider = Color(0xFFDCECF0);
}
