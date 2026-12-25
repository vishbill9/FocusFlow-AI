import 'package:flutter/material.dart';

/// FocusFlow AI design tokens matching PRD Section 7.
class AppColors {
  AppColors._();

  static const Color backgroundPrimary = Color(0xFF0B1020);
  static const Color backgroundSecondary = Color(0xFF141B2D);
  static const Color surfaceElevated = Color(0xFF1B243B);
  static const Color borderSubtle = Color(0xFF25304A);

  static const Color accentPrimary = Color(0xFF7C5CFC);
  static const Color accentSecondary = Color(0xFF22C7B8);

  static const Color success = Color(0xFF2ECC71);
  static const Color warning = Color(0xFFF5B942);
  static const Color danger = Color(0xFFE5646B);

  static const Color textPrimary = Color(0xFFF5F7FF);
  static const Color textSecondary = Color(0xFF9AA4B8);
  static const Color textMuted = Color(0xFF6B768E);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7C5CFC), Color(0xFF5A8BFA)],
  );

  static const LinearGradient tealGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF22C7B8), Color(0xFF1898A8)],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF172036), Color(0xFF111829)],
  );
}
