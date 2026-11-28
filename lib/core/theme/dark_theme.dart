import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_theme.dart';
import 'theme_extensions.dart';

ThemeData buildDarkTheme() {
  const cs = ColorScheme.dark(
    primary             : AppColors.darkPeach,
    onPrimary           : AppColors.darkBg,
    primaryContainer    : AppColors.darkSurface2,
    onPrimaryContainer  : AppColors.darkTextPrimary,
    secondary           : AppColors.darkViolet,
    onSecondary         : AppColors.darkBg,
    secondaryContainer  : AppColors.darkTintLavender,
    onSecondaryContainer: AppColors.darkTextPrimary,
    tertiary            : AppColors.darkIceBlue,
    onTertiary          : AppColors.darkBg,
    tertiaryContainer   : AppColors.darkTintBlue,
    onTertiaryContainer : AppColors.darkTextPrimary,
    error               : AppColors.error,
    onError             : AppColors.darkBg,
    surface             : AppColors.darkSurface,
    onSurface           : AppColors.darkTextPrimary,
    onSurfaceVariant    : AppColors.darkTextSecondary,
    outline             : AppColors.darkBorder,
    outlineVariant      : AppColors.darkDivider,
    surfaceContainerHighest: AppColors.darkSurface2,
    surfaceTint         : Colors.transparent,
    shadow              : Colors.black,
  );

  final base = GoogleFonts.manropeTextTheme(ThemeData.dark().textTheme);
  final text = base.copyWith(
    displayLarge : base.displayLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1.2),
    headlineLarge: base.headlineLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6),
    headlineMedium:base.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
    headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
    titleLarge   : base.titleLarge?.copyWith(fontWeight: FontWeight.w800),
    titleMedium  : base.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    titleSmall   : base.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    labelLarge   : base.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    labelMedium  : base.labelMedium?.copyWith(fontWeight: FontWeight.w600),
  ).apply(bodyColor: AppColors.darkTextPrimary, displayColor: AppColors.darkTextPrimary);

  return ThemeData(
    useMaterial3            : true,
    brightness              : Brightness.dark,
    colorScheme             : cs,
    extensions              : const <ThemeExtension<dynamic>>[FinoraTheme.dark],
    scaffoldBackgroundColor : AppColors.darkBg,       // pure #000000
    canvasColor             : AppColors.darkBg,
    dividerColor            : AppColors.darkDivider,
    textTheme               : text,

    iconTheme: const IconThemeData(color: AppColors.darkTextSecondary, size: 22),

    appBarTheme: AppBarTheme(
      backgroundColor  : AppColors.darkBg,
      foregroundColor  : AppColors.darkTextPrimary,
      elevation        : 0,
      scrolledUnderElevation: 0,
      centerTitle      : false,
      surfaceTintColor : Colors.transparent,
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor          : Colors.transparent,
        statusBarIconBrightness : Brightness.light,
      ),
      titleTextStyle: GoogleFonts.manrope(
        color: AppColors.darkTextPrimary,
        fontSize: 20, fontWeight: FontWeight.w800,
      ),
    ),

    cardTheme: CardThemeData(
      color           : AppColors.darkSurface,
      elevation       : 0,
      shape           : RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: const BorderSide(color: AppColors.darkBorder, width: 1),
      ),
      margin          : EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled          : true,
      fillColor       : AppColors.darkSurface,
      hintStyle       : const TextStyle(color: AppColors.darkTextMuted),
      labelStyle      : const TextStyle(color: AppColors.darkTextSecondary),
      prefixIconColor : AppColors.darkTextMuted,
      suffixIconColor : AppColors.darkTextSecondary,
      errorStyle      : const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide  : const BorderSide(color: AppColors.darkBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide  : const BorderSide(color: AppColors.darkBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide  : const BorderSide(color: AppColors.darkPeach, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide  : const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide  : const BorderSide(color: AppColors.error, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryCoral,
        foregroundColor: Colors.white,
        minimumSize    : const Size(48, 52),
        padding        : const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusControl)),
        textStyle      : const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        elevation      : 0,
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.darkTextPrimary,
        side           : const BorderSide(color: AppColors.darkBorder),
        minimumSize    : const Size(48, 50),
        shape          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusControl)),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.darkPeach,
        textStyle      : const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),

    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primaryCoral,
      foregroundColor: Colors.white,
      elevation      : 4,
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.darkSurface,
      indicatorColor : AppColors.darkSurface2,
      elevation      : 0,
      height         : 66,
      labelTextStyle : WidgetStateProperty.resolveWith((s) => TextStyle(
        color     : s.contains(WidgetState.selected) ? AppColors.darkPeach : AppColors.darkTextMuted,
        fontSize  : 11,
        fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
      )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
        color: s.contains(WidgetState.selected) ? AppColors.darkPeach : AppColors.darkTextMuted,
        size : 22,
      )),
    ),

    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor     : Colors.transparent,
      surfaceTintColor    : Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      showDragHandle      : false,
    ),

    dialogTheme: DialogThemeData(
      backgroundColor : AppColors.darkSurface,
      surfaceTintColor: Colors.transparent,
      elevation       : 0,
      shape           : RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side        : const BorderSide(color: AppColors.darkBorder),
      ),
    ),

    snackBarTheme: SnackBarThemeData(
      behavior         : SnackBarBehavior.floating,
      backgroundColor  : AppColors.darkSurface2,
      contentTextStyle : const TextStyle(color: AppColors.darkTextPrimary, fontWeight: FontWeight.w600),
      shape            : RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
    ),

    chipTheme: ChipThemeData(
      backgroundColor: AppColors.darkSurface2,
      selectedColor  : AppColors.darkSurface2,
      labelStyle     : const TextStyle(color: AppColors.darkTextPrimary, fontWeight: FontWeight.w600, fontSize: 12),
      shape          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusChip)),
      side           : const BorderSide(color: AppColors.darkBorder),
    ),

    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.darkBg : AppColors.darkTextMuted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.primaryCoral : AppColors.darkDivider),
    ),

    checkboxTheme: CheckboxThemeData(
      fillColor : WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.primaryCoral : Colors.transparent),
      side  : const BorderSide(color: AppColors.darkTextMuted),
      shape : RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),

    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primaryCoral),

    dividerTheme: const DividerThemeData(
      color: AppColors.darkDivider, thickness: 1, space: 1,
    ),
  );
}
