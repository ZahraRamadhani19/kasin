import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../utils/format.dart';

/// Muncul dengan memudar dan naik sedikit. [index] memberi jeda bertahap.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  final double dy;
  const FadeSlideIn({super.key, required this.child, this.index = 0, this.dy = 0.08});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: 60 * widget.index.clamp(0, 12)), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: Offset(0, widget.dy), end: Offset.zero).animate(curve),
        child: widget.child,
      ),
    );
  }
}

/// Angka rupiah yang berjalan naik ke nilainya.
class AnimatedMoney extends StatelessWidget {
  final int value;
  final TextStyle? style;
  const AnimatedMoney(this.value, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(rp(v.round()), style: style, maxLines: 1),
    );
  }
}

/// Mengecil sedikit saat ditekan. Tidak mengganggu tap di dalamnya.
class PressScale extends StatefulWidget {
  final Widget child;
  const PressScale({super.key, required this.child});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Berdenyut pelan terus-menerus (misalnya ikon api streak).
class Pulse extends StatefulWidget {
  final Widget child;
  final double scale;
  const Pulse({super.key, required this.child, this.scale = 1.12});

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween<double>(begin: 1, end: widget.scale).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

/// Mengambang naik-turun pelan.
class Bob extends StatefulWidget {
  final Widget child;
  final double distance;
  final Duration period;
  final double phase;
  const Bob({super.key, required this.child, this.distance = 6, this.period = const Duration(seconds: 3), this.phase = 0});

  @override
  State<Bob> createState() => _BobState();
}

class _BobState extends State<Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, sin((_c.value + widget.phase) * 2 * pi) * widget.distance),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Geser warna (hue) supaya gradasi terlihat hidup.
Color shiftHue(Color c, double degrees, {double lighten = 0}) {
  final h = HSLColor.fromColor(c);
  return h
      .withHue((h.hue + degrees) % 360)
      .withLightness((h.lightness + lighten).clamp(0.0, 1.0))
      .toColor();
}

/// Bergoyang seperti melambai, lalu diam sebentar, berulang.
class Wiggle extends StatefulWidget {
  final Widget child;
  const Wiggle({super.key, required this.child});

  @override
  State<Wiggle> createState() => _WiggleState();
}

class _WiggleState extends State<Wiggle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final v = _c.value;
        final angle = v < 0.5 ? sin(v * 2 * pi * 3) * 0.35 : 0.0;
        return Transform.rotate(angle: angle, alignment: Alignment.bottomRight, child: child);
      },
      child: widget.child,
    );
  }
}
