import 'package:flutter/material.dart';

import '../theme.dart';

/// Ukuran layar yang dipakai aplikasi.
/// - HP: < 720 px (dari HP 320 px sampai HP besar)
/// - Tablet: 720–1099 px (menu samping ringkas)
/// - Web/desktop: >= 1100 px (menu samping lengkap, isi dua kolom)
class Screen {
  static const tablet = 720.0;
  static const desktop = 1100.0;

  static double width(BuildContext context) => MediaQuery.sizeOf(context).width;
  static bool isPhone(BuildContext context) => width(context) < tablet;
  static bool isWide(BuildContext context) => width(context) >= tablet;
  static bool isDesktop(BuildContext context) => width(context) >= desktop;

  /// HP sangat sempit, misalnya 320–359 px.
  static bool isNarrow(BuildContext context) => width(context) < 360;
}

/// Membatasi lebar isi supaya tidak melebar di tablet dan browser.
class MaxWidth extends StatelessWidget {
  final double maxWidth;
  final Widget child;
  const MaxWidth({super.key, this.maxWidth = 760, required this.child});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
    );
  }
}

/// Halaman yang dibuka di atas menu utama. Di layar lebar halaman dibuat
/// seperti kartu di tengah layar, di HP tampil penuh seperti biasa.
class ResponsiveFrame extends StatelessWidget {
  final Widget child;
  const ResponsiveFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final w = Screen.width(context);
    if (w < Screen.tablet) return child;
    final p = context.pal;
    return ColoredBox(
      color: p.dark ? const Color(0xFF070B16) : const Color(0xFFF7E3EB),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 820),
          margin: EdgeInsets.symmetric(vertical: w >= Screen.desktop ? 24 : 0),
          decoration: BoxDecoration(
            color: p.bg,
            borderRadius: BorderRadius.circular(w >= Screen.desktop ? 28 : 0),
            boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 40, offset: Offset(0, 18))],
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
    );
  }
}

/// Pengganti MaterialPageRoute yang otomatis responsif.
/// Transisi halaman: masuk meluncur dari kanan sambil membesar dan memantul sedikit.
Route<T> pageRoute<T>(WidgetBuilder builder) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 560),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (context, a, b) => ResponsiveFrame(child: builder(context)),
      transitionsBuilder: (context, a, b, child) {
        final slide = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        final pop = CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);
        return FadeTransition(
          opacity: slide,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.22, 0.04), end: Offset.zero).animate(slide),
            child: ScaleTransition(scale: Tween<double>(begin: 0.88, end: 1).animate(pop), child: child),
          ),
        );
      },
    );
