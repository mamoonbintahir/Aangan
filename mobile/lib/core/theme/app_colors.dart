import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const forest = Color(0xFF245C48);
  static const forestDark = Color(0xFF1A4536);
  static const sage = Color(0xFFDDE9D8);
  static const cream = Color(0xFFF5F0E6);
  static const mutedBlue = Color(0xFFD9E7E8);
  static const charcoal = Color(0xFF333C39);
  static const textMuted = Color(0xFF5F6865);
  static const border = Color(0xFFE4DED2);
  static const white = Color(0xFFFFFFFF);
  static const error = Color(0xFFB3261E);
  static const errorBg = Color(0xFFFBE4E2);
  static const warning = Color(0xFF9A6200);
  static const warningBg = Color(0xFFFFF1D6);
  static const success = Color(0xFF2E7D4F);

  /// Soft tints used behind emoji placeholders, picked by id hash.
  static const tints = [sage, mutedBlue, Color(0xFFF1E4D3), Color(0xFFE8E1F0)];

  static Color tintFor(String seed) =>
      tints[seed.codeUnits.fold<int>(0, (a, b) => a + b) % tints.length];
}

class AppSpace {
  AppSpace._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

class AppRadius {
  AppRadius._();
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 22.0;
}
