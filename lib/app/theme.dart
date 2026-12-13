import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الألوان الأصلية للتطبيق: برتقالي دافئ كما كانت قبل v0.4.0.
const daftarOrange = Color(0xFFF57C00);
const daftarDeepOrange = Color(0xFFE65100);
const daftarAmber = Color(0xFFFFB74D);
const daftarCoral = Color(0xFFFF7043);
const daftarTeal = Color(0xFF00897B);
const daftarInk = Color(0xFF2B1B12);

/// أحمر الديون وأخضر السداد بدرجات واضحة في الوضعين.
Color daftarDebtColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFFF8A80)
        : Colors.red.shade700;
Color daftarPaidColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF81C784)
        : Colors.green.shade700;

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
              ? const [Color(0xFFF57C00), Color(0xFFE65100)]
              : const [Color(0xFFF57C00), Color(0xFFE65100)],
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

/// الخلفية الدافئة الأصلية المتدرجة، بلا Blur ولا توهجات ثقيلة.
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
      child: child,
    );
  }
}

ThemeData daftarTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: daftarOrange,
    brightness: brightness,
    primary: dark ? const Color(0xFFFFB74D) : daftarDeepOrange,
    onPrimary: dark ? const Color(0xFF2B1B12) : Colors.white,
    secondary: daftarTeal,
    tertiary: daftarCoral,
    surface: dark ? const Color(0xFF2A1E16) : Colors.white,
    onSurface: dark ? const Color(0xFFFFF3E0) : daftarInk,
    onSurfaceVariant: dark ? const Color(0xFFD8C3B0) : const Color(0xFF6D4C41),
  );
  // أسطح زجاجية شفافة فوق التدرج الدافئ، بحدود مضيئة ونص واضح.
  final cardColor = dark
      ? const Color(0xFF2A1E16).withValues(alpha: 0.68)
      : Colors.white.withValues(alpha: 0.72);
  final outline = dark
      ? Colors.white.withValues(alpha: 0.24)
      : const Color(0xFFFFCC80).withValues(alpha: 0.85);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    textTheme: TextTheme(
      displaySmall: TextStyle(color: scheme.onSurface),
      headlineSmall: TextStyle(color: scheme.onSurface),
      titleLarge: TextStyle(color: scheme.onSurface),
      titleMedium: TextStyle(color: scheme.onSurface),
      titleSmall: TextStyle(color: scheme.onSurface),
      bodyLarge: TextStyle(color: scheme.onSurface),
      bodyMedium: TextStyle(color: scheme.onSurface),
      bodySmall: TextStyle(color: scheme.onSurfaceVariant),
      labelLarge: TextStyle(color: scheme.onSurface),
      labelMedium: TextStyle(color: scheme.onSurface),
      labelSmall: TextStyle(color: scheme.onSurfaceVariant),
    ),
    iconTheme: IconThemeData(color: scheme.onSurface),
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
        backgroundColor: daftarDeepOrange,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? const Color(0xFFFFB74D) : daftarDeepOrange,
        side: BorderSide(color: outline, width: 1.2),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? const Color(0xFFFFB74D) : daftarDeepOrange,
        minimumSize: const Size(48, 44),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor:
            dark ? const Color(0xFF4A2C17) : const Color(0xFFFFE0B2),
        selectedForegroundColor:
            dark ? const Color(0xFFFFF3E0) : daftarDeepOrange,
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
            color: dark ? const Color(0xFFFFB74D) : daftarOrange, width: 1.6),
      ),
      filled: true,
      fillColor: dark
          ? const Color(0xFF33251B).withValues(alpha: 0.72)
          : Colors.white.withValues(alpha: 0.78),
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
      selectedColor: dark ? const Color(0xFF4A2C17) : const Color(0xFFFFE0B2),
      checkmarkColor: dark ? const Color(0xFFFFB74D) : daftarDeepOrange,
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
            ? (dark ? const Color(0xFFF57C00) : daftarOrange)
            : scheme.surfaceContainerHighest,
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: dark ? const Color(0xFFFFB74D) : daftarDeepOrange,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      minVerticalPadding: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: dark
          ? const Color(0xFF2A1E16).withValues(alpha: 0.92)
          : Colors.white.withValues(alpha: 0.94),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark
          ? const Color(0xFF2A1E16).withValues(alpha: 0.94)
          : Colors.white.withValues(alpha: 0.95),
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF3A281B) : daftarInk,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: dark
          ? const Color(0xFF241A12).withValues(alpha: 0.88)
          : const Color(0xFFFFFBF5).withValues(alpha: 0.90),
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(28)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark
          ? const Color(0xFF33251B).withValues(alpha: 0.94)
          : Colors.white.withValues(alpha: 0.95),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
