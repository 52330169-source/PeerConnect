import 'package:flutter/material.dart';

/// The PeerConnect palette: navy, teal and white.
abstract final class AppColors {
  static const navy = Color(0xFF14284B);
  static const navyDeep = Color(0xFF0C1B36);
  static const teal = Color(0xFF0F766E);
  static const tealBright = Color(0xFF2DD4BF);
  static const tealSoft = Color(0xFFE3F4F2);
  static const white = Color(0xFFFFFFFF);
  static const background = Color(0xFFF5F7FA);
  static const border = Color(0xFFD7DEE8);
  static const textMuted = Color(0xFF55627A);
  static const danger = Color(0xFFB42318);
}

/// Shared spacing and corner sizes, so screens stay consistent.
abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;

  static const radius = 14.0;
  static const cardRadius = 20.0;

  /// Keeps forms readable on wide screens and in landscape.
  static const maxContentWidth = 480.0;
}
