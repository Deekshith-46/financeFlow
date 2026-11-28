import 'package:flutter/material.dart';

import 'dark_theme.dart';
import 'light_theme.dart';

abstract final class AppTheme {
  static ThemeData get light => buildLightTheme();
  static ThemeData get dark  => buildDarkTheme();

  // ── Radius ────────────────────────────────────────────────────────────
  static const double radiusCard    = 20.0;
  static const double radiusControl = 14.0;
  static const double radiusChip    = 50.0;
  static const double radiusNav     = 24.0;

  // ── Elevation (solid shadow only, no blur needed) ─────────────────────
  static const double elevationCard   = 2.0;
  static const double elevationNavBar = 8.0;

  // ── Animation ─────────────────────────────────────────────────────────
  static const Duration micro  = Duration(milliseconds: 120);
  static const Duration short  = Duration(milliseconds: 220);
  static const Duration medium = Duration(milliseconds: 350);
  static const Duration long   = Duration(milliseconds: 500);

  static const Curve entryCurve  = Curves.easeOutCubic;
  static const Curve exitCurve   = Curves.easeInCubic;
  static const Curve bounceCurve = Curves.easeOutBack;

  static const Duration staggerStep = Duration(milliseconds: 50);

  // Keep old aliases used in home screen
  static const shortDuration  = short;
  static const mediumDuration = medium;
  static const cardRadius     = radiusCard;
  static const navBlurSigma   = 0.0; // no blur anymore
}
