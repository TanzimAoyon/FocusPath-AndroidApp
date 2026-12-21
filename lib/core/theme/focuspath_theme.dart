import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'focuspath_colors.dart';

/// Builds FocusPath's calm forest-green and warm-cream Material 3 theme,
/// plus the dedicated dark canvas theme for the Focus Shield countdown route.
class FocusPathTheme {
  const FocusPathTheme._();

  static ThemeData light({bool useGoogleFonts = true}) {
    final baseColorScheme = ColorScheme.fromSeed(
      seedColor: FocusPathColors.primaryGreen,
      brightness: Brightness.light,
      primary: FocusPathColors.primaryGreen,
      onPrimary: Colors.white,
      primaryContainer: FocusPathColors.softMint,
      onPrimaryContainer: FocusPathColors.deepForestGreen,
      secondary: FocusPathColors.freshLeafGreen,
      onSecondary: Colors.white,
      secondaryContainer: FocusPathColors.paleSage,
      onSecondaryContainer: FocusPathColors.ink,
      tertiary: FocusPathColors.streakForeground,
      tertiaryContainer: FocusPathColors.streakBackground,
      surface: FocusPathColors.cardSurface,
      onSurface: FocusPathColors.ink,
      onSurfaceVariant: FocusPathColors.mutedInk,
      outline: FocusPathColors.borderLine,
      outlineVariant: FocusPathColors.subtleBorder,
      error: FocusPathColors.errorCoral,
      errorContainer: FocusPathColors.errorSurface,
    );

    final baseTextTheme = useGoogleFonts
        ? GoogleFonts.plusJakartaSansTextTheme()
        : ThemeData.light(useMaterial3: true).textTheme;

    final textTheme = baseTextTheme.apply(
      bodyColor: FocusPathColors.ink,
      displayColor: FocusPathColors.ink,
    ).copyWith(
      headlineLarge: baseTextTheme.headlineLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        color: FocusPathColors.ink,
      ),
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: FocusPathColors.ink,
      ),
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: FocusPathColors.ink,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: FocusPathColors.ink,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: FocusPathColors.ink,
      ),
      titleSmall: baseTextTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: FocusPathColors.ink,
      ),
      labelLarge: baseTextTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      ),
      labelSmall: baseTextTheme.labelSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: FocusPathColors.deepForestGreen,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        color: FocusPathColors.ink,
        height: 1.45,
      ),
      bodySmall: baseTextTheme.bodySmall?.copyWith(
        color: FocusPathColors.mutedInk,
        height: 1.4,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: baseColorScheme,
      scaffoldBackgroundColor: FocusPathColors.softSageBackground,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: FocusPathColors.softSageBackground,
        foregroundColor: FocusPathColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: FocusPathColors.ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: FocusPathColors.cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: FocusPathColors.subtleBorder),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: FocusPathColors.primaryGreen,
          foregroundColor: Colors.white,
          disabledBackgroundColor: FocusPathColors.borderLine,
          disabledForegroundColor: FocusPathColors.mutedInk,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: FocusPathColors.primaryGreen,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: FocusPathColors.deepForestGreen,
          backgroundColor: FocusPathColors.cardSurface,
          side: const BorderSide(color: FocusPathColors.borderLine, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: FocusPathColors.deepForestGreen,
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FocusPathColors.creamBackground,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle: const TextStyle(color: FocusPathColors.mutedInk),
        hintStyle: const TextStyle(color: FocusPathColors.subtleMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FocusPathColors.borderLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FocusPathColors.borderLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: FocusPathColors.primaryGreen,
            width: 1.8,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FocusPathColors.errorCoral),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: FocusPathColors.cardSurface,
        elevation: 0,
        indicatorColor: FocusPathColors.softMint,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected
                ? FocusPathColors.deepForestGreen
                : FocusPathColors.mutedInk,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected
                ? FocusPathColors.deepForestGreen
                : FocusPathColors.mutedInk,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: FocusPathColors.cardSurface,
        selectedColor: FocusPathColors.softMint,
        side: const BorderSide(color: FocusPathColors.borderLine),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: textTheme.labelMedium?.copyWith(
          color: FocusPathColors.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: FocusPathColors.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: const DividerThemeData(
        color: FocusPathColors.subtleBorder,
        thickness: 1,
      ),
    );
  }

  /// Dark forest canvas theme specifically for the distraction-free Focus Shield route.
  static ThemeData focusShieldDark({bool useGoogleFonts = true}) {
    final baseTextTheme = useGoogleFonts
        ? GoogleFonts.plusJakartaSansTextTheme(
            ThemeData.dark(useMaterial3: true).textTheme,
          )
        : ThemeData.dark(useMaterial3: true).textTheme;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: FocusPathColors.focusShieldCanvas,
      colorScheme: const ColorScheme.dark(
        primary: FocusPathColors.freshLeafGreen,
        onPrimary: Colors.white,
        surface: FocusPathColors.focusShieldSurface,
        onSurface: FocusPathColors.focusShieldOnCanvas,
      ),
      textTheme: baseTextTheme.apply(
        bodyColor: FocusPathColors.focusShieldOnCanvas,
        displayColor: FocusPathColors.focusShieldOnCanvas,
      ),
    );
  }
}
