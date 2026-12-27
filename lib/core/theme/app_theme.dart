import 'package:material_ui/material_ui.dart';

/// HarmonyOS-inspired palette.
abstract final class NexoColors {
  static const blue = Color(0xFF0A59F7);
  static const glow = Color(0xFF3B82F6);
  static const mint = Color(0xFF00B578);
  static const danger = Color(0xFFE5484D);

  static const lightBackground = [Color(0xFFF2F5FA), Color(0xFFE6ECF5)];
  static const darkBackground = [Color(0xFF0E1117), Color(0xFF161B26)];
}

extension NexoTheme on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get ink => isDark ? const Color(0xFFF1F4FA) : const Color(0xFF111827);
  Color get muted => isDark ? const Color(0xFF9AA5B8) : const Color(0xFF64748B);
  Color get soft => isDark ? const Color(0xFF2A3348) : const Color(0xFFE2E8F0);
  Color get glass => isDark
      ? const Color(0xFF1E2638).withValues(alpha: 0.75)
      : const Color(0xFFFFFFFF).withValues(alpha: 0.75);
  Color get glassBorder =>
      Colors.white.withValues(alpha: isDark ? 0.08 : 0.9);
}

/// Numbers that do not jump around while they update.
const List<FontFeature> kTabular = [FontFeature.tabularFigures()];

ThemeData buildNexoTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: NexoColors.blue,
    brightness: brightness,
  ).copyWith(
    primary: NexoColors.blue,
    onPrimary: Colors.white,
    surface: dark ? const Color(0xFF161B26) : const Color(0xFFF7F9FD),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'PlusJakartaSans',
    scaffoldBackgroundColor:
        dark ? const Color(0xFF0E1117) : const Color(0xFFF2F5FA),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(64, 48),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
    inputDecorationTheme: const InputDecorationThemeData(
      border: InputBorder.none,
      isDense: true,
    ),
  );
}
