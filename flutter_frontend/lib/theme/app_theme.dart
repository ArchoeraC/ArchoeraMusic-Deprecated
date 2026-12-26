import 'package:flutter/material.dart';

class AppTheme {
  // Royal Blue - primary
  static const Color _primary = Color(0xFF4169E1);
  // Spotify Green - accent
  static const Color _accent = Color(0xFF1DB954);

  static ThemeData get lightTheme => _buildTheme(Brightness.light);
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = isDark
        ? const ColorScheme.dark(
            primary: _primary,
            onPrimary: Colors.white,
            primaryContainer: Color(0xFF1A3A8A),
            onPrimaryContainer: Colors.white,
            secondary: _accent,
            onSecondary: Colors.white,
            secondaryContainer: Color(0xFF0D5F2C),
            tertiary: Color(0xFF7C4DFF),
            surface: Color(0xFF0F1117),
            onSurface: Color(0xFFE1E1E6),
            surfaceContainerHighest: Color(0xFF1E1F26),
            surfaceContainerLow: Color(0xFF16171D),
            onSurfaceVariant: Color(0xFF9E9EA7),
            outlineVariant: Color(0xFF2E2F38),
          )
        : const ColorScheme.light(
            primary: _primary,
            onPrimary: Colors.white,
            primaryContainer: Color(0xFFD6E3FF),
            onPrimaryContainer: Color(0xFF001B3E),
            secondary: _accent,
            onSecondary: Colors.white,
            secondaryContainer: Color(0xFFC8E6C9),
            tertiary: Color(0xFF7C4DFF),
            surface: Color(0xFFF8F9FA),
            onSurface: Color(0xFF1A1A2E),
            surfaceContainerHighest: Color(0xFFE8E8ED),
            surfaceContainerLow: Color(0xFFF0F0F5),
            onSurfaceVariant: Color(0xFF6B6B76),
            outlineVariant: Color(0xFFD0D0D8),
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,

      // AppBar
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),

      // Card
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),

      // ListTile
      listTileTheme: ListTileThemeData(
        selectedColor: colorScheme.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),

      // Slider
      sliderTheme: SliderThemeData(
        activeTrackColor: colorScheme.primary,
        inactiveTrackColor: colorScheme.surfaceContainerHighest,
        thumbColor: colorScheme.primary,
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
      ),

      // ElevatedButton
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),

      // TextButton
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
        ),
      ),

      // Input
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        border: UnderlineInputBorder(
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
      ),

      // Chip
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerHighest,
        selectedColor: colorScheme.primaryContainer,
        labelStyle: TextStyle(color: colorScheme.onSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide.none,
      ),

      // TabBar
      tabBarTheme: TabBarThemeData(
        labelColor: colorScheme.primary,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        indicatorColor: colorScheme.primary,
        indicatorSize: TabBarIndicatorSize.label,
      ),

      // BottomSheet
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),

      // Dialog
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),

      // Text
      textTheme: Typography.englishLike2021.merge(Typography.dense2021),
    );
  }
}
