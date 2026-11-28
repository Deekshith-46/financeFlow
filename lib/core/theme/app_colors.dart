import 'package:flutter/material.dart';

/// Finora colour system — no transparency, no blur.
/// Light: Pastel Aurora (clean white surfaces with coloured card tints).
/// Dark : AMOLED Black (#000000 background, #111 / #1A1A1A surfaces).
abstract final class AppColors {
  // ── Primitives ────────────────────────────────────────────────────────
  static const white       = Color(0xFFFFFFFF);
  static const black       = Color(0xFF000000);
  static const transparent = Color(0x00000000);

  // ── Brand ─────────────────────────────────────────────────────────────
  static const primaryCoral  = Color(0xFFFF6B6B);   // primary CTA
  static const primaryPeach  = Color(0xFFFFB347);   // secondary warm
  static const accentViolet  = Color(0xFF7C5CBF);   // savings / analytics

  // ── Light — backgrounds ───────────────────────────────────────────────
  static const lightBg           = Color(0xFFF5F6FA);  // scaffold
  static const lightBgSecondary  = Color(0xFFEFF1F8);  // subtle sections
  static const lightSurface      = Color(0xFFFFFFFF);  // card surface
  static const lightSurface2     = Color(0xFFF0F2FA);  // secondary card

  // ── Light — pastel card tints (fully opaque) ─────────────────────────
  static const tintBlue     = Color(0xFFE8F4FD);
  static const tintPink     = Color(0xFFFDE8F0);
  static const tintLavender = Color(0xFFEDE8FD);
  static const tintMint     = Color(0xFFE8FDF4);
  static const tintPeach    = Color(0xFFFDF3E8);
  static const tintYellow   = Color(0xFFFDF9E8);

  // ── Light — text ─────────────────────────────────────────────────────
  static const lightTextPrimary   = Color(0xFF1A1D2E);
  static const lightTextSecondary = Color(0xFF6B7080);
  static const lightTextMuted     = Color(0xFFA0A4B8);

  // ── Light — dividers / borders ───────────────────────────────────────
  static const lightBorder  = Color(0xFFE4E6F0);
  static const lightDivider = Color(0xFFEEF0F8);

  // ── Dark — backgrounds ───────────────────────────────────────────────
  static const darkBg          = Color(0xFF000000);  // pure AMOLED
  static const darkBgSecondary = Color(0xFF0A0A0F);
  static const darkSurface     = Color(0xFF111118);  // main card surface
  static const darkSurface2    = Color(0xFF1A1A25);  // elevated card

  // ── Dark — card tints (deep, low-saturation) ─────────────────────────
  static const darkTintBlue     = Color(0xFF0D1A2E);
  static const darkTintPink     = Color(0xFF2E0D1A);
  static const darkTintLavender = Color(0xFF1A0D2E);
  static const darkTintMint     = Color(0xFF0D2E1A);
  static const darkTintPeach    = Color(0xFF2E1A0D);

  // ── Dark — text ──────────────────────────────────────────────────────
  static const darkTextPrimary   = Color(0xFFF0EFF8);
  static const darkTextSecondary = Color(0xFFB0AFBF);
  static const darkTextMuted     = Color(0xFF707080);

  // ── Dark — dividers / borders ─────────────────────────────────────────
  static const darkBorder  = Color(0xFF252535);
  static const darkDivider = Color(0xFF1E1E2A);

  // ── Dark — vivid accents for icons / labels ───────────────────────────
  static const darkIceBlue  = Color(0xFF7EC8F5);
  static const darkRosePink = Color(0xFFF57EB5);
  static const darkViolet   = Color(0xFFB09AF5);
  static const darkMint     = Color(0xFF7EF5B8);
  static const darkPeach    = Color(0xFFF5A87E);

  // ── Financial semantic ────────────────────────────────────────────────
  static const income    = Color(0xFF27AE7A);
  static const expense   = Color(0xFFE8445A);
  static const balance   = Color(0xFF3B8FD4);
  static const savings   = Color(0xFF7C5CBF);
  static const success   = Color(0xFF27AE7A);
  static const error     = Color(0xFFE8445A);
  static const warning   = Color(0xFFE8963B);
  static const info      = Color(0xFF3B8FD4);

