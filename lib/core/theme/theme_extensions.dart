import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Per-theme tokens that go beyond Material's ColorScheme.
/// Access via `context.finora`.
@immutable
class FinoraTheme extends ThemeExtension<FinoraTheme> {
  const FinoraTheme({
    required this.bgSecondary,
    required this.surface,
    required this.surface2,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.divider,
    required this.incomeTint,
    required this.expenseTint,
    required this.balanceTint,
    required this.savingsTint,
    required this.chartIncome,
    required this.chartExpense,
    required this.chartSavings,
    required this.chartBalance,
    required this.chartAdditional,
    required this.accentBlue,
    required this.accentPink,
    required this.accentViolet,
    required this.accentMint,
    required this.accentPeach,
    required this.cardShadowColor,
    required this.cardShadowOpacity,
  });

  final Color  bgSecondary;
  final Color  surface;
  final Color  surface2;
  final Color  textPrimary;
  final Color  textSecondary;
  final Color  textMuted;
  final Color  border;
  final Color  divider;
  final Color  incomeTint;
  final Color  expenseTint;
  final Color  balanceTint;
  final Color  savingsTint;
  final Color  chartIncome;
  final Color  chartExpense;
  final Color  chartSavings;
  final Color  chartBalance;
  final Color  chartAdditional;
  final Color  accentBlue;
  final Color  accentPink;
  final Color  accentViolet;
  final Color  accentMint;
  final Color  accentPeach;
  final Color  cardShadowColor;
  final double cardShadowOpacity;

  // ── Light ──────────────────────────────────────────────────────────────
  static const light = FinoraTheme(
    bgSecondary       : AppColors.lightBgSecondary,
    surface           : AppColors.lightSurface,
    surface2          : AppColors.lightSurface2,
    textPrimary       : AppColors.lightTextPrimary,
    textSecondary     : AppColors.lightTextSecondary,
    textMuted         : AppColors.lightTextMuted,
    border            : AppColors.lightBorder,
    divider           : AppColors.lightDivider,
    incomeTint        : AppColors.incomeTint,
    expenseTint       : AppColors.expenseTint,
    balanceTint       : AppColors.balanceTint,
    savingsTint       : AppColors.savingsTint,
    chartIncome       : AppColors.chartIncome,
    chartExpense      : AppColors.chartExpense,
    chartSavings      : AppColors.chartSavings,
    chartBalance      : AppColors.chartBalance,
    chartAdditional   : AppColors.chartAdditional,
    accentBlue        : Color(0xFF3B8FD4),
    accentPink        : Color(0xFFE8445A),
    accentViolet      : Color(0xFF7C5CBF),
    accentMint        : Color(0xFF27AE7A),
    accentPeach       : Color(0xFFFFB347),
    cardShadowColor   : Color(0xFF1A1D2E),
    cardShadowOpacity : 0.07,
  );

  // ── Dark ───────────────────────────────────────────────────────────────
  static const dark = FinoraTheme(
    bgSecondary       : AppColors.darkBgSecondary,
    surface           : AppColors.darkSurface,
    surface2          : AppColors.darkSurface2,
    textPrimary       : AppColors.darkTextPrimary,
    textSecondary     : AppColors.darkTextSecondary,
    textMuted         : AppColors.darkTextMuted,
    border            : AppColors.darkBorder,
    divider           : AppColors.darkDivider,
    incomeTint        : AppColors.darkIncomeTint,
    expenseTint       : AppColors.darkExpenseTint,
    balanceTint       : AppColors.darkBalanceTint,
    savingsTint       : AppColors.darkSavingsTint,
    chartIncome       : AppColors.chartIncome,
    chartExpense      : AppColors.chartExpense,
    chartSavings      : AppColors.chartSavings,
    chartBalance      : AppColors.chartBalance,
    chartAdditional   : AppColors.chartAdditional,
    accentBlue        : AppColors.darkIceBlue,
    accentPink        : AppColors.darkRosePink,
    accentViolet      : AppColors.darkViolet,
    accentMint        : AppColors.darkMint,
    accentPeach       : AppColors.darkPeach,
    cardShadowColor   : Colors.black,
    cardShadowOpacity : 0.40,
  );

