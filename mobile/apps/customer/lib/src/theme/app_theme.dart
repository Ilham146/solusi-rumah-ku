import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  // Putih dominan
  static const white = Color(0xFFFFFFFF);
  static const canvas = Color(0xFFF7F9F8);
  static const border = Color(0xFFDCE3DF);
  static const ink = Color(0xFF1E2421);      // Kontras ~15.8:1 di atas putih
  static const inkMuted = Color(0xFF54615A); // Kontras ~6.5:1 di atas putih

  // Sage identitas
  static const sage = Color(0xFF3E6354);     // Kontras ~6.7:1 dengan teks putih
  static const sageSoft = Color(0xFFE8F0EC);
  static const sageDark = Color(0xFF1E352C); // Kontras ~11.2:1 di atas sageSoft

  // Oranye aksen terbatas (CTA prioritas / badge terbatas)
  static const orange = Color(0xFFC2410C);     // Kontras ~5.2:1 dengan teks putih
  static const orangeSoft = Color(0xFFFFF3EC);
  static const orangeDark = Color(0xFF9A3412); // Kontras ~6.7:1 di atas orangeSoft

  // Darurat / error (SOS Rumah)
  static const danger = Color(0xFFB3261E);     // Kontras ~6.6:1 dengan teks putih
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
}

abstract final class AppTheme {
  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: AppColors.sage,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.sageSoft,
      onPrimaryContainer: AppColors.sageDark,
      secondary: AppColors.orange,
      onSecondary: AppColors.white,
      secondaryContainer: AppColors.orangeSoft,
      onSecondaryContainer: AppColors.orangeDark,
      surface: AppColors.white,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkMuted,
      outline: Color(0xFF84948B),
      outlineVariant: AppColors.border,
      error: AppColors.danger,
      onError: AppColors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.sage, width: 1.5),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: AppColors.white,
        indicatorColor: AppColors.sageSoft,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}
