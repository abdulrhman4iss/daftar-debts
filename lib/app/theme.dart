import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// هوية عامة هادئة لجميع الأنشطة التجارية:
/// أخضر مزرقّ موثوق + رمادي مزرقّ محايد، بلا ألوان صارخة.
/// أسماء الثوابت القديمة باقية حتى لا تتغير بقية الملفات.
const daftarOrange = Color(0xFF14919B); // الأساسي
const daftarDeepOrange = Color(0xFF0B6E75); // الأساسي الداكن
const daftarAmber = Color(0xFF7FC8BC); // لمسة فاتحة
const daftarCoral = Color(0xFF5B8DB8); // ثانوي هادئ
const daftarTeal = Color(0xFF2E7D6B);
const daftarInk = Color(0xFF16323A);

/// مسافات موحدة في كل الصفحات.
abstract final class DaftarSpacing {
  static const page = 16.0;
  static const section = 24.0;
  static const cardGap = 12.0;
  static const fieldGap = 14.0;
  static const buttonGap = 10.0;
}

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

/// شعار عام داخل التطبيق: دفتر حسابات وعملاء، مناسب لأي نشاط تجاري.
/// (أيقونة المشغّل assets/logo.png تبقى كما هي في خط البناء.)
class DaftarLogo extends StatelessWidget {
  const DaftarLogo({super.key, this.size = 58});

  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: dark
              ? const [Color(0xFF1B7F86), Color(0xFF0E4A52)]
              : const [Color(0xFF14919B), Color(0xFF0B6E75)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.menu_book_rounded,
              color: Colors.white, size: size * 0.52),
          PositionedDirectional(
            end: size * 0.14,
            bottom: size * 0.14,
            child: Container(
              padding: EdgeInsets.all(size * 0.07),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.people_rounded,
                  color: daftarDeepOrange, size: size * 0.24),
            ),
          ),
        ],
      ),
    );
  }
}

/// خلفية هادئة متدرجة بلا Blur ولا توهجات ثقيلة — خفيفة وسلسة.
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
              ? const [Color(0xFF122127), Color(0xFF0D171C)]
              : const [Color(0xFFEAF3F2), Color(0xFFF7FAF9)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: child,
    );
  }
}

ThemeData daftarTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: daftarOrange,
    brightness: brightness,
    primary: dark ? const Color(0xFF63C7C2) : daftarDeepOrange,
    onPrimary: dark ? const Color(0xFF06333A) : Colors.white,
    secondary: dark ? const Color(0xFF9DB8CC) : daftarCoral,
    tertiary: dark ? daftarAmber : daftarTeal,
    surface: dark ? const Color(0xFF18262D) : Colors.white,
    onSurface: dark ? const Color(0xFFE8F1F2) : daftarInk,
    onSurfaceVariant: dark ? const Color(0xFFB7C9CD) : const Color(0xFF4C646B),
  );
  final cardColor = dark ? const Color(0xFF18262D) : Colors.white;
  final outline = dark
      ? Colors.white.withValues(alpha: 0.12)
      : const Color(0xFFD5E3E1);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor:
        dark ? const Color(0xFF0D171C) : const Color(0xFFF2F7F6),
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
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      color: cardColor,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: outline),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: dark ? const Color(0xFF63C7C2) : daftarDeepOrange,
        foregroundColor: dark ? const Color(0xFF06333A) : Colors.white,
        elevation: 0,
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? const Color(0xFF63C7C2) : daftarDeepOrange,
        side: BorderSide(color: outline, width: 1.2),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? const Color(0xFF63C7C2) : daftarDeepOrange,
        minimumSize: const Size(48, 44),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor:
            dark ? const Color(0xFF1E4A52) : const Color(0xFFD9ECEA),
        selectedForegroundColor:
            dark ? const Color(0xFFE8F1F2) : daftarDeepOrange,
        foregroundColor: scheme.onSurfaceVariant,
        side: BorderSide(color: outline),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
            color: dark ? const Color(0xFF63C7C2) : daftarOrange, width: 1.6),
      ),
      filled: true,
      fillColor: dark ? const Color(0xFF1D2E36) : Colors.white,
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      hintStyle: TextStyle(color: scheme.onSurfaceVariant),
    ),
    searchBarTheme: SearchBarThemeData(
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(cardColor),
      side: WidgetStatePropertyAll(BorderSide(color: outline)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14, vertical: 4)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: cardColor,
      selectedColor: dark ? const Color(0xFF1E4A52) : const Color(0xFFD9ECEA),
      checkmarkColor: dark ? const Color(0xFF63C7C2) : daftarDeepOrange,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      side: BorderSide(color: outline),
      labelStyle: TextStyle(
          fontWeight: FontWeight.w700, color: scheme.onSurface),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.white
            : scheme.onSurfaceVariant,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? (dark ? const Color(0xFF1B7F86) : daftarOrange)
            : scheme.surfaceContainerHighest,
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: dark ? const Color(0xFF63C7C2) : daftarDeepOrange,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      minVerticalPadding: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? const Color(0xFF18262D) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? const Color(0xFF18262D) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF24404A) : daftarInk,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: dark ? const Color(0xFF122127) : const Color(0xFFF7FAF9),
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(28)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? const Color(0xFF1D2E36) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
