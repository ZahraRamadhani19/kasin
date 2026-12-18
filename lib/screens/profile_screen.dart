import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/badges.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/motion.dart';
import 'fund_detail_screen.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final u = s.currentUser!;
    final funds = s.myFunds;
    final stats = s.myStats();
    final badges = badgesFor(stats);
    final earned = badges.where((b) => b.earned).length;

    final desktop = Screen.width(context) >= 1000;

    final heroCard = HeroCard(
          color: const Color(0xFFD61F69),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Pulse(
                scale: 1.05,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFFF8A65), Color(0xFF7C3AED)]),
                  ),
                  child: CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.white,
                    child: Text(initials(u.name), style: const TextStyle(color: Color(0xFFD61F69), fontWeight: FontWeight.w900, fontSize: 20)),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                  Text(u.email, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ]),
              ),
              IconButton(
                tooltip: 'Ubah profil',
                icon: const Icon(Icons.edit_rounded, color: Colors.white),
                onPressed: () => _editProfile(context, u),
              ),
            ]),
            const SizedBox(height: 18),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                child: Text('Lv ${stats.levelNumber} · ${stats.level}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
              ),
              const Spacer(),
              Text(stats.nextLevel == null ? 'Level tertinggi!' : '${stats.toNextLevel} lagi ke ${stats.nextLevel}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
            const SizedBox(height: 8),
            ProgressBar(value: stats.levelProgress, color: const Color(0xFFFFD54F), background: Colors.white24),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _HeroStat(value: '${stats.streak}', label: 'Streak', icon: Icons.local_fire_department_rounded)),
              Expanded(child: _HeroStat(value: '${stats.best}', label: 'Rekor', icon: Icons.emoji_events_rounded)),
              Expanded(child: _HeroStat(value: '${stats.onTime}', label: 'Tepat waktu', icon: Icons.check_circle_rounded)),
            ]),
          ]),
        );

    final badgeSection = <Widget>[
      SectionTitle('Lencana', trailing: Pill('$earned/${badges.length} terbuka', color: p.primaryText)),
      LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 560 ? 4 : 3;
        final w = (c.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (var i = 0; i < badges.length; i++) SizedBox(width: w, child: FadeSlideIn(index: i, child: BadgeTile(badges[i]))),
        ]);
      }),
    ];

    final roleSection = <Widget>[
      const SectionTitle('Peranku di setiap kas'),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final f in funds)
              ListTile(
                leading: Container(width: 12, height: 12, decoration: BoxDecoration(color: Color(f.color), shape: BoxShape.circle)),
                title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: Text(f.mode.label, style: TextStyle(color: p.muted, fontSize: 12)),
                trailing: RolePill(s.myRole(f.id) ?? Role.member),
                onTap: () => Navigator.push(context, pageRoute((_) => FundDetailScreen(fundId: f.id))),
              ),
            if (funds.isEmpty) const ListTile(title: Text('Belum bergabung ke kas mana pun.')),
          ]),
        ),
    ];

    final settingsSection = <Widget>[
      const SectionTitle('Pengaturan'),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            SwitchListTile(
              secondary: IconTile(s.darkMode ? Icons.dark_mode_rounded : Icons.light_mode_rounded, color: p.primary, size: 38),
              title: const Text('Mode gelap', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(s.darkMode ? 'Tema Midnight' : 'Tema Rose', style: TextStyle(color: p.muted, fontSize: 12)),
              value: s.darkMode,
              onChanged: s.setDarkMode,
            ),
            ListTile(
              leading: const IconTile(Icons.info_rounded, color: Color(0xFF0284C7), size: 38),
              title: const Text('Tentang KASIN', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Sistem Manajemen Keuangan Kolektif · v2.0', style: TextStyle(color: p.muted, fontSize: 12)),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'KASIN',
                applicationVersion: '2.0.0',
                children: const [
                  Text('Satu aplikasi untuk mengelola banyak kas: kelas, organisasi, keluarga, liburan, dan pribadi. '
                      'Saldo dihitung dari buku kas, transaksi tidak pernah dihapus, dan semua perubahan tercatat di log audit.'),
                ],
              ),
            ),
            if (!s.cloud)
            ListTile(
              leading: const IconTile(Icons.restart_alt_rounded, color: kWarn, size: 38),
              title: const Text('Reset data demo', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Kembalikan semua data ke contoh awal', style: TextStyle(color: p.muted, fontSize: 12)),
              onTap: () async {
                final ok = await confirm(context,
                    title: 'Reset data demo?', message: 'Semua data di perangkat ini akan diganti dengan data contoh.', ok: 'Reset', danger: true);
                if (ok && context.mounted) await context.read<AppState>().resetDemo();
              },
            ),
            ListTile(
              leading: const IconTile(Icons.logout_rounded, color: kBad, size: 38),
              title: const Text('Keluar', style: TextStyle(color: kBad, fontWeight: FontWeight.w700)),
              onTap: () => context.read<AppState>().logout(),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Center(child: Text(s.cloud ? 'Data tersimpan online · bisa dibuka dari perangkat mana saja' : 'Data tersimpan di perangkat ini', style: TextStyle(color: p.muted, fontSize: 12))),
    ];

    final pad = desktop ? 36.0 : 20.0;
    return Backdrop(
      child: ListView(
        padding: EdgeInsets.fromLTRB(pad, desktop ? 28 : 16, pad, 28),
        children: [
          MaxWidth(
            maxWidth: 1160,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const FadeSlideIn(child: PageTitle('Profil', subtitle: 'Level, lencana, dan pengaturan akunmu')),
              const SizedBox(height: 16),
              if (desktop)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    flex: 5,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      FadeSlideIn(index: 1, child: heroCard),
                      ...settingsSection,
                    ]),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 6,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...badgeSection, ...roleSection]),
                  ),
                ])
              else ...[
                FadeSlideIn(index: 1, child: heroCard),
                ...badgeSection,
                ...roleSection,
                ...settingsSection,
              ],
            ]),
          ),
        ],
      ),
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
          TextField(controller: name, decoration: fieldDeco(ctx, 'Nama')),
          const SizedBox(height: 10),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: fieldDeco(ctx, 'No. WhatsApp')),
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

class _HeroStat extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  const _HeroStat({required this.value, required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: const Color(0xFFFFD54F), size: 18),
        const SizedBox(width: 4),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
      ]),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
    ]);
  }
}
