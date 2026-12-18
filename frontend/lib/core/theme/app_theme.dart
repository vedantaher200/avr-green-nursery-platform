import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// AVRGREEN Enterprise Design System — Theme & Tokens
// ─────────────────────────────────────────────────────────────────────────────

class AVRColors {
  AVRColors._();

  // Final Premium Modern Glass Brand Identity (Emerald + Soft Cream)
  static const Color primaryEmerald = Color(0xFF087F5B);
  static const Color deepForest = Color(0xFF183C30);
  static const Color softCream = Color(0xFFF8F5EA);
  static const Color mintGlass = Color(0xFFDDF3E8);
  static const Color glassBorder = Color(0x2E087F5B);

  // Semantic Enterprise Aliases
  static const Color deepEmerald = deepForest;
  static const Color primaryGreen = primaryEmerald;
  static const Color accentSage = Color(0xFFA5BFA8);
  static const Color warmIvory = softCream;
  static const Color whiteSurface = Color(0xFFFFFFFF);
  static const Color primaryText = Color(0xFF20382E);
  static const Color secondaryText = Color(0xFF718078);
  static const Color enterpriseTextPrimary = primaryText;
  static const Color enterpriseTextSecondary = secondaryText;
  static const Color enterpriseBorder = Color(0xFFDCEBE3);
  static const Color enterpriseGreenSurface = mintGlass;

  // Preserved Legacy Brand Tokens (backwards compatibility with existing modules & tests)
  static const Color forestGreen = Color(0xFF1F5D3A);
  static const Color forestGreenLight = primaryEmerald;
  static const Color forestGreenDark = deepForest;
  static const Color forestGreenSurface = mintGlass;

  static const Color terracotta = Color(0xFFC9713D);
  static const Color terracottaLight = Color(0xFFDC8654);
  static const Color terracottaDark = Color(0xFFA65626);
  static const Color terracottaSurface = Color(0xFFFDF2EC);

  static const Color sage = Color(0xFFA8C5A0);
  static const Color sageLight = Color(0xFFC0D7BA);
  static const Color sageSurface = Color(0xFFF1F5EF);