  // Financial tint backgrounds — light
  static const incomeTint   = tintMint;
  static const expenseTint  = tintPink;
  static const balanceTint  = tintBlue;
  static const savingsTint  = tintLavender;

  // Financial tint backgrounds — dark
  static const darkIncomeTint   = darkTintMint;
  static const darkExpenseTint  = darkTintPink;
  static const darkBalanceTint  = darkTintBlue;
  static const darkSavingsTint  = darkTintLavender;

  // ── Chart ─────────────────────────────────────────────────────────────
  static const chartIncome      = Color(0xFF5BC8A0);
  static const chartExpense     = Color(0xFFF5879A);
  static const chartSavings     = Color(0xFFA58BE8);
  static const chartBalance     = Color(0xFF7EC0EE);
  static const chartAdditional  = Color(0xFFF5B87E);

  // ── Category palette ─────────────────────────────────────────────────
  static const catSalary      = Color(0xFFFFB347);
  static const catFreelance   = Color(0xFF7EC8F5);
  static const catBusiness    = Color(0xFFB09AF5);
  static const catInvestment  = Color(0xFF7EF5B8);
  static const catSponsorship = Color(0xFFF57EB5);
  static const catRental      = Color(0xFFF5D87E);
  static const catOther       = Color(0xFF7EF5F5);

  static const categoryPalette = <Color>[
    catSalary, catFreelance, catBusiness, catInvestment,
    catSponsorship, catRental, catOther, chartBalance,
  ];

  // ── Legacy compatibility aliases ─────────────────────────────────────
  static const glassWhite70         = Color(0xB3FFFFFF);
  static const softPink             = tintPink;
  static const softRose             = tintPink;       // used by expense repo
  static const lavender             = tintLavender;
  static const skyBlue              = tintBlue;
  static const lightBlue            = tintBlue;       // used by expense repo
  static const mintGreen            = tintMint;
  static const softGreen            = tintMint;       // used by expense repo
  static const butterYellow         = tintYellow;
  static const lightPeach           = tintPeach;
  static const incomeBackground     = incomeTint;
  static const expenseBackground    = expenseTint;
  static const balanceBackground    = balanceTint;
  static const savingsBackground    = savingsTint;
  static const darkIncomeBackground = darkIncomeTint;
  static const darkExpenseBackground= darkExpenseTint;
  static const darkBalanceBackground= darkBalanceTint;
  static const darkSavingsBackground= darkSavingsTint;
  static const darkCard             = darkSurface;
  static const darkCardSecondary    = darkSurface2;
  static const primary              = primaryCoral;
  static const lightTextMutedAlias  = lightTextMuted;
  static const background           = lightBg;
  static const darkText             = lightTextPrimary;
  static const secondaryText        = lightTextSecondary;
  static const peach                = primaryPeach;
  static const lightPink            = tintPink;
  static const mint                 = tintMint;

  // Income repository category aliases
  static const salaryCategory      = catSalary;
  static const freelanceCategory   = catFreelance;
  static const businessCategory    = catBusiness;
  static const investmentCategory  = catInvestment;
  static const sponsorshipCategory = catSponsorship;
  static const rentalCategory      = catRental;
  static const otherIncomeCategory = catOther;

  // Legacy default colour map — used only during one-time Hive migration.
  static const legacyDefaultCategoryColors = <String, Color>{
    'salary'       : Color(0xFFFFBFA9),
    'freelance'    : Color(0xFFA8CCFF),
    'business'     : Color(0xFFC9B5FF),
    'investments'  : Color(0xFF9AD9B1),
    'sponsorship'  : Color(0xFFFFB5D0),
    'rental_income': Color(0xFFFFD27F),
    'other_income' : Color(0xFF9FD9DB),
  };

  /// Maps overly pale background tints (used by older default expense
  /// categories) to soft, saturated accents that stay legible in dark & light modes.
  static Color resolveCategoryAccent(int colorValue) {
    if (colorValue == tintLavender.toARGB32()) return catBusiness;
    if (colorValue == tintBlue.toARGB32())     return catFreelance;
    if (colorValue == tintPink.toARGB32())     return catSponsorship;
    if (colorValue == tintMint.toARGB32())     return catInvestment;
    if (colorValue == tintPeach.toARGB32())    return catSalary;
    if (colorValue == tintYellow.toARGB32())   return catRental;
    return Color(colorValue);
  }
}
