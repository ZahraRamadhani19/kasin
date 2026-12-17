import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/google_button.dart';
import '../widgets/money_art.dart';
import '../widgets/motion.dart';

class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(size * 0.3)),
        child: Icon(Icons.account_balance_wallet_rounded, color: p.onPrimary, size: size * 0.56),
      ),
      const SizedBox(width: 10),
      Text('KASIN', style: TextStyle(fontWeight: FontWeight.w800, fontSize: size * 0.53, letterSpacing: 2)),
    ]);
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;

  bool _busy = false;

  Future<void> _login() async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await context.read<AppState>().signIn(_email.text, _password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) showResult(context, r);
  }

  Widget _recent(BuildContext context) {
    final s = context.watch<AppState>();
    final list = s.recentAccounts;
    if (list.isEmpty) return const SizedBox.shrink();
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Pernah masuk di perangkat ini', style: TextStyle(color: p.muted, fontWeight: FontWeight.w700, fontSize: 12.5)),
        const SizedBox(height: 8),
        for (final (name, email) in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              onTap: () => setState(() {
                _email.text = email;
                _password.clear();
              }),
              child: Row(children: [
                Avatar(name, radius: 17),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12)),
                  ]),
                ),
                if (_email.text.trim().toLowerCase() == email.toLowerCase())
                  Icon(Icons.check_circle_rounded, color: p.primary)
                else
                  IconButton(
                    tooltip: 'Hapus dari daftar',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, size: 18, color: p.muted),
                    onPressed: () => s.forgetRecent(email),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }

  List<Widget> _form(BuildContext context) => [
        _recent(context),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: fieldDeco(context, 'Email', hint: 'nama@email.com', prefixIcon: const Icon(Icons.mail_outline_rounded)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: _hide,
          onSubmitted: (_) => _login(),
          decoration: fieldDeco(
            context,
            'Kata sandi',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _hide = !_hide),
            ),
          ),
        ),
        const SizedBox(height: 18),
        PressScale(
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: _busy ? null : _login,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
                : const Text('Masuk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Belum punya akun?', style: TextStyle(color: context.pal.muted, fontWeight: FontWeight.w600)),
            TextButton(
              onPressed: () => Navigator.push(context, pageRoute((_) => const RegisterScreen())),
              child: const Text('Daftar sekarang', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
        if (!context.read<AppState>().cloud) ...[
        const SizedBox(height: 4),
        Row(children: [
          Expanded(child: Divider(color: context.pal.line)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('atau', style: TextStyle(color: context.pal.muted, fontWeight: FontWeight.w600)),
          ),
          Expanded(child: Divider(color: context.pal.line)),
        ]),
        const SizedBox(height: 16),
        const Center(child: GoogleLoginButton()),
        ],
      ];

  Widget _header(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [fade(context.pal.primary, 0.14), fade(const Color(0xFF6D28D9), 0.12)]),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Wiggle(child: Text('👋', style: TextStyle(fontSize: 17))),
            const SizedBox(width: 6),
            Text('Halo lagi!', style: TextStyle(color: context.pal.primaryText, fontWeight: FontWeight.w800)),
          ]),
        ),
        const SizedBox(height: 14),
        const GradientText('Selamat datang!', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -0.6)),
        const SizedBox(height: 4),
        Text('Masuk untuk melihat kas dan tagihanmu.', style: TextStyle(color: context.pal.muted, fontSize: 15)),
        const SizedBox(height: 22),
      ]);

  static const _trust = Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
    TrustChip(Icons.lock_rounded, 'Data aman', Color(0xFF16A34A)),
    TrustChip(Icons.bolt_rounded, 'Bayar 1 klik', Color(0xFFF97316)),
    TrustChip(Icons.groups_rounded, 'Banyak kas', Color(0xFF6D28D9)),
  ]);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final wide = Screen.width(context) >= 900;

    if (wide) {
      return Scaffold(
        body: Row(children: [
          Expanded(
            flex: 6,
            child: HeroCard(
              color: const Color(0xFFD61F69),
              padding: const EdgeInsets.fromLTRB(56, 48, 56, 48),
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height - 96,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
                      child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFD61F69)),
                    ),
                    const SizedBox(width: 12),
                    const Text('KASIN', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 3)),
                  ]),
                  const Spacer(),
                  const FadeSlideIn(
                    child: Text('Kas bareng,\ncatatan terang.',
                        style: TextStyle(color: Colors.white, fontSize: 52, height: 1.05, fontWeight: FontWeight.w800, letterSpacing: -1.2)),
                  ),
                  const SizedBox(height: 14),
                  FadeSlideIn(
                    index: 1,
                    child: Text('Kelola kas kelas, organisasi, keluarga, dan liburan dalam satu aplikasi. Transparan, rapi, dan seru.',
                        style: TextStyle(color: Colors.white.withAlpha(225), fontSize: 17, height: 1.45)),
                  ),
                  const SizedBox(height: 30),
                  const FadeSlideIn(index: 2, child: SizedBox(width: 460, child: MoneyArt(height: 250, onDark: true))),
                  const Spacer(),
                  const Wrap(spacing: 12, runSpacing: 12, children: [
                    _Feature(Icons.receipt_long_rounded, 'Tagihan otomatis'),
                    _Feature(Icons.local_fire_department_rounded, 'Streak & lencana'),
                    _Feature(Icons.verified_user_rounded, 'Laporan transparan'),
                  ]),
                ]),
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Backdrop(
              child: Stack(children: [
                const Positioned.fill(child: FloatingMoney()),
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(36, 40, 36, 40),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        FadeSlideIn(
                          child: AuthCard(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              _header(context),
                              for (final (i, w) in _form(context).indexed) FadeSlideIn(index: i ~/ 2 + 1, child: w),
                            ]),
                          ),
                        ),
                        const SizedBox(height: 22),
                        const FadeSlideIn(index: 7, child: _trust),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      );
    }

    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                children: [
                  const FadeSlideIn(child: Align(alignment: Alignment.centerLeft, child: Logo())),
                  const SizedBox(height: 22),
                  const FadeSlideIn(index: 1, child: MoneyArt(height: 220)),
                  const SizedBox(height: 26),
                  const FadeSlideIn(
                    index: 2,
                    child: GradientText('Kas bareng,\ncatatan terang.',
                        style: TextStyle(fontSize: 32, height: 1.12, fontWeight: FontWeight.w900, letterSpacing: -0.6)),
                  ),
                  const SizedBox(height: 8),
                  FadeSlideIn(
                    index: 3,
                    child: Text('Semua kas kelas, organisasi, dan liburan dalam satu akun.',
                        style: TextStyle(fontSize: 15, height: 1.45, color: p.muted)),
                  ),
                  const SizedBox(height: 24),
                  FadeSlideIn(
                    index: 4,
                    child: AuthCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (final (i, w) in _form(context).indexed) FadeSlideIn(index: i ~/ 2 + 5, child: w),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const FadeSlideIn(index: 9, child: _trust),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Feature(this.icon, this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: Colors.white.withAlpha(36), borderRadius: BorderRadius.circular(30)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent),
      extendBodyBehindAppBar: true,
      body: Backdrop(
        child: Stack(children: [
          const Positioned.fill(child: FloatingMoney()),
          Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(24, 72, 24, 32),
            children: [
              FadeSlideIn(
                child: AuthCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [fade(context.pal.primary, 0.14), fade(const Color(0xFF6D28D9), 0.12)]),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Wiggle(child: Text('✨', style: TextStyle(fontSize: 16))),
                    const SizedBox(width: 6),
                    Text('Gratis, cuma 1 menit', style: TextStyle(color: context.pal.primaryText, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              const GradientText('Buat akun baru', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: -0.6)),
              const SizedBox(height: 4),
              Text('Satu akun untuk semua kasmu.', style: TextStyle(color: context.pal.muted, fontSize: 15)),
              const SizedBox(height: 20),
              TextField(controller: _name, decoration: fieldDeco(context, 'Nama lengkap', prefixIcon: const Icon(Icons.person_outline_rounded))),
              const SizedBox(height: 12),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: fieldDeco(context, 'Email', prefixIcon: const Icon(Icons.mail_outline_rounded)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: fieldDeco(context, 'No. WhatsApp (opsional)',
                    helper: 'Dipakai bendahara untuk mengirim pengingat', prefixIcon: const Icon(Icons.phone_outlined)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: _hide,
                decoration: fieldDeco(
                  context,
                  'Kata sandi (min. 6 karakter)',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _hide ? 'Lihat kata sandi' : 'Sembunyikan',
                    icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        final r = await context.read<AppState>().signUp(
                              name: _name.text,
                              email: _email.text,
                              phone: _phone.text,
                              password: _password.text,
                            );
                        if (!context.mounted) return;
                        setState(() => _busy = false);
                        if (r.ok) {
                          Navigator.pop(context);
                          if (!r.message.startsWith('Selamat')) showResult(context, r);
                        } else {
                          showResult(context, r);
                        }
                      },
                child: const Text('Daftar sekarang', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
                  ]),
                ),
              ),
            ],
          ),
        ),
          ),
        ]),
      ),
    );
  }
}