  // Neutral Surfaces & Text
  static const Color backgroundLight = softCream;
  static const Color backgroundDark = Color(0xFF0E1B16);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF152620);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF1A2F27);

  // Accessible Status Colors
  static const Color success = Color(0xFF3C9A5F);
  static const Color warning = Color(0xFFD98E27);
  static const Color error = Color(0xFFB84C3C);
  static const Color danger = error;
  static const Color info = Color(0xFF2563EB);

  // Golden Accent
  static const Color goldAccent = Color(0xFFE5B548);
  static const Color goldDark = Color(0xFFB8860B);
  static const Color goldSurface = Color(0xFFFDF8EB);

  // Borders & Dividers
  static const Color borderSubtle = Color(0xFFDCEBE3);
  static const Color borderDark = Color(0xFF294339);
  static const Color borderPromotional = Color(0xFFF2CA68);

  // Typography Colors
  static const Color textPrimary = primaryText;
  static const Color textSecondary = secondaryText;
  static const Color textDisabled = Color(0xFFA0ACA4);
  static const Color textOnDark = Color(0xFFF0F5F2);

  // Subtle Enterprise Surfaces / Gradients (restrained usage)
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deepEmerald, primaryGreen],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [deepEmerald, primaryGreen],
  );

  static const LinearGradient terracottaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [terracotta, terracottaLight],
  );

  static const LinearGradient sageGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentSage, sageLight],
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Theme Mode Persistence (Light Default + Clean Dark Toggle)
// ─────────────────────────────────────────────────────────────────────────────
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier([super.initial = ThemeMode.light]);

  static const _prefKey = 'avrgreen_theme_mode';

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, mode.name);
    } catch (_) {}
  }

  Future<void> toggle() async {
    await setThemeMode(state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(ThemeMode.light),
);

// ─────────────────────────────────────────────────────────────────────────────
// Typography Hierarchy
// ─────────────────────────────────────────────────────────────────────────────
class AVRTextStyles {
  AVRTextStyles._();

  static TextStyle get displayLarge => GoogleFonts.plusJakartaSans(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      );
  static TextStyle get displayMedium => GoogleFonts.plusJakartaSans(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
      );
  static TextStyle get headlineLarge => GoogleFonts.plusJakartaSans(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
      );
  static TextStyle get headlineMedium => GoogleFonts.plusJakartaSans(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.15,
      );
  static TextStyle get headlineSmall => GoogleFonts.plusJakartaSans(
        fontSize: 19,
        fontWeight: FontWeight.w700,
      );
  static TextStyle get titleLarge => GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w600,
      );
  static TextStyle get titleMedium => GoogleFonts.plusJakartaSans(
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      );
  static TextStyle get titleSmall => GoogleFonts.plusJakartaSans(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      );
  static TextStyle get bodyLarge => GoogleFonts.plusJakartaSans(
        fontSize: 15,
        fontWeight: FontWeight.w400,
      );
  static TextStyle get bodyMedium => GoogleFonts.plusJakartaSans(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
      );
  static TextStyle get bodySmall => GoogleFonts.plusJakartaSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
      );
  static TextStyle get labelLarge => GoogleFonts.plusJakartaSans(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
      );
  static TextStyle get labelSmall => GoogleFonts.plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.25,
      );
  static TextStyle get kpiValue => GoogleFonts.plusJakartaSans(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Enterprise Material 3 Theme Builder
// ─────────────────────────────────────────────────────────────────────────────
class AVRTheme {
  AVRTheme._();

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AVRColors.primaryGreen,
      brightness: Brightness.light,
      primary: AVRColors.primaryGreen,
      onPrimary: Colors.white,
      primaryContainer: AVRColors.enterpriseGreenSurface,
      onPrimaryContainer: AVRColors.deepEmerald,
      secondary: AVRColors.terracotta,
      onSecondary: Colors.white,
      secondaryContainer: AVRColors.terracottaSurface,
      tertiary: AVRColors.accentSage,
      surface: AVRColors.whiteSurface,
      onSurface: AVRColors.enterpriseTextPrimary,
      outline: AVRColors.enterpriseBorder,
      error: AVRColors.error,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AVRColors.warmIvory,
      textTheme: _buildTextTheme(AVRColors.enterpriseTextPrimary),
      appBarTheme: AppBarTheme(
        backgroundColor: AVRColors.whiteSurface,
        foregroundColor: AVRColors.enterpriseTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: AVRTextStyles.titleLarge.copyWith(color: AVRColors.enterpriseTextPrimary),
      ),
      cardTheme: CardThemeData(
        color: AVRColors.whiteSurface.withValues(alpha: 0.90),
        elevation: 0,
        shadowColor: AVRColors.deepForest.withValues(alpha: 0.05),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AVRColors.glassBorder, width: 1.1),
        ),
        surfaceTintColor: Colors.transparent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AVRColors.primaryGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AVRColors.primaryGreen,
          side: const BorderSide(color: AVRColors.enterpriseBorder, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AVRColors.primaryGreen,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AVRColors.whiteSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AVRColors.enterpriseBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AVRColors.enterpriseBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AVRColors.primaryGreen, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AVRColors.error, width: 1),
        ),
        labelStyle: AVRTextStyles.bodyMedium.copyWith(color: AVRColors.enterpriseTextSecondary),
        hintStyle: AVRTextStyles.bodyMedium.copyWith(color: AVRColors.textDisabled),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AVRColors.whiteSurface,
        selectedItemColor: AVRColors.primaryGreen,
        unselectedItemColor: AVRColors.enterpriseTextSecondary,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AVRColors.whiteSurface,
        selectedColor: AVRColors.enterpriseGreenSurface,
        labelStyle: AVRTextStyles.labelSmall.copyWith(color: AVRColors.enterpriseTextPrimary),
        side: const BorderSide(color: AVRColors.enterpriseBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dividerTheme: const DividerThemeData(
        color: AVRColors.enterpriseBorder,
        thickness: 1,
        space: 1,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AVRColors.primaryGreen,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AVRColors.whiteSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 4,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AVRColors.deepEmerald,
        contentTextStyle: AVRTextStyles.bodyMedium.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: AVRColors.primaryGreen,
        unselectedLabelColor: AVRColors.enterpriseTextSecondary,
        indicatorColor: AVRColors.primaryGreen,
        dividerColor: AVRColors.enterpriseBorder,
      ),
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AVRColors.primaryGreen,
      brightness: Brightness.dark,
      primary: const Color(0xFF289673),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFF1A3A2F),
      surface: AVRColors.surfaceDark,
      onSurface: AVRColors.textOnDark,
      outline: AVRColors.borderDark,
      error: const Color(0xFFE06C5A),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AVRColors.backgroundDark,
      textTheme: _buildTextTheme(AVRColors.textOnDark),
      cardTheme: CardThemeData(
        color: AVRColors.cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AVRColors.borderDark, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AVRColors.surfaceDark,
        foregroundColor: AVRColors.textOnDark,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF192C25),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AVRColors.borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AVRColors.borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF289673), width: 1.8),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AVRColors.borderDark,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static TextTheme _buildTextTheme(Color baseColor) {
    return TextTheme(
      displayLarge: AVRTextStyles.displayLarge.copyWith(color: baseColor),
      displayMedium: AVRTextStyles.displayMedium.copyWith(color: baseColor),
      headlineLarge: AVRTextStyles.headlineLarge.copyWith(color: baseColor),
      headlineMedium: AVRTextStyles.headlineMedium.copyWith(color: baseColor),
      headlineSmall: AVRTextStyles.headlineSmall.copyWith(color: baseColor),
      titleLarge: AVRTextStyles.titleLarge.copyWith(color: baseColor),
      titleMedium: AVRTextStyles.titleMedium.copyWith(color: baseColor),
      titleSmall: AVRTextStyles.titleSmall.copyWith(color: baseColor),
      bodyLarge: AVRTextStyles.bodyLarge.copyWith(color: baseColor),
      bodyMedium: AVRTextStyles.bodyMedium.copyWith(color: baseColor),
      bodySmall: AVRTextStyles.bodySmall.copyWith(color: baseColor.withValues(alpha: 0.72)),
      labelLarge: AVRTextStyles.labelLarge.copyWith(color: baseColor),
      labelSmall: AVRTextStyles.labelSmall.copyWith(color: baseColor.withValues(alpha: 0.72)),
    );
  }
}
