import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const daftarOrange = Color(0xFFF57C00);
const daftarDeepOrange = Color(0xFFE65100);
const daftarAmber = Color(0xFFFFB74D);
const daftarCoral = Color(0xFFFF7043);
const daftarTeal = Color(0xFF00897B);
const daftarInk = Color(0xFF2B1B12);

final themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.system);

Future<void> loadThemeMode() async {
  final prefs = await SharedPreferences.getInstance();
  final v = prefs.getString('theme_mode') ?? 'system';
  themeModeNotifier.value = switch (v) {
    'dark' => ThemeMode.dark,
    'light' => ThemeMode.light,
    _ => ThemeMode.system,
  };
}

Future<void> setThemeMode(ThemeMode mode) async {
  themeModeNotifier.value = mode;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('theme_mode', mode.name);
}

/// خلفية دافئة متدرجة مع توهجات ناعمة بلا Blur ثقيل،
/// لتعطي إحساسًا زجاجيًا فخمًا وتبقى الحركة سلسة.
class DaftarBackground extends StatelessWidget {
  const DaftarBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: dark
              ? const [
                  Color(0xFF241610),
                  Color(0xFF17110D),
                  Color(0xFF100D0B),
                ]
              : const [
                  Color(0xFFFFE7C7),
                  Color(0xFFFFF6EA),
                  Color(0xFFFFFBF4),
                ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          stops: const [0, 0.48, 1],
        ),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            top: -110,
            start: -80,
            child: _Glow(
              size: 250,
              color: daftarOrange.withValues(alpha: dark ? 0.20 : 0.24),
            ),
          ),
          PositionedDirectional(
            top: 260,
            end: -120,
            child: _Glow(
              size: 260,
              color: daftarTeal.withValues(alpha: dark ? 0.10 : 0.10),
            ),
          ),
          PositionedDirectional(
            bottom: -130,
            start: 30,
            child: _Glow(
              size: 240,
              color: daftarCoral.withValues(alpha: dark ? 0.13 : 0.14),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

ThemeData daftarTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: daftarOrange,
    brightness: brightness,
    primary: dark ? daftarAmber : daftarDeepOrange,
    secondary: daftarTeal,
    tertiary: daftarCoral,
  );
  final cardColor = dark
      ? const Color(0xFF2A1E16).withValues(alpha: 0.92)
      : Colors.white.withValues(alpha: 0.88);
  final outline = dark
      ? Colors.white.withValues(alpha: 0.12)
      : daftarOrange.withValues(alpha: 0.16);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor:
        dark ? const Color(0xFF17110D) : const Color(0xFFFFF6EA),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
      iconTheme: IconThemeData(color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 2,
      shadowColor: daftarDeepOrange.withValues(alpha: dark ? 0.20 : 0.12),
      surfaceTintColor: Colors.transparent,
      color: cardColor,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: outline),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: daftarDeepOrange,
        foregroundColor: Colors.white,
        elevation: 2,
        shadowColor: daftarDeepOrange.withValues(alpha: 0.35),
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? daftarAmber : daftarDeepOrange,
        side: BorderSide(
          color: daftarOrange.withValues(alpha: dark ? 0.55 : 0.45),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? daftarAmber : daftarDeepOrange,
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: daftarOrange, width: 1.6),
      ),
      filled: true,
      fillColor: dark
          ? const Color(0xFF33251B).withValues(alpha: 0.92)
          : Colors.white.withValues(alpha: 0.82),
    ),
    searchBarTheme: SearchBarThemeData(
      elevation: const WidgetStatePropertyAll(1),
      shadowColor:
          WidgetStatePropertyAll(daftarDeepOrange.withValues(alpha: 0.14)),
      backgroundColor: WidgetStatePropertyAll(
        dark
            ? const Color(0xFF2E2118).withValues(alpha: 0.94)
            : Colors.white.withValues(alpha: 0.90),
      ),
      side: WidgetStatePropertyAll(BorderSide(color: outline)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: cardColor,
      selectedColor: daftarOrange.withValues(alpha: dark ? 0.32 : 0.20),
      checkmarkColor: dark ? daftarAmber : daftarDeepOrange,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      side: BorderSide(color: outline),
      labelStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.white
            : scheme.onSurfaceVariant,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? daftarOrange
            : scheme.surfaceContainerHighest,
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: dark ? daftarAmber : daftarDeepOrange,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dividerTheme: DividerThemeData(color: outline, thickness: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? const Color(0xFF2A1E16) : const Color(0xFFFFFBF4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? const Color(0xFF2A1E16) : const Color(0xFFFFFBF4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF3A281B) : daftarInk,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: dark ? const Color(0xFF1D1712) : const Color(0xFFFFFBF5),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(32)),
      ),
    ),
  );
}
