import 'package:flutter/material.dart';

/// Unified 4px-based spacing, radius, and elevation tokens for SALEEM 2.0.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double base = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
}

abstract final class AppRadius {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double sheet = 24;
  static const double pill = 999;
}

abstract final class AppElevation {
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x101E5FA8),
      blurRadius: 12,
      offset: Offset(0, 3),
    ),
  ];

  static const List<BoxShadow> floating = [
    BoxShadow(
      color: Color(0x181E5FA8),
      blurRadius: 20,
      offset: Offset(0, 6),
    ),
  ];
}
