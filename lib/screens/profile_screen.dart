import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'fund_detail_screen.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final u = s.currentUser!;
    final funds = s.myFunds;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Text('Profil', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        Panel(
          child: Row(children: [
            Avatar(u.name, radius: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text(u.email, style: const TextStyle(color: kMuted)),
                if (u.phone.isNotEmpty) Text(u.phone, style: const TextStyle(color: kMuted)),
              ]),
            ),
            IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _editProfile(context, u)),
          ]),
        ),
        const SectionTitle('Peranku di setiap kas'),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final f in funds)
              ListTile(
                leading: CircleAvatar(radius: 6, backgroundColor: Color(f.color)),
                title: Text(f.name),
                subtitle: Text(f.mode.label),
                trailing: RolePill(s.myRole(f.id) ?? Role.member),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FundDetailScreen(fundId: f.id))),
              ),
            if (funds.isEmpty) const ListTile(title: Text('Belum bergabung ke kas mana pun.')),
          ]),
        ),
        const SectionTitle('Lainnya'),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Tentang KASIN'),
              subtitle: const Text('Sistem Manajemen Keuangan Kolektif · v1.0'),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'KASIN',
                applicationVersion: '1.0.0',
                children: const [
                  Text('Satu aplikasi untuk mengelola banyak kas: kelas, organisasi, keluarga, liburan, dan pribadi. '
                      'Saldo dihitung dari buku kas, transaksi tidak pernah dihapus, dan semua perubahan tercatat di log audit.'),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.restart_alt),
              title: const Text('Reset data demo'),
              subtitle: const Text('Kembalikan semua data ke contoh awal'),
              onTap: () async {
                final ok = await confirm(context,
                    title: 'Reset data demo?', message: 'Semua data di perangkat ini akan diganti dengan data contoh.', ok: 'Reset', danger: true);
                if (ok && context.mounted) await context.read<AppState>().resetDemo();
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: kBad),
              title: const Text('Keluar', style: TextStyle(color: kBad)),
              onTap: () => context.read<AppState>().logout(),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Center(child: Text('Data tersimpan di perangkat · ${fmtDate(DateTime.now())}', style: const TextStyle(color: kMuted, fontSize: 12))),
      ],
    );
  }

  Future<void> _editProfile(BuildContext context, AppUser u) async {
    final name = TextEditingController(text: u.name);
    final phone = TextEditingController(text: u.phone);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah profil'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama')),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'No. HP')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      showResult(context, context.read<AppState>().updateProfile(name: name.text, phone: phone.text));
    }
  }
}
