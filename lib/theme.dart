import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'models/models.dart';

// Warna status: dipakai di kedua tema.
const kGood = Color(0xFF16A34A);
const kWarn = Color(0xFFD97706);
const kBad = Color(0xFFE11D48);
const kInfo = Color(0xFF4F46E5);

/// Warna kas yang bisa dipilih.
const fundPalette = <int>[
  0xFFD61F69, 0xFFDB2777, 0xFFE11D48, 0xFFF97316, 0xFFD97706, 0xFFCA8A04, 0xFF16A34A, 0xFF059669, 0xFF0F766E,
  0xFF0891B2, 0xFF0284C7, 0xFF2563EB, 0xFF4F46E5, 0xFF6D28D9, 0xFF7C3AED, 0xFF8B5CF6, 0xFF334155,
];

Color fade(Color c, double opacity) => c.withAlpha((opacity * 255).round());

/// Palet aplikasi. Ambil lewat `context.pal`.
class Pal extends ThemeExtension<Pal> {
  final Color bg;
  final Color surface;
  final Color soft;
  final Color ink;
  final Color muted;
  final Color line;
  final Color primary;
  final Color onPrimary;
  final Color primaryText;
  final Color hero;
  final Color heroInk;
  final Color heroMuted;
  final Color heroTile;
  final bool dark;

  const Pal({
    required this.bg,
    required this.surface,
    required this.soft,
    required this.ink,
    required this.muted,
    required this.line,
    required this.primary,
    required this.onPrimary,
    required this.primaryText,
    required this.hero,
    required this.heroInk,
    required this.heroMuted,
    required this.heroTile,
    required this.dark,
  });

  static const rose = Pal(
    bg: Color(0xFFFFF4F7),
    surface: Color(0xFFFFFFFF),
    soft: Color(0xFFFFE1EC),
    ink: Color(0xFF2A0A1E),
    muted: Color(0xFF76566A),
    line: Color(0xFFF1D3DF),
    primary: Color(0xFFD61F69),
    onPrimary: Color(0xFFFFFFFF),
    primaryText: Color(0xFFB0144F),
    hero: Color(0xFF3B0A2A),
    heroInk: Color(0xFFFFFFFF),
    heroMuted: Color(0xFFF3C6DA),
    heroTile: Color(0x1FFFFFFF),
    dark: false,
  );

  static const midnight = Pal(
    bg: Color(0xFF0B1120),
    surface: Color(0xFF151D30),
    soft: Color(0xFF3A1430),
    ink: Color(0xFFF1F5F9),
    muted: Color(0xFF9AA8BC),
    line: Color(0xFF26324A),
    primary: Color(0xFFF0508F),
    onPrimary: Color(0xFF2A0A1E),
    primaryText: Color(0xFFFF7EB0),
    hero: Color(0xFF3B0A2A),
    heroInk: Color(0xFFFFFFFF),
    heroMuted: Color(0xFFF3C6DA),
    heroTile: Color(0x1FFFFFFF),
    dark: true,
  );

  Color tint(Color c) => fade(c, dark ? 0.22 : 0.12);

  @override
  Pal copyWith() => this;

  @override
  Pal lerp(covariant ThemeExtension<Pal>? other, double t) {
    if (other is! Pal) return this;
    return t < 0.5 ? this : other;
  }
}

extension PalContext on BuildContext {
  Pal get pal => Theme.of(this).extension<Pal>() ?? Pal.rose;
}

ThemeData buildTheme({required bool dark}) {
  final p = dark ? Pal.midnight : Pal.rose;
  final brightness = dark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.primary,
    brightness: brightness,
    primary: p.primary,
    onPrimary: p.onPrimary,
    surface: p.bg,
    onSurface: p.ink,
  );
  final base = ThemeData(brightness: brightness, colorScheme: scheme);
  final font = GoogleFonts.plusJakartaSans().fontFamily;
  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: font,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    dividerColor: p.line,
    textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(bodyColor: p.ink, displayColor: p.ink),
    extensions: <ThemeExtension<dynamic>>[p],
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(64, 48),
        side: BorderSide(color: p.line, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: p.primaryText)),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.soft,
      surfaceTintColor: Colors.transparent,
      height: 72,
    ),
  );
}

Color billColor(BillStatus s) => switch (s) {
      BillStatus.paid => kGood,
      BillStatus.pending => kWarn,
      BillStatus.overdue => kBad,
      BillStatus.unpaid => const Color(0xFF8B7A86),
      BillStatus.waived => const Color(0xFF94A3B8),
    };

Color reqColor(ReqStatus s) => switch (s) {
      ReqStatus.pending => kWarn,
      ReqStatus.approved => kGood,
      ReqStatus.rejected => kBad,
      ReqStatus.expired => const Color(0xFF8B7A86),
    };

Color roleColor(Role r) => switch (r) {
      Role.owner => const Color(0xFF7C3AED),
      Role.treasurer => const Color(0xFFD61F69),
      Role.approver => const Color(0xFF2563EB),
      Role.member => const Color(0xFF8B7A86),
    };
