import 'package:flutter/material.dart';

/// Palet warna Olive & Honey berdasarkan referensi desain Stitch SiMikro.
abstract final class AppColors {
  static const Color warmLinen = Color(0xFFF0EBDD);
  static const Color mutedOlive = Color(0xFFA5A17B);
  static const Color deepOlive = Color(0xFF666B45);
  static const Color honeyGold = Color(0xFFD8AD52);
  static const Color sandBeige = Color(0xFFE5D7B9);
  static const Color charcoalOlive = Color(0xFF34372C);

  static const Color outline = Color(0xFF76786B);
  static const Color outlineVariant = Color(0xFFC6C8B8);

  static const Color success = Color(0xFF454A27);
  static const Color onSuccess = Color(0xFFFCFEED);
  static const Color warning = Color(0xFF7A5900);
  static const Color onWarning = Color(0xFFFFEFD5);

  static const Color onPrimary = Color(0xFFFCFEED);
  static const Color primaryContainer = Color(0xFFE1E6B7);
  static const Color onPrimaryContainer = Color(0xFF2E3312);
  static const Color onSecondary = Color(0xFF1A1D13);
  static const Color onAccent = Color(0xFF261900);

  static const Color surfaceVariant = Color(0xFFE2E4D4);
  static const Color onSurfaceVariant = Color(0xFF5D6053);

  static const Color error = Color(0xFFBA1A1A);
  static const Color onError = Color(0xFFFFFFFF);
}

/// Token jarak (spacing) standar SiMikro.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double section = 40;
}

/// Token radius sudut standar SiMikro.
abstract final class AppRadius {
  static const double none = 0;
  static const double sm = 2;
  static const double base = 4;
  static const double md = 6;
  static const double lg = 8;
  static const double full = 9999;
}

/// Tema terpusat SiMikro (Olive & Honey Editorial).
abstract final class AppTheme {
  static final ColorScheme _colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.deepOlive,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.onPrimaryContainer,
    secondary: AppColors.mutedOlive,
    onSecondary: AppColors.onSecondary,
    secondaryContainer: AppColors.sandBeige,
    onSecondaryContainer: AppColors.charcoalOlive,
    tertiary: AppColors.honeyGold,
    onTertiary: AppColors.onAccent,
    error: AppColors.error,
    onError: AppColors.onError,
    surface: AppColors.warmLinen,
    onSurface: AppColors.charcoalOlive,
    surfaceContainerHighest: AppColors.surfaceVariant,
    onSurfaceVariant: AppColors.onSurfaceVariant,
    outline: AppColors.outline,
    outlineVariant: AppColors.outlineVariant,
  );

  static const TextStyle monoMetric = TextStyle(
    fontFamily: 'monospace',
    fontSize: 28,
    height: 32 / 28,
    letterSpacing: -0.5,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
    color: AppColors.charcoalOlive,
  );

  static ThemeData get lightTheme {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: _colorScheme,
      scaffoldBackgroundColor: AppColors.warmLinen,
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.deepOlive,
        foregroundColor: AppColors.warmLinen,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.warmLinen,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.outlineVariant),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.warmLinen,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.deepOlive, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.deepOlive,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 12,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.charcoalOlive,
          side: const BorderSide(color: AppColors.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 12,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.deepOlive,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceVariant,
        selectedColor: AppColors.deepOlive,
        labelStyle: const TextStyle(
          fontSize: 12,
          color: AppColors.charcoalOlive,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12,
          color: AppColors.onPrimary,
        ),
        side: const BorderSide(color: AppColors.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.warmLinen,
        indicatorColor: AppColors.sandBeige,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? AppColors.charcoalOlive
                : AppColors.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? AppColors.deepOlive
                : AppColors.onSurfaceVariant,
          );
        }),
      ),
      textTheme: base.textTheme.copyWith(
        headlineLarge: const TextStyle(
          fontSize: 28,
          height: 34 / 28,
          letterSpacing: -0.25,
          fontWeight: FontWeight.w500,
          color: AppColors.charcoalOlive,
        ),
        headlineMedium: const TextStyle(
          fontSize: 24,
          height: 30 / 24,
          letterSpacing: -0.15,
          fontWeight: FontWeight.w500,
          color: AppColors.charcoalOlive,
        ),
        titleLarge: const TextStyle(
          fontSize: 18,
          height: 24 / 18,
          fontWeight: FontWeight.w700,
          color: AppColors.charcoalOlive,
        ),
        titleMedium: const TextStyle(
          fontSize: 16,
          height: 22 / 16,
          fontWeight: FontWeight.w700,
          color: AppColors.charcoalOlive,
        ),
        bodyLarge: const TextStyle(
          fontSize: 16,
          height: 24 / 16,
          fontWeight: FontWeight.w400,
          color: AppColors.charcoalOlive,
        ),
        bodyMedium: const TextStyle(
          fontSize: 14,
          height: 21 / 14,
          fontWeight: FontWeight.w400,
          color: AppColors.charcoalOlive,
        ),
        bodySmall: const TextStyle(
          fontSize: 12,
          height: 18 / 12,
          letterSpacing: 0.1,
          fontWeight: FontWeight.w400,
          color: AppColors.onSurfaceVariant,
        ),
        labelLarge: const TextStyle(
          fontSize: 14,
          height: 20 / 14,
          letterSpacing: 0.2,
          fontWeight: FontWeight.w700,
          color: AppColors.charcoalOlive,
        ),
        labelSmall: const TextStyle(
          fontSize: 11,
          height: 16 / 11,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w500,
          color: AppColors.onSurfaceVariant,
        ),
      ),
    );
  }
}
