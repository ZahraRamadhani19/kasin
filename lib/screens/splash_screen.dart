import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/money_art.dart';

/// Layar pembuka bertema uang: hujan koin & uang kertas di latar, dompet muncul
/// lalu "menangkap" tiga koin yang jatuh, huruf KASIN muncul satu per satu,
/// dan bilah loading dengan koin yang menggelinding. [onDone] dipanggil setelah
/// animasi selesai dan [ready] bernilai true.
class SplashScreen extends StatefulWidget {
  final bool ready;
  final VoidCallback onDone;
  const SplashScreen({super.key, required this.ready, required this.onDone});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  static const _plum = Color(0xFF3B0A2A);
  static const _messages = ['Menghitung uang kas...', 'Merapikan catatan...', 'Mengecek tagihan...', 'Siap!'];
  static const _coinX = [-24.0, 4.0, 26.0];

  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 2900))..forward();
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  Timer? _msgTimer;
  int _msg = 0;
  bool _introDone = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        _introDone = true;
        _maybeFinish();
      }
    });
    _msgTimer = Timer.periodic(const Duration(milliseconds: 750), (_) {
      if (mounted && _msg < _messages.length - 1) setState(() => _msg++);
    });
  }

  @override
  void didUpdateWidget(covariant SplashScreen old) {
    super.didUpdateWidget(old);
    _maybeFinish();
  }

  void _maybeFinish() {
    if (_finished || !_introDone || !widget.ready) return;
    _finished = true;
    // jangan panggil onDone saat layar sedang dibangun; tunggu frame selesai
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _msgTimer?.cancel();
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  double _seg(double v, double a, double b, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((v - a) / (b - a)).clamp(0.0, 1.0).toDouble());

  @override
  Widget build(BuildContext context) {
    const letters = ['K', 'A', 'S', 'I', 'N'];
    return Scaffold(
      body: AnimatedBuilder(
        animation: Listenable.merge([_intro, _loop]),
        builder: (context, _) {
          final v = _intro.value;
          final t = _loop.value * 2 * pi;

          // dompet muncul memantul, lalu "terpantul" tiap kali koin masuk
          var bump = 0.0;
          for (var i = 0; i < 3; i++) {
            final land = 0.30 + i * 0.13 + 0.15;
            final d = (v - land).abs();
            if (d < 0.05) bump += (1 - d / 0.05) * 0.12;
          }
          final walletScale = _seg(v, 0, 0.28, Curves.elasticOut) * (1 + bump);
          final progress = widget.ready ? v : min(v, 0.9);

          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: const [Color(0xFFE23C7E), kRose, _plum],
                stops: const [0, 0.45, 1],
                begin: Alignment(-1 + 0.4 * sin(t), -1),
                end: Alignment(1, 1 + 0.4 * cos(t)),
              ),
            ),
            child: Stack(fit: StackFit.expand, children: [
              const MoneyRain(opacity: 0.5, count: 18),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                        width: 240,
                        height: 250,
                        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                          // cahaya berdenyut di belakang dompet
                          Transform.scale(
                            scale: 1 + 0.08 * sin(t * 2),
                            child: Container(
                              width: 210,
                              height: 210,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(colors: [Colors.white.withAlpha(70), Colors.white.withAlpha(0)]),
                              ),
                            ),
                          ),
                          // tiga koin jatuh ke dalam dompet
                          for (var i = 0; i < 3; i++)
                            Builder(builder: (context) {
                              final a = 0.30 + i * 0.13;
                              final f = _seg(v, a, a + 0.15, Curves.easeInQuad);
                              final visible = v > a && v < a + 0.15;
                              return Opacity(
                                opacity: visible ? 1 : 0,
                                child: Transform.translate(
                                  offset: Offset(_coinX[i], -190 + 170 * f),
                                  child: Transform.rotate(angle: f * 4 * pi, child: const Coin(size: 42)),
                                ),
                              );
                            }),
                          // dompet
                          Transform.translate(
                            offset: Offset(0, 4 * sin(t * 2)),
                            child: Transform.scale(
                              scale: walletScale,
                              child: Container(
                                width: 112,
                                height: 112,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(34),
                                  boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 34, offset: Offset(0, 16))],
                                ),
                                child: const Icon(Icons.account_balance_wallet_rounded, color: kRose, size: 62),
                              ),
                            ),
                          ),
                          // "+Rp" yang muncul setiap koin masuk
                          for (var i = 0; i < 3; i++)
                            Builder(builder: (context) {
                              final a = 0.45 + i * 0.13;
                              final f = _seg(v, a, a + 0.14);
                              return Opacity(
                                opacity: (f > 0 && f < 1) ? (1 - f) : 0,
                                child: Transform.translate(
                                  offset: Offset(60 + i * 6.0, -40 - 40 * f),
                                  child: const Text('+Rp',
                                      style: TextStyle(color: Color(0xFFFFE89A), fontSize: 18, fontWeight: FontWeight.w900)),
                                ),
                              );
                            }),
                        ]),
                      ),
                      const SizedBox(height: 10),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        for (var i = 0; i < letters.length; i++)
                          Builder(builder: (context) {
                            final f = _seg(v, 0.55 + i * 0.05, 0.72 + i * 0.05, Curves.easeOutBack);
                            return Opacity(
                              opacity: f.clamp(0.0, 1.0).toDouble(),
                              child: Transform.translate(
                                offset: Offset(0, 24 * (1 - f)),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 3),
                                  child: Text(letters[i],
                                      style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.w900, letterSpacing: 2)),
                                ),
                              ),
                            );
                          }),
                      ]),
                      const SizedBox(height: 4),
                      Opacity(
                        opacity: _seg(v, 0.8, 1),
                        child: Text('Kas bareng, catatan terang.',
                            style: TextStyle(color: Colors.white.withAlpha(225), fontSize: 15, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(height: 36),
                      _CoinProgress(value: progress),
                      const SizedBox(height: 12),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Text(_messages[_msg],
                            key: ValueKey(_msg),
                            style: TextStyle(color: Colors.white.withAlpha(210), fontSize: 13, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                  ),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// Bilah loading: isian emas dengan koin yang menggelinding di ujungnya.
class _CoinProgress extends StatelessWidget {
  final double value;
  const _CoinProgress({required this.value});

  @override
  Widget build(BuildContext context) {
    const w = 220.0, coin = 28.0;
    final v = value.clamp(0.0, 1.0).toDouble();
    return SizedBox(
      width: w + coin,
      height: coin,
      child: Stack(alignment: Alignment.centerLeft, children: [
        Positioned(
          left: coin / 2,
          right: coin / 2,
          child: Container(
            height: 10,
            decoration: BoxDecoration(color: Colors.white.withAlpha(55), borderRadius: BorderRadius.circular(10)),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: v,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: const LinearGradient(colors: [Color(0xFFFFE89A), Color(0xFFF5B301)]),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: v * w,
          child: Transform.rotate(angle: v * 6 * pi, child: const Coin(size: coin)),
        ),
      ]),
    );
  }
}
