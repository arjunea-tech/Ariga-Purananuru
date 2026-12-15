import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Colours taken from the current Ionic app (`mobile/src/styles.css`, student tabs).
class AppColors {
  AppColors._();

  static const primary = Color(0xFF0EA5E9); // sky blue
  static const secondary = Color(0xFFF43F5E); // rose
  static const background = Color(0xFFFFFBF5); // warm cream
  static const text = Color(0xFF1F2937);

  // Per-tab accent colours.
  static const home = Color(0xFF0EA5E9);
  static const learn = Color(0xFF10B981);
  static const practice = Color(0xFFF59E0B);
  static const progress = Color(0xFF8B5CF6);
  static const store = Color(0xFF14B8A6);
  static const profile = Color(0xFFF43F5E);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.secondary,
      surface: AppColors.background,
    );
    final base = ThemeData(colorScheme: scheme, scaffoldBackgroundColor: AppColors.background);

    return base.copyWith(
      // Same font family as the web app; renders Tamil and Latin text.
      textTheme: GoogleFonts.balooThambi2TextTheme(base.textTheme).apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }
}
