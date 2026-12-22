import 'package:flutter/material.dart';

/// Yastı 2D üslub: kölgə və qradiyent yoxdur, formalar bütöv rənglə ayrılır.
class Pal {
  const Pal({
    required this.dark,
    required this.bg,
    required this.card,
    required this.ink,
    required this.muted,
    required this.line,
    required this.blue,
    required this.blueSoft,
    required this.leaf,
    required this.leafSoft,
    required this.coral,
    required this.coralSoft,
    required this.sunSoft,
  });
  final bool dark;
  final Color bg, card, ink, muted, line, blue, blueSoft, leaf, leafSoft, coral, coralSoft, sunSoft;

  static const sun = Color(0xFFFFC72C);
  static const night = Color(0xFF1B2547);

  static const light = Pal(
    dark: false,
    bg: Color(0xFFEAF4FB),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF1B2547),
    muted: Color(0xFF55607F),
    line: Color(0xFFD3E2EE),
    blue: Color(0xFF2F5BEA),
    blueSoft: Color(0xFFDCE6FF),
    leaf: Color(0xFF14804D),
    leafSoft: Color(0xFFD3F2E0),
    coral: Color(0xFFC93F1E),
    coralSoft: Color(0xFFFFE0D8),
    sunSoft: Color(0xFFFFEDB8),
  );
  static const darkPal = Pal(
    dark: true,
    bg: Color(0xFF0F1833),
    card: Color(0xFF1B2749),
    ink: Color(0xFFF1F5FF),
    muted: Color(0xFFA9B5D6),
    line: Color(0xFF31406B),
    blue: Color(0xFF8AA6FF),
    blueSoft: Color(0xFF2A3A6E),
    leaf: Color(0xFF5CD69B),
    leafSoft: Color(0xFF1C4A3B),
    coral: Color(0xFFFF9A82),
    coralSoft: Color(0xFF55302F),
    sunSoft: Color(0xFF4D4224),
  );

  static Pal of(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? darkPal : light;

  /// Mavi düymənin üstündəki yazı
  Color get onBlue => dark ? const Color(0xFF0F1833) : Colors.white;
}

const accountColors = [Color(0xFF2F5BEA), Color(0xFF14804D), Color(0xFFC93F1E), Color(0xFFB02A6B), Color(0xFF6A45C9)];

ThemeData buildTheme(Pal p) {
  final base = ThemeData(brightness: p.dark ? Brightness.dark : Brightness.light, fontFamily: 'Nunito', useMaterial3: true);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  const btnText = TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w700, fontSize: 16);
  return base.copyWith(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2F5BEA), brightness: base.brightness).copyWith(
      primary: p.blue,
      onPrimary: p.onBlue,
      surface: p.card,
      onSurface: p.ink,
      onSurfaceVariant: p.muted,
      outline: p.line,
      error: p.coral,
    ),
    scaffoldBackgroundColor: p.bg,
    splashFactory: InkRipple.splashFactory,
    textTheme: base.textTheme.apply(fontFamily: 'Nunito', bodyColor: p.ink, displayColor: p.ink),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(backgroundColor: p.blue, foregroundColor: p.onBlue, shape: shape, elevation: 0, minimumSize: const Size(48, 52), textStyle: btnText),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: p.blue, shape: shape, minimumSize: const Size(48, 48), textStyle: btnText)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.bg,
      hintStyle: TextStyle(color: p.muted, fontWeight: FontWeight.w500),
      labelStyle: TextStyle(color: p.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.blue, width: 2)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: p.card, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: p.dark ? const Color(0xFFF1F5FF) : Pal.night,
      contentTextStyle: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w700, color: p.dark ? Pal.night : Colors.white),
      shape: shape,
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? const Color(0xFF2F9E6B) : (p.dark ? const Color(0xFF4A5A88) : const Color(0xFFA9B8CC))),
    ),
  );
}
