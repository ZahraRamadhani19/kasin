import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'motion.dart';

const kRose = Color(0xFFD61F69);

/// Koin emas bertulisan "Rp".
class Coin extends StatelessWidget {
  final double size;
  const Coin({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFFFFE89A), Color(0xFFF5B301), Color(0xFFC98A00)],
          stops: [0, 0.62, 1],
        ),
        boxShadow: [BoxShadow(color: const Color(0x55000000), blurRadius: size * 0.3, offset: Offset(0, size * 0.12))],
      ),
      child: Container(
        margin: EdgeInsets.all(size * 0.1),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withAlpha(120), width: max(1.5, size * 0.05)),
        ),
        child: Text('Rp',
            style: TextStyle(color: const Color(0xFF8A5A00), fontWeight: FontWeight.w900, fontSize: size * 0.3, height: 1)),
      ),
    );
  }
}

/// Uang kertas hijau.
class Banknote extends StatelessWidget {
  final double width;
  const Banknote({super.key, this.width = 80});

  @override
  Widget build(BuildContext context) {
    final h = width * 0.5;
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.08),
        gradient: const LinearGradient(colors: [Color(0xFF4ADE80), Color(0xFF059669)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: [BoxShadow(color: const Color(0x44000000), blurRadius: width * 0.15, offset: Offset(0, width * 0.06))],
      ),
      child: Container(
        margin: EdgeInsets.all(width * 0.05),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(width * 0.05),
          border: Border.all(color: Colors.white.withAlpha(110), width: max(1.2, width * 0.02)),
        ),
        alignment: Alignment.center,
        child: Container(
          width: h * 0.5,
          height: h * 0.5,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withAlpha(70)),
          child: Text('Rp', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: h * 0.2, height: 1)),
        ),
      ),
    );
  }
}

/// Hujan koin dan uang kertas yang terus jatuh (untuk latar).
class MoneyRain extends StatefulWidget {
  final double opacity;
  final int count;
  const MoneyRain({super.key, this.opacity = 0.35, this.count = 16});

  @override
  State<MoneyRain> createState() => _MoneyRainState();
}

class _Drop {
  final double x, phase, size, base;
  final int speed, spin;
  final bool note;
  _Drop(this.x, this.phase, this.size, this.base, this.speed, this.spin, this.note);
}

class _MoneyRainState extends State<MoneyRain> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
  late final List<_Drop> _drops;

  @override
  void initState() {
    super.initState();
    final r = Random(7);
    _drops = List.generate(widget.count, (i) {
      final note = r.nextDouble() < 0.35;
      return _Drop(
        (i + r.nextDouble()) / widget.count,
        r.nextDouble(),
        note ? 54 + r.nextDouble() * 26 : 22 + r.nextDouble() * 20,
        r.nextDouble() * pi,
        1 + r.nextInt(2),
        r.nextBool() ? 1 : -1,
        note,
      );
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: widget.opacity,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth, h = c.maxHeight;
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final v = _c.value;
              return Stack(clipBehavior: Clip.hardEdge, children: [
                for (final d in _drops)
                  Positioned(
                    left: d.x * w - d.size / 2,
                    top: ((v * d.speed + d.phase) % 1) * (h + 160) - 100,
                    child: Transform.rotate(
                      angle: d.base + d.spin * v * 2 * pi,
                      child: d.note ? Banknote(width: d.size) : Coin(size: d.size),
                    ),
                  ),
              ]);
            },
          );
        }),
      ),
    );
  }
}

