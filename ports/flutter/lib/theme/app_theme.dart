import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

enum UiStyle {
  system,
  material,
  cupertino,
  fluent,
}

class AppTheme {
  static const Color primaryAmber = Color(0xFFFF6B00);
  static const Color primaryAmberBright = Color(0xFFFF7A1A);
  static const Color secondaryAmber = Color(0xFFFFD000);
  static const Color backgroundDark = Color(0xFF121212);
  static const Color surfaceDark = Color(0xFF151515);
  static const Color surfaceElevated = Color(0xFF1E1E1E);
  static const Color surfaceLight = Color(0xFF282828);
  static const Color textLight = Color(0xFFF5F5F5);
  static const Color textMuted = Color(0xFF8E8E93);
  static const Color cardBorder = Color(0xFF2C2C2E);

  static bool isCupertino(BuildContext context, UiStyle style) {
    if (style == UiStyle.cupertino) return true;
    if (style == UiStyle.material || style == UiStyle.fluent) return false;
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  }

  static bool isFluent(BuildContext context, UiStyle style) {
    if (style == UiStyle.fluent) return true;
    if (style == UiStyle.material || style == UiStyle.cupertino) return false;
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.windows;
  }

  static ThemeData materialDarkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: backgroundDark,
      colorScheme: const ColorScheme.dark(
        primary: primaryAmber,
        secondary: secondaryAmber,
        surface: surfaceDark,
        onSurface: textLight,
        onPrimary: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceDark,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: textLight),
        titleTextStyle: TextStyle(
          color: textLight,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceDark,
        indicatorColor: primaryAmber.withValues(alpha: 0.25),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: primaryAmberBright);
          }
          return const IconThemeData(color: textMuted);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: primaryAmberBright,
            );
          }
          return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: textMuted,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: surfaceDark,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      cupertinoOverrideTheme: cupertinoDarkTheme(),
    );
  }

  static CupertinoThemeData cupertinoDarkTheme() {
    return const CupertinoThemeData(
      brightness: Brightness.dark,
      primaryColor: primaryAmber,
      primaryContrastingColor: Colors.white,
      barBackgroundColor: Color(0xE6191D24), // Frosted glass surface dark
      scaffoldBackgroundColor: backgroundDark,
      textTheme: CupertinoTextThemeData(
        primaryColor: textLight,
        textStyle: TextStyle(color: textLight, fontSize: 14),
        navTitleTextStyle: TextStyle(
          color: textLight,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        navLargeTitleTextStyle: TextStyle(
          color: textLight,
          fontSize: 34,
          fontWeight: FontWeight.bold,
        ),
        tabLabelTextStyle: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  static const List<Color> enginePalette = [
    Color(0xFFE67E22), // Amber
    Color(0xFF3498DB), // Blue
    Color(0xFF9B59B6), // Purple
    Color(0xFF2ECC71), // Emerald
    Color(0xFFF1C40F), // Gold
    Color(0xFF1ABC9C), // Teal
    Color(0xFFE74C3C), // Coral
    Color(0xFF8E44AD), // Violet
    Color(0xFF27AE60), // Green
    Color(0xFF2980B9), // Cobalt
    Color(0xFFD35400), // Rust
    Color(0xFFC0392B), // Crimson
  ];

  static int _hashEngineId(String engineId) {
    var h = 0x811c9dc5; // 2166136261 (FNV-1a 32-bit offset basis)
    for (final codeUnit in engineId.toLowerCase().codeUnits) {
      h = ((h ^ codeUnit) * 0x01000193) & 0xFFFFFFFF;
    }
    return h;
  }

  static Color getEngineAccent(String engineId) {
    final lower = engineId.toLowerCase();
    switch (lower) {
      case 'scumm':
        return const Color(0xFF9B59B6); // SCUMM Purple
      case 'sky':
        return const Color(0xFF00ACC1); // Revolution / Sky Cyan
      case 'queen':
        return const Color(0xFF1B8A44); // Queen Jungle Green
      case 'grim':
        return const Color(0xFFEAB308); // Grim Gold
      case 'plumbers':
        return const Color(0xFFE11D48); // Plumbers Crimson
      case 'kyra':
        return const Color(0xFF8B5CF6); // Kyrandia Violet
      case 'gob':
        return const Color(0xFFF97316); // Goblins Orange
      case 'agi':
      case 'sci':
        return const Color(0xFF0284C7); // Sierra Blue
      default:
        if (engineId.isEmpty) return const Color(0xFF34495E);
        return enginePalette[_hashEngineId(engineId) % enginePalette.length];
    }
  }

  static IconData getEngineIcon(String engineId, {bool isCupertino = false}) {
    return isCupertino
        ? CupertinoIcons.game_controller_solid
        : Icons.sports_esports;
  }
}
