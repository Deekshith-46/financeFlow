import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_theme.dart';
import 'theme_extensions.dart';

ThemeData buildLightTheme() {
  const cs = ColorScheme.light(
    primary             : AppColors.primaryCoral,
    onPrimary           : Colors.white,
    primaryContainer    : AppColors.tintPeach,
    onPrimaryContainer  : AppColors.lightTextPrimary,
    secondary           : AppColors.savings,
    onSecondary         : Colors.white,
    secondaryContainer  : AppColors.tintLavender,
    onSecondaryContainer: AppColors.lightTextPrimary,
    tertiary            : AppColors.balance,
    onTertiary          : Colors.white,
    tertiaryContainer   : AppColors.tintBlue,
    onTertiaryContainer : AppColors.lightTextPrimary,
    error               : AppColors.error,
    onError             : Colors.white,
    surface             : AppColors.lightSurface,
    onSurface           : AppColors.lightTextPrimary,
    onSurfaceVariant    : AppColors.lightTextSecondary,
    outline             : AppColors.lightBorder,
    outlineVariant      : AppColors.lightDivider,
    surfaceContainerHighest: AppColors.lightSurface2,
    surfaceTint         : Colors.transparent,
    shadow              : AppColors.lightTextPrimary,
  );

  final base = GoogleFonts.manropeTextTheme();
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
  ).apply(bodyColor: AppColors.lightTextPrimary, displayColor: AppColors.lightTextPrimary);

  return ThemeData(
    useMaterial3            : true,
    brightness              : Brightness.light,
    colorScheme             : cs,
    extensions              : const <ThemeExtension<dynamic>>[FinoraTheme.light],
    scaffoldBackgroundColor : AppColors.lightBg,
    canvasColor             : AppColors.lightSurface,
    dividerColor            : AppColors.lightDivider,
    textTheme               : text,

    iconTheme: const IconThemeData(color: AppColors.lightTextSecondary, size: 22),

    appBarTheme: AppBarTheme(
      backgroundColor  : AppColors.lightBg,
      foregroundColor  : AppColors.lightTextPrimary,
      elevation        : 0,
      scrolledUnderElevation: 0,
      centerTitle      : false,
      surfaceTintColor : Colors.transparent,
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor          : Colors.transparent,
        statusBarIconBrightness : Brightness.dark,
      ),
      titleTextStyle: GoogleFonts.manrope(
        color: AppColors.lightTextPrimary,
        fontSize: 20, fontWeight: FontWeight.w800,
      ),
    ),

    cardTheme: CardThemeData(
      color           : AppColors.lightSurface,
      elevation       : 0,
      shape           : RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: const BorderSide(color: AppColors.lightBorder, width: 1),
      ),
      margin          : EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled          : true,
      fillColor       : AppColors.lightSurface,
      hintStyle       : const TextStyle(color: AppColors.lightTextMuted),
      labelStyle      : const TextStyle(color: AppColors.lightTextSecondary),
      prefixIconColor : AppColors.lightTextMuted,
      suffixIconColor : AppColors.lightTextSecondary,
      errorStyle      : const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide  : const BorderSide(color: AppColors.lightBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide  : const BorderSide(color: AppColors.lightBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide  : const BorderSide(color: AppColors.primaryCoral, width: 2),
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
        foregroundColor: AppColors.lightTextPrimary,
        side           : const BorderSide(color: AppColors.lightBorder),
        minimumSize    : const Size(48, 50),
        shape          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusControl)),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryCoral,
        textStyle      : const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),

    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primaryCoral,
      foregroundColor: Colors.white,
      elevation      : 4,
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor   : AppColors.lightSurface,
      indicatorColor    : AppColors.tintPeach,
      elevation         : 0,
      height            : 66,
      labelTextStyle    : WidgetStateProperty.resolveWith((s) => TextStyle(
        color     : s.contains(WidgetState.selected) ? AppColors.primaryCoral : AppColors.lightTextMuted,
        fontSize  : 11,
        fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
      )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
        color: s.contains(WidgetState.selected) ? AppColors.primaryCoral : AppColors.lightTextMuted,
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
      backgroundColor : AppColors.lightSurface,
      surfaceTintColor: Colors.transparent,
      elevation       : 0,
      shape           : RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side        : const BorderSide(color: AppColors.lightBorder),
      ),
    ),

    snackBarTheme: SnackBarThemeData(
      behavior         : SnackBarBehavior.floating,
      backgroundColor  : AppColors.lightTextPrimary,
      contentTextStyle : const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      shape            : RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),

    chipTheme: ChipThemeData(
      backgroundColor: AppColors.lightSurface2,
      selectedColor  : AppColors.tintPeach,
      labelStyle     : const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      shape          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusChip)),
      side           : const BorderSide(color: AppColors.lightBorder),
    ),

    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? Colors.white : AppColors.lightTextMuted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.primaryCoral : AppColors.lightDivider),
    ),

    checkboxTheme: CheckboxThemeData(
      fillColor : WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.primaryCoral : Colors.transparent),
      side  : const BorderSide(color: AppColors.lightTextMuted),
      shape : RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),

    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primaryCoral),

    dividerTheme: const DividerThemeData(
      color: AppColors.lightDivider, thickness: 1, space: 1,
    ),
  );
}
