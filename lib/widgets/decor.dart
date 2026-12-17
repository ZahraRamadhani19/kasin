import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'motion.dart';

/// Latar halaman dengan gumpalan warna lembut yang bergerak pelan.
class Backdrop extends StatefulWidget {
  final Widget child;
  const Backdrop({super.key, required this.child});

  @override
  State<Backdrop> createState() => _BackdropState();
}

class _BackdropState extends State<Backdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget blob(Color c, double size) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [fade(c, p.dark ? 0.22 : 0.20), fade(c, 0)]),
          ),
        );
    return Stack(children: [
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value * 2 * pi;
              return Stack(children: [
                Positioned(right: -120 + 40 * sin(t), top: -140 + 30 * cos(t), child: blob(p.primary, 420)),
                Positioned(left: -160 + 36 * cos(t), top: 140 + 40 * sin(t), child: blob(const Color(0xFF7C3AED), 380)),
                Positioned(right: -100 + 30 * cos(t * 2), bottom: -120 + 30 * sin(t), child: blob(const Color(0xFFF97316), 340)),
              ]);
            },
          ),
        ),
      ),
      widget.child,
    ]);
  }
}

class Promo {
  final String title;
  final String body;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback? onTap;
  const Promo({required this.title, required this.body, required this.icon, required this.colors, this.onTap});
}

/// Banner yang bergeser otomatis, seperti promo di aplikasi dompet digital.
class PromoCarousel extends StatefulWidget {
  final List<Promo> items;
  final double height;
  const PromoCarousel({super.key, required this.items, this.height = 128});

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  final _ctrl = PageController(viewportFraction: 0.92);
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_ctrl.hasClients || widget.items.length < 2) return;
      final next = (_page + 1) % widget.items.length;
      _ctrl.animateToPage(next, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(children: [
      SizedBox(
        height: widget.height,
        child: PageView.builder(
          controller: _ctrl,
          padEnds: false,
          itemCount: widget.items.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (context, i) {
            final it = widget.items[i];
            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: PressScale(
                child: GestureDetector(
                  onTap: it.onTap,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(colors: it.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(children: [
                      Positioned(
                        right: -18,
                        bottom: -22,
                        child: Bob(
                          distance: 5,
                          phase: i * 0.3,
                          child: Icon(it.icon, size: 110, color: Colors.white.withAlpha(46)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 90, 16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(it.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800, height: 1.2)),
                          const SizedBox(height: 4),
                          Text(it.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white.withAlpha(230), fontSize: 12.5, height: 1.3)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < widget.items.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _page ? 20 : 7,
            height: 7,
            decoration: BoxDecoration(color: i == _page ? p.primary : p.line, borderRadius: BorderRadius.circular(8)),
          ),
      ]),
    ]);
  }
}

/// Tombol aksi bulat berwarna dengan label, untuk baris aksi cepat.
class QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final int badge;
  const QuickAction({super.key, required this.icon, required this.label, required this.color, required this.onTap, this.badge = 0});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PressScale(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Badge(
              isLabelVisible: badge > 0,
              label: Text('$badge'),
              backgroundColor: p.primary,
              textColor: p.onPrimary,
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(colors: [color, shiftHue(color, 28, lighten: 0.06)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  boxShadow: [BoxShadow(color: fade(color, 0.35), blurRadius: 12, offset: const Offset(0, 6), spreadRadius: -4)],
                ),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
            ),
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}