/// Ilustrasi dompet dikelilingi koin dan uang kertas yang melayang.
class MoneyArt extends StatelessWidget {
  final double height;
  final bool onDark;
  const MoneyArt({super.key, this.height = 220, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final h = height;
    final tile = h * 0.46;
    Widget float(Alignment a, Widget child, {double phase = 0, double angle = 0, double dist = 6}) => Align(
          alignment: a,
          child: Bob(distance: dist, phase: phase, child: Transform.rotate(angle: angle, child: child)),
        );
    return SizedBox(
      height: h,
      child: Stack(fit: StackFit.expand, children: [
        Center(
          child: Pulse(
            child: Container(
              width: h * 0.82,
              height: h * 0.82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  (onDark ? Colors.white : kRose).withAlpha(onDark ? 60 : 40),
                  (onDark ? Colors.white : kRose).withAlpha(0),
                ]),
              ),
            ),
          ),
        ),
        float(const Alignment(-0.82, -0.62), Banknote(width: h * 0.42), phase: 0.1, angle: -0.32),
        float(const Alignment(0.86, 0.5), Banknote(width: h * 0.36), phase: 0.55, angle: 0.28),
        float(const Alignment(0.78, -0.82), Coin(size: h * 0.2), phase: 0.3, dist: 8),
        float(const Alignment(-0.6, 0.82), Coin(size: h * 0.17), phase: 0.7, dist: 7),
        float(const Alignment(0.3, -1), Coin(size: h * 0.12), phase: 0.85, dist: 5),
        float(const Alignment(-0.95, 0.2), Coin(size: h * 0.11), phase: 0.45, dist: 5),
        float(const Alignment(0.55, 0.95), Icon(Icons.auto_awesome_rounded, size: h * 0.1, color: const Color(0xFFF5B301)), phase: 0.2),
        float(const Alignment(-0.3, -0.92), Icon(Icons.auto_awesome_rounded, size: h * 0.08, color: onDark ? Colors.white : kRose), phase: 0.6),
        Center(
          child: Bob(
            distance: 4,
            child: Container(
              width: tile,
              height: tile,
              decoration: BoxDecoration(
                color: onDark ? Colors.white : kRose,
                borderRadius: BorderRadius.circular(tile * 0.3),
                boxShadow: [BoxShadow(color: const Color(0x55000000), blurRadius: 26, offset: const Offset(0, 14), spreadRadius: -8)],
              ),
              child: Icon(Icons.account_balance_wallet_rounded, size: tile * 0.56, color: onDark ? kRose : Colors.white),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Hujan konfeti + koin, dipakai di layar perayaan.
class ConfettiRain extends StatefulWidget {
  final List<Color> colors;
  const ConfettiRain({super.key, required this.colors});

  @override
  State<ConfettiRain> createState() => _ConfettiRainState();
}

class _ConfettiRainState extends State<ConfettiRain> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_c.value, widget.colors)),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final List<Color> colors;
  _ConfettiPainter(this.t, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(11);
    final paint = Paint();
    for (var i = 0; i < 90; i++) {
      final x = r.nextDouble() * size.width + sin(t * 2 * pi + i) * 18;
      final speed = 1 + r.nextInt(2);
      final y = ((t * speed + r.nextDouble()) % 1) * (size.height + 40) - 20;
      final w = 6 + r.nextDouble() * 6;
      final coin = i % 9 == 0;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 2 * pi * (r.nextBool() ? 1 : -1) * speed + i);
      if (coin) {
        paint.color = const Color(0xFFF5B301);
        canvas.drawCircle(Offset.zero, 7, paint);
        paint.color = const Color(0xFFFFE89A);
        canvas.drawCircle(const Offset(-2, -2), 3, paint);
      } else {
        paint.color = colors[i % colors.length];
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: w * 0.5), const Radius.circular(2)), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

/// Dialog perayaan layar penuh: konfeti, ikon berdenyut, judul, isi bebas.
Future<void> showCelebration(
  BuildContext context, {
  required Color color,
  required IconData icon,
  required String title,
  String? subtitle,
  Widget? extra,
  String button = 'Lanjut',
}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierLabel: title,
    barrierColor: Colors.black.withAlpha(150),
    transitionDuration: const Duration(milliseconds: 550),
    pageBuilder: (ctx, a, b) => Stack(children: [
      Positioned.fill(child: ConfettiRain(colors: [color, const Color(0xFFF97316), const Color(0xFF6D28D9), const Color(0xFF16A34A), const Color(0xFF0284C7), Colors.white])),
      Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Material(
              color: Theme.of(ctx).colorScheme.surface,
              borderRadius: BorderRadius.circular(30),
              clipBehavior: Clip.antiAlias,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 26),
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [color, shiftHue(color, 35, lighten: 0.05)])),
                  child: Center(
                    child: Pulse(
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 20, offset: Offset(0, 10))],
                        ),
                        child: Icon(icon, color: color, size: 44),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(ctx).hintColor, height: 1.4)),
                    ],
                    if (extra != null) ...[const SizedBox(height: 16), extra],
                    const SizedBox(height: 20),
                    PressScale(
                      child: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: color, foregroundColor: Colors.white),
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(button, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    ]),
    transitionBuilder: (ctx, a, b, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: child),
    ),
  );
}

