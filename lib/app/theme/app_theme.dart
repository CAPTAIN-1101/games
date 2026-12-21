import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const ink = Color(0xFF171321);
  static const bg = Color(0xFFFFF7E8);
  static const primary = Color(0xFFE4572E);
  static const secondary = Color(0xFF1B7A6B);
  static const accent = Color(0xFFF2B705);
  static const danger = Color(0xFFD7263D);
  static const card = Colors.white;
}

class AppTheme {
  static ThemeData get light {
    final base = ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary, surface: AppColors.bg));
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bg,
      textTheme: GoogleFonts.dmSansTextTheme(base.textTheme).copyWith(
        displayLarge: GoogleFonts.baloo2(fontSize: 44, fontWeight: FontWeight.w800, color: AppColors.ink),
        headlineMedium: GoogleFonts.baloo2(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.ink),
        titleLarge: GoogleFonts.baloo2(fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.ink),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary, foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      )),
      cardTheme: CardThemeData(color: AppColors.card, elevation: 2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
