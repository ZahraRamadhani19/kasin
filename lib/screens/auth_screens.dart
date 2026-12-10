import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(color: kPrimary, borderRadius: BorderRadius.circular(22)),
        child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 38),
      ),
      const SizedBox(height: 14),
      const Text('KASIN', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 2)),
      const SizedBox(height: 4),
      const Text('Kas bersama, catatan terbuka, semua tenang.', style: TextStyle(color: kMuted)),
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

  void _login([String? email]) {
    final r = context.read<AppState>().login(email ?? _email.text, email != null ? '123456' : _password.text);
    if (!r.ok) showResult(context, r);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          children: [
            const _Brand(),
            const SizedBox(height: 36),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline), border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: _hide,
              onSubmitted: (_) => _login(),
              decoration: InputDecoration(
                labelText: 'Kata sandi',
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _login,
              child: const Text('Masuk'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
              child: const Text('Belum punya akun? Daftar'),
            ),
            const SizedBox(height: 24),
            Panel(
              color: fade(kPrimary, 0.06),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Coba dengan akun demo', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text('Kata sandi semua akun: 123456', style: TextStyle(color: kMuted, fontSize: 12)),
                const SizedBox(height: 12),
                _DemoTile(name: 'Rina Lestari', role: 'Bendahara Kas Kelas SI-3', onTap: () => _login('rina@kasin.id')),
                _DemoTile(name: 'Dimas Pratama', role: 'Penyetuju kelas · Pemilik Cybernetix', onTap: () => _login('dimas@kasin.id')),
                _DemoTile(name: 'Andi Saputra', role: 'Anggota kelas · Pemilik kas liburan', onTap: () => _login('andi@kasin.id')),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoTile extends StatelessWidget {
  final String name;
  final String role;
  final VoidCallback onTap;
  const _DemoTile({required this.name, required this.role, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Avatar(name),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(role, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.login),
      onTap: onTap,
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

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label, IconData icon) =>
        InputDecoration(labelText: label, prefixIcon: Icon(icon), border: const OutlineInputBorder());
    return Scaffold(
      appBar: AppBar(title: const Text('Daftar akun')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(controller: _name, decoration: deco('Nama lengkap', Icons.person_outline)),
          const SizedBox(height: 12),
          TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: deco('Email', Icons.mail_outline)),
          const SizedBox(height: 12),
          TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: deco('No. HP (opsional)', Icons.phone_outlined)),
          const SizedBox(height: 12),
          TextField(controller: _password, obscureText: true, decoration: deco('Kata sandi (min. 6 karakter)', Icons.lock_outline)),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () {
              final r = context.read<AppState>().register(
                    name: _name.text,
                    email: _email.text,
                    phone: _phone.text,
                    password: _password.text,
                  );
              if (r.ok) {
                Navigator.pop(context);
              } else {
                showResult(context, r);
              }
            },
            child: const Text('Daftar'),
          ),
        ],
      ),
    );
  }
}
