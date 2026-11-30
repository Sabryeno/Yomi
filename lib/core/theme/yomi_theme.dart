import 'package:material_ui/material_ui.dart';

/// Palette C (olive + gold), 60 / 30 / 10.
/// 60%: base, 30%: olive (main), 10%: gold (one main action per screen).
class YomiColors {
  static const ivory = Color(0xFFF7F6F1);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const inkLight = Color(0xFF1D2416);
  static const olive = Color(0xFF4B5D3A);
  static const gold = Color(0xFFD4A017);

  static const baseDark = Color(0xFF12150F);
  static const surfaceDark = Color(0xFF1C2117);
  static const inkDark = Color(0xFFECEFE6);
  static const oliveDark = Color(0xFFA9BE8A);
  static const goldDark = Color(0xFFE0B33A);

  // Section touches: thin top line and icon only.
  static const plan = Color(0xFF5B6B8C);
  static const deen = Color(0xFF2E7D74);
  static const family = Color(0xFFC46B5A);
  static const money = Color(0xFF9C6B30);
  static const goals = Color(0xFF7A4E7E);

  static const success = Color(0xFF3E8E5A);
  static const alert = Color(0xFFC2453A);
}

ThemeData yomiTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: dark ? YomiColors.oliveDark : YomiColors.olive,
    onPrimary: dark ? YomiColors.baseDark : YomiColors.ivory,
    secondary: dark ? YomiColors.goldDark : YomiColors.gold,
    onSecondary: YomiColors.inkLight,
    error: YomiColors.alert,
    onError: Colors.white,
    surface: dark ? YomiColors.baseDark : YomiColors.ivory,
    onSurface: dark ? YomiColors.inkDark : YomiColors.inkLight,
    surfaceContainer: dark ? YomiColors.surfaceDark : YomiColors.surfaceLight,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: EdgeInsets.zero,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
