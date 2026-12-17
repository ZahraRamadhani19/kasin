import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/google_auth.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/google_button_stub.dart' if (dart.library.js_interop) '../utils/google_button_web.dart';
import 'common.dart';
import 'motion.dart';

/// Tombol "Masuk dengan Google". Di web memakai tombol resmi dari Google,
/// di Android/iOS memakai tombol buatan aplikasi.
class GoogleLoginButton extends StatefulWidget {
  const GoogleLoginButton({super.key});

  @override
  State<GoogleLoginButton> createState() => _GoogleLoginButtonState();
}

class _GoogleLoginButtonState extends State<GoogleLoginButton> {
  final _g = GoogleAuth.instance;
  StreamSubscription<GoogleProfile>? _sub;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_g.configured) {
      _sub = _g.profiles.listen(_onProfile);
      _g.init().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _onProfile(GoogleProfile profile) {
    if (!mounted) return;
    final r = context.read<AppState>().loginWithGoogle(email: profile.email, name: profile.name);
    if (!r.ok) showResult(context, r);
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    final err = await _g.signIn();
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) toast(context, err);
  }

  void _howTo() {
    final p = context.pal;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: p.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Login Google belum diaktifkan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'Pemilik aplikasi perlu membuat Client ID gratis di Google Cloud Console, lalu menempelkannya di file lib/config.dart. '
              'Langkah lengkapnya ada di README bagian "Login dengan Google".\n\nSementara itu, kamu tetap bisa masuk dengan email dan kata sandi.',
              style: TextStyle(color: p.muted, height: 1.45),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Oke, paham')),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_g.configured) return _OwnButton(onTap: _howTo);
    if (_g.error != null && !_g.ready) return _OwnButton(onTap: () => toast(context, _g.error!));
    if (!_g.ready) {
      return const SizedBox(height: 52, child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))));
    }
    if (kIsWeb && !_g.canAuthenticate) {
      return SizedBox(height: 52, child: Center(child: googleWebButton()));
    }
    return _OwnButton(onTap: _busy ? null : _signIn, busy: _busy);
  }
}

class _OwnButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool busy;
  const _OwnButton({required this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PressScale(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          backgroundColor: p.surface,
          foregroundColor: p.ink,
        ),
        onPressed: onTap,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (busy)
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
          else
            const _GLogo(),
          const SizedBox(width: 12),
          const Flexible(
            child: Text('Masuk dengan Google', overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ),
        ]),
      ),
    );
  }
}

/// Huruf "G" berwarna-warni sederhana.
class _GLogo extends StatelessWidget {
  const _GLogo();

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const SweepGradient(
        colors: [Color(0xFFEA4335), Color(0xFFFBBC05), Color(0xFF34A853), Color(0xFF4285F4), Color(0xFFEA4335)],
        stops: [0.0, 0.25, 0.5, 0.75, 1.0],
      ).createShader(r),
      child: const Text('G', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1)),
    );
  }
}