  @override
  FinoraTheme copyWith({
    Color?  bgSecondary, Color?  surface, Color?  surface2,
    Color?  textPrimary, Color?  textSecondary, Color?  textMuted,
    Color?  border, Color?  divider,
    Color?  incomeTint, Color?  expenseTint, Color?  balanceTint, Color?  savingsTint,
    Color?  chartIncome, Color?  chartExpense, Color?  chartSavings,
    Color?  chartBalance, Color?  chartAdditional,
    Color?  accentBlue, Color?  accentPink, Color?  accentViolet,
    Color?  accentMint, Color?  accentPeach,
    Color?  cardShadowColor, double? cardShadowOpacity,
  }) => FinoraTheme(
    bgSecondary      : bgSecondary      ?? this.bgSecondary,
    surface          : surface          ?? this.surface,
    surface2         : surface2         ?? this.surface2,
    textPrimary      : textPrimary      ?? this.textPrimary,
    textSecondary    : textSecondary    ?? this.textSecondary,
    textMuted        : textMuted        ?? this.textMuted,
    border           : border           ?? this.border,
    divider          : divider          ?? this.divider,
    incomeTint       : incomeTint       ?? this.incomeTint,
    expenseTint      : expenseTint      ?? this.expenseTint,
    balanceTint      : balanceTint      ?? this.balanceTint,
    savingsTint      : savingsTint      ?? this.savingsTint,
    chartIncome      : chartIncome      ?? this.chartIncome,
    chartExpense     : chartExpense     ?? this.chartExpense,
    chartSavings     : chartSavings     ?? this.chartSavings,
    chartBalance     : chartBalance     ?? this.chartBalance,
    chartAdditional  : chartAdditional  ?? this.chartAdditional,
    accentBlue       : accentBlue       ?? this.accentBlue,
    accentPink       : accentPink       ?? this.accentPink,
    accentViolet     : accentViolet     ?? this.accentViolet,
    accentMint       : accentMint       ?? this.accentMint,
    accentPeach      : accentPeach      ?? this.accentPeach,
    cardShadowColor  : cardShadowColor  ?? this.cardShadowColor,
    cardShadowOpacity: cardShadowOpacity?? this.cardShadowOpacity,
  );

  @override
  FinoraTheme lerp(covariant FinoraTheme? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    double n(double a, double b) => a + (b - a) * t;
    return FinoraTheme(
      bgSecondary      : c(bgSecondary,      other.bgSecondary),
      surface          : c(surface,          other.surface),
      surface2         : c(surface2,         other.surface2),
      textPrimary      : c(textPrimary,       other.textPrimary),
      textSecondary    : c(textSecondary,     other.textSecondary),
      textMuted        : c(textMuted,         other.textMuted),
      border           : c(border,            other.border),
      divider          : c(divider,           other.divider),
      incomeTint       : c(incomeTint,        other.incomeTint),
      expenseTint      : c(expenseTint,       other.expenseTint),
      balanceTint      : c(balanceTint,       other.balanceTint),
      savingsTint      : c(savingsTint,       other.savingsTint),
      chartIncome      : c(chartIncome,       other.chartIncome),
      chartExpense     : c(chartExpense,      other.chartExpense),
      chartSavings     : c(chartSavings,      other.chartSavings),
      chartBalance     : c(chartBalance,      other.chartBalance),
      chartAdditional  : c(chartAdditional,   other.chartAdditional),
      accentBlue       : c(accentBlue,        other.accentBlue),
      accentPink       : c(accentPink,        other.accentPink),
      accentViolet     : c(accentViolet,      other.accentViolet),
      accentMint       : c(accentMint,        other.accentMint),
      accentPeach      : c(accentPeach,       other.accentPeach),
      cardShadowColor  : c(cardShadowColor,   other.cardShadowColor),
      cardShadowOpacity: n(cardShadowOpacity, other.cardShadowOpacity),
    );
  }
}

extension FinoraThemeContext on BuildContext {
  FinoraTheme get finora =>
      Theme.of(this).extension<FinoraTheme>() ?? FinoraTheme.light;
}