/// Kartu formulir bergaya: garis gradasi di atas, bayangan lembut, koin di pojok.
class AuthCard extends StatelessWidget {
  final Widget child;
  const AuthCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final surface = context.pal.surface;
    return Stack(clipBehavior: Clip.none, children: [
      Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: kRose.withAlpha(30)),
          boxShadow: [BoxShadow(color: kRose.withAlpha(46), blurRadius: 40, offset: const Offset(0, 22), spreadRadius: -14)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              height: 6,
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [kRose, Color(0xFFF97316), Color(0xFFF5B301), Color(0xFF6D28D9)])),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(24, 22, 24, 24), child: child),
          ]),
        ),
      ),
      const Positioned(right: -14, top: -18, child: Bob(distance: 5, child: Coin(size: 40))),
      const Positioned(left: -14, bottom: 46, child: Bob(distance: 6, phase: 0.5, child: Coin(size: 26))),
    ]);
  }
}

/// Lencana kecil "kenapa KASIN" di bawah formulir.
class TrustChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const TrustChip(this.icon, this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    final surface = context.pal.surface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: surface.withAlpha(225),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(color: color.withAlpha(36), shape: BoxShape.circle),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 7),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
      ]),
    );
  }
}

/// Teks bergradasi pink → ungu.
class GradientText extends StatelessWidget {
  final String text;
  final TextStyle style;
  const GradientText(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(colors: [kRose, Color(0xFF6D28D9)]).createShader(r),
      child: Text(text, style: style.copyWith(color: Colors.white)),
    );
  }
}

/// Hiasan melayang (uang, koin, kilau) untuk latar halaman yang lapang.
class FloatingMoney extends StatelessWidget {
  const FloatingMoney({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Stack(children: [
        Positioned(top: 36, right: 36, child: Bob(distance: 8, child: _Tilt(0.3, Banknote(width: 92)))),
        Positioned(bottom: 70, left: 30, child: Bob(distance: 7, phase: 0.4, child: Coin(size: 48))),
        Positioned(top: 130, left: 34, child: Bob(distance: 9, phase: 0.7, child: Icon(Icons.auto_awesome_rounded, color: Color(0xFFF5B301), size: 28))),
        Positioned(bottom: 150, right: 44, child: Bob(distance: 6, phase: 0.2, child: Icon(Icons.auto_awesome_rounded, color: kRose, size: 22))),
        Positioned(bottom: 26, right: 120, child: Bob(distance: 5, phase: 0.9, child: _Tilt(-0.25, Banknote(width: 64)))),
        Positioned(top: 26, left: 140, child: Bob(distance: 5, phase: 0.6, child: Coin(size: 26))),
      ]),
    );
  }
}

class _Tilt extends StatelessWidget {
  final double angle;
  final Widget child;
  const _Tilt(this.angle, this.child);

  @override
  Widget build(BuildContext context) => Transform.rotate(angle: angle, child: child);
}
