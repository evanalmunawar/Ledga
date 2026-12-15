import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet warna inti Ledga, diambil dari identitas logo (gradasi biru).
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF2047C9);
  static const Color primaryLight = Color(0xFF5B9BFF);

  static const Color income = Color(0xFF1FA971);
  static const Color expense = Color(0xFFE5484D);

  static const Color lightBackground = Color(0xFFF7F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);

  static const Color darkBackground = Color(0xFF14161C);
  static const Color darkSurface = Color(0xFF1D2029);
}

/// Definisi tema terang dan gelap untuk seluruh aplikasi.
class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: AppColors.lightBackground,
      textTheme: GoogleFonts.interTextTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightBackground,
        foregroundColor: Colors.black87,
        elevation: 0,
        centerTitle: false,
      ),
      // Sejak Flutter 3.27 ("component theme normalization"), tipe field
      // ThemeData.cardTheme adalah CardThemeData (bukan lagi CardTheme,
      // yang sekarang murni nama widget/builder).
      cardTheme: CardThemeData(
        color: AppColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryLight,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: AppColors.darkBackground,
      textTheme: GoogleFonts.interTextTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
