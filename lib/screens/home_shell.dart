import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/templates.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/fund_card.dart';
import '../widgets/money_art.dart';
import '../widgets/motion.dart';
import 'activity_screen.dart';
import 'approvals_screen.dart';
import 'auth_screens.dart';
import 'create_fund_screen.dart';
import 'fund_detail_screen.dart';
import 'pay_screen.dart';
import 'profile_screen.dart';
import 'recap_screen.dart';
import 'report_screen.dart';
import 'verify_screen.dart';

class _NavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badge;
  const _NavItem(this.icon, this.selectedIcon, this.label, [this.badge = 0]);
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    void open(int i) => setState(() => _index = i);
    final pages = [
      DashboardPage(onOpenTab: open),
      const FundsPage(),
      const MyBillsPage(),
      const ActivityPage(),
      const ProfilePage(),
    ];
    final items = [
      const _NavItem(Icons.home_outlined, Icons.home_rounded, 'Beranda'),
      const _NavItem(Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'Kas'),
      _NavItem(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Tagihan', s.myOpenBills().length),
      _NavItem(Icons.notifications_outlined, Icons.notifications_rounded, 'Aktivitas', s.unreadCount),
      const _NavItem(Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
    ];
    final stack = IndexedStack(index: _index, children: pages);
    final body = s.syncError == null
        ? stack
        : Column(children: [
            Material(
              color: fade(kWarn, 0.16),
              child: InkWell(
                onTap: s.refresh,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(children: [
                    const Icon(Icons.cloud_off_rounded, color: kWarn, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Belum tersambung ke server. Ketuk untuk coba lagi.',
                          style: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                    const Icon(Icons.refresh_rounded, color: kWarn, size: 20),
                  ]),
                ),
              ),
            ),
            Expanded(child: stack),
          ]);

    // Tablet dan web: menu di samping.
    if (Screen.isWide(context)) {
      return Scaffold(
        body: Row(children: [
          _SideNav(index: _index, onSelect: open, items: items, compact: !Screen.isDesktop(context)),
          Expanded(child: SafeArea(child: body)),
        ]),
      );
    }

    // HP: menu di bawah.
    return Scaffold(
      body: SafeArea(bottom: false, child: body),
      bottomNavigationBar: _FloatingNav(index: _index, items: items, onSelect: open),
    );
  }
}

/// Menu bawah melengkung: tombol aktif "melompat" keluar jadi lingkaran.
class _FloatingNav extends StatelessWidget {
  final int index;
  final List<_NavItem> items;
  final ValueChanged<int> onSelect;
  const _FloatingNav({required this.index, required this.items, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    const barH = 72.0, bubble = 54.0, lift = 26.0;
    final narrow = Screen.isNarrow(context);
    final c1 = shiftHue(p.primary, -8, lighten: -0.18);
    final c2 = shiftHue(p.primary, 12, lighten: -0.30);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: SizedBox(
          height: barH + lift,
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth / items.length;
            return Stack(clipBehavior: Clip.none, children: [
              // badan menu
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: barH,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [c1, c2]),
                    borderRadius: BorderRadius.circular(barH / 2),
                    boxShadow: [BoxShadow(color: fade(c2, 0.45), blurRadius: 24, offset: const Offset(0, 10), spreadRadius: -6)],
                  ),
                ),
              ),
              // label dan ikon tiap menu
              for (var i = 0; i < items.length; i++)
                Positioned(
                  left: w * i,
                  width: w,
                  bottom: 0,
                  height: barH,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: i == index ? 0 : 1,
                        child: Badge(
                          isLabelVisible: items[i].badge > 0,
                          label: Text('${items[i].badge}'),
                          backgroundColor: const Color(0xFFF5B301),
                          textColor: const Color(0xFF3B0A2A),
                          child: Icon(items[i].icon, color: Colors.white.withAlpha(210), size: 25),
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        style: TextStyle(
                          color: i == index ? Colors.white : Colors.white.withAlpha(200),
                          fontSize: narrow ? 10.5 : 12,
                          fontWeight: i == index ? FontWeight.w900 : FontWeight.w600,
                        ),
                        child: Text(items[i].label, maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
                      ),
                      const SizedBox(height: 11),
                    ]),
                  ),
                ),
              // lingkaran yang meluncur ke menu aktif
              AnimatedPositioned(
                duration: const Duration(milliseconds: 480),
                curve: Curves.easeOutBack,
                left: w * index + (w - bubble) / 2 - 7,
                top: 0,
                child: IgnorePointer(
                  child: Container(
                    width: bubble + 14,
                    height: bubble + 14,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.bg,
                      boxShadow: [BoxShadow(color: fade(c2, 0.30), blurRadius: 16, offset: const Offset(0, 6))],
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [c1, c2], begin: Alignment.topLeft, end: Alignment.bottomRight),
                        border: Border.all(color: Colors.white.withAlpha(70), width: 2),
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        transitionBuilder: (child, a) => ScaleTransition(
                          scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                          child: RotationTransition(turns: Tween(begin: -0.15, end: 0.0).animate(a), child: child),
                        ),
                        child: Badge(
                          key: ValueKey(index),
                          isLabelVisible: items[index].badge > 0,
                          label: Text('${items[index].badge}'),
                          backgroundColor: const Color(0xFFF5B301),
                          textColor: const Color(0xFF3B0A2A),
                          child: Icon(items[index].selectedIcon, color: const Color(0xFFFFE89A), size: 26),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}

class _SideNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  final List<_NavItem> items;
  final bool compact;
  const _SideNav({required this.index, required this.onSelect, required this.items, required this.compact});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final user = s.currentUser!;
    return Container(
      width: compact ? 92 : 256,
      decoration: BoxDecoration(color: p.surface, border: Border(right: BorderSide(color: p.line))),
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(compact ? 0 : 24, 26, compact ? 0 : 24, 28),
            child: compact
                ? Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.account_balance_wallet_rounded, color: p.onPrimary, size: 24),
                  )
                : const Align(alignment: Alignment.centerLeft, child: Logo(size: 38)),
          ),
          for (var i = 0; i < items.length; i++)
            _SideItem(item: items[i], selected: i == index, compact: compact, onTap: () => onSelect(i)),
          const Spacer(),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 16, vertical: 8),
            child: compact
                ? IconButton(
                    tooltip: s.darkMode ? 'Mode terang' : 'Mode gelap',
                    icon: Icon(s.darkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: p.muted),
                    onPressed: () => s.setDarkMode(!s.darkMode),
                  )
                : Panel(
                    padding: const EdgeInsets.all(12),
                    onTap: () => onSelect(4),
                    child: Row(children: [
                      Avatar(user.name, radius: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(user.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                          Text('Lv ${s.myStats().levelNumber} · ${s.myStats().level}',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 11.5)),
                        ]),
                      ),
                      IconButton(
                        tooltip: s.darkMode ? 'Mode terang' : 'Mode gelap',
                        icon: Icon(s.darkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: p.muted, size: 20),
                        onPressed: () => s.setDarkMode(!s.darkMode),
                      ),
                    ]),
                  ),
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  final _NavItem item;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;
  const _SideItem({required this.item, required this.selected, required this.compact, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = selected ? p.primaryText : p.muted;
    final icon = Badge(
      isLabelVisible: item.badge > 0,
      label: Text('${item.badge}'),
      backgroundColor: p.primary,
      textColor: p.onPrimary,
      child: Icon(selected ? item.selectedIcon : item.icon, color: color),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 16, vertical: 3),
      child: Material(
        color: selected ? p.soft : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 16, vertical: compact ? 10 : 13),
            child: compact
                ? Column(children: [
                    icon,
                    const SizedBox(height: 4),
                    Text(item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: color, fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
                  ])
                : Row(children: [
                    icon,
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(item.label,
                          style: TextStyle(fontSize: 14.5, color: selected ? p.primaryText : p.ink, fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
                    ),
                  ]),
          ),
        ),
      ),
    );
  }
}

Future<void> showNewFundSheet(BuildContext context) async {
  final p = context.pal;
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    backgroundColor: p.surface,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Panel(
            onTap: () {
              Navigator.pop(ctx);
              Navigator.push(context, pageRoute((_) => const CreateFundScreen()));
            },
            child: Row(children: [
              IconTile(Icons.add_rounded, color: p.primary, size: 46),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Buat kas baru', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Text('Kamu otomatis menjadi pemilik kas', style: TextStyle(fontSize: 12.5)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          Panel(
            onTap: () async {
              Navigator.pop(ctx);
              await joinFundDialog(context);
            },
            child: const Row(children: [
              IconTile(Icons.qr_code_2_rounded, color: Color(0xFF6D28D9), size: 46),
              SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Gabung dengan kode', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Text('Masukkan 6 karakter kode dari bendahara', style: TextStyle(fontSize: 12.5)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    ),
  );
}

Future<void> joinFundDialog(BuildContext context) async {
  final code = await askText(context, title: 'Kode kas', hint: 'Contoh: K7MX2P', ok: 'Gabung');
  if (code == null || !context.mounted) return;
  final r = await context.read<AppState>().joinWithCode(code);
  if (!context.mounted) return;
  if (!r.ok) return showResult(context, r);
  await showCelebration(
    context,
    color: const Color(0xFF6D28D9),
    icon: Icons.mark_email_read_rounded,
    title: 'Permintaan terkirim! ✉️',
    subtitle: r.message,
    button: 'Oke',
  );
}

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 11) return 'Selamat pagi,';
  if (h < 15) return 'Selamat siang,';
  if (h < 18) return 'Selamat sore,';
  return 'Selamat malam,';
}

/// Grid kartu kas: lebar kolom dihitung dari ruang yang tersedia.
Widget fundGrid(BuildContext context, List<Fund> funds, {bool withNewTile = false}) {
  final p = context.pal;
  return LayoutBuilder(builder: (context, c) {
    final cols = c.maxWidth >= 980 ? 3 : (c.maxWidth >= 600 ? 2 : 1);
    final w = (c.maxWidth - (cols - 1) * 16) / cols;
    return Wrap(spacing: 16, runSpacing: 16, children: [
      for (var i = 0; i < funds.length; i++) SizedBox(width: w, child: FadeSlideIn(index: i, child: FundCard(fund: funds[i]))),
      if (withNewTile)
        SizedBox(
          width: w,
          child: Panel(
            onTap: () => showNewFundSheet(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 128),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconTile(Icons.add_rounded, color: p.primary, size: 48),
                const SizedBox(height: 10),
                const Text('Buat atau gabung kas', style: TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
        ),
    ]);
  });
}

// ================================================================ Beranda

class DashboardPage extends StatelessWidget {
  final ValueChanged<int> onOpenTab;
  const DashboardPage({super.key, required this.onOpenTab});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final user = s.currentUser!;
    final funds = s.myFunds;
    final managed = funds.where((f) => s.canManage(f.id)).toList();
    final open = s.myOpenBills();
    final openTotal = open.fold(0, (a, b) => a + b.amount);
    final lateCount = open.where((b) => s.statusOf(b) == BillStatus.overdue).length;
    final upcoming = s.myBills().where((b) => s.statusOf(b) == BillStatus.unpaid).take(4).toList();
    final stats = s.myStats();
    final desktop = Screen.isDesktop(context);
    void go(Widget w) => Navigator.push(context, pageRoute((_) => w));

    // ---------------------------------------------------- perlu tindakan
    final actions = <Widget>[];
    for (final f in funds) {
      final pv = s.canManage(f.id) ? s.pendingPayments(f.id).length : 0;
      if (pv > 0) {
        actions.add(_ActionRow(
          icon: Icons.fact_check_rounded,
          color: kWarn,
          title: '$pv pembayaran perlu diverifikasi',
          subtitle: f.name,
          onTap: () => go(VerifyScreen(fundId: f.id)),
        ));
      }
      final dc = s.decisionCount(f.id);
      if (dc > 0) {
        actions.add(_ActionRow(
          icon: Icons.how_to_vote_rounded,
          color: kInfo,
          title: '$dc pengajuan menunggu keputusanmu',
          subtitle: f.name,
          onTap: () => go(ApprovalsScreen(fundId: f.id)),
        ));
      }
      if (s.canManage(f.id) && f.mode != FundMode.bebas) {
        final plan = s.plansOf(f.id, activeOnly: true).firstOrNull;
        if (plan != null) {
          final c = s.compliance(f.id, plan.id);
          if (c.lateMembers > 0) {
            actions.add(_ActionRow(
              icon: Icons.grid_view_rounded,
              color: kBad,
              title: '${c.lateMembers} anggota menunggak ${rp(c.arrearsTotal)}',
              subtitle: '${f.name} · lihat rekap & centang yang sudah bayar',
              onTap: () => go(RecapScreen(fundId: f.id)),
            ));
          }
        }
      }
    }

    // ---------------------------------------------------- bagian-bagian
    final header = Row(children: [
      GestureDetector(onTap: () => onOpenTab(4), child: Avatar(user.name, radius: 23)),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_greeting(), style: TextStyle(color: p.muted, fontSize: 13)),
          Text(user.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: desktop ? 24 : 19, fontWeight: FontWeight.w800)),
        ]),
      ),
      _SquareButton(icon: Icons.notifications_none_rounded, dot: s.unreadCount > 0, tooltip: 'Notifikasi', onTap: () => onOpenTab(3)),
      const SizedBox(width: 8),
      _SquareButton(icon: Icons.add_rounded, tooltip: 'Kas baru', onTap: () => showNewFundSheet(context)),
    ]);

    final hero = funds.isEmpty
        ? HeroCard(
            color: p.hero,
            padding: const EdgeInsets.all(22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Belum ada kas', style: TextStyle(color: p.heroMuted, fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text('Buat kas baru atau gabung dengan kode 🎉', style: TextStyle(color: p.heroInk, fontSize: 20, fontWeight: FontWeight.w900)),
            ]),
          )
        : _FundCarousel(funds: funds);

    final quick = Row(children: [
      Expanded(
        child: QuickAction(
          icon: Icons.bolt_rounded,
          label: 'Bayar',
          color: p.primary,
          badge: open.length,
          onTap: () => payNow(context, open),
        ),
      ),
      Expanded(child: QuickAction(icon: Icons.add_card_rounded, label: 'Kas baru', color: const Color(0xFF6D28D9), onTap: () => showNewFundSheet(context))),
      Expanded(child: QuickAction(icon: Icons.qr_code_scanner_rounded, label: 'Gabung', color: const Color(0xFF0284C7), onTap: () => joinFundDialog(context))),
      Expanded(
        child: QuickAction(
          icon: Icons.auto_awesome_rounded,
          label: 'Rapor',
          color: const Color(0xFFF97316),
          onTap: () => pickFundThen(context,
              funds: funds, title: 'Rapor kas yang mana? ✨', onPick: (f) => go(RaporScreen(fundId: f.id))),
        ),
      ),
    ]);

    final billCard = Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      onTap: () => onOpenTab(2),
      child: Row(children: [
        IconTile(
          open.isEmpty ? Icons.check_circle_rounded : Icons.receipt_long_rounded,
          color: open.isEmpty ? kGood : (lateCount > 0 ? kBad : kWarn),
          size: 46,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(open.isEmpty ? 'Semua tagihanmu lunas' : 'Tagihanmu ${rp(openTotal)}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 2),
            Text(
              open.isEmpty
                  ? 'Terima kasih sudah tertib membayar!'
                  : '${open.length} tagihan${lateCount > 0 ? ' · $lateCount terlambat' : ''} · ${relativeDay(open.first.due).toLowerCase()}',
              maxLines: 2,
              style: TextStyle(color: lateCount > 0 ? kBad : p.muted, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ]),
        ),
        if (open.isNotEmpty) ...[
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44), padding: const EdgeInsets.symmetric(horizontal: 16)),
            onPressed: () => showQuickPay(context, open.first.fundId),
            child: const Text('Bayar', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ]),
    );

    final streakCard = Panel(
      onTap: () => onOpenTab(4),
      child: Row(children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFE11D48)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Pulse(child: Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 22)),
            Text('${stats.streak}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, height: 1)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(stats.streak > 0 ? '${stats.streak}x tepat waktu berturut-turut!' : 'Mulai streak pertamamu',
                maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
            const SizedBox(height: 2),
            Text(
              stats.nextLevel == null ? 'Level ${stats.level} · tertinggi' : 'Level ${stats.level} · ${stats.toNextLevel} lagi ke ${stats.nextLevel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
            const SizedBox(height: 8),
            ProgressBar(value: stats.levelProgress, color: const Color(0xFFF97316), height: 6),
          ]),
        ),
      ]),
    );

    final promo = PromoCarousel(items: [
      Promo(
        title: stats.streak > 0 ? 'Streak ${stats.streak}x! Jangan sampai putus' : 'Bayar tepat waktu, kumpulkan lencana',
        body: 'Naik level sampai Legenda Kas dan buka 7 lencana keren.',
        icon: Icons.local_fire_department_rounded,
        colors: const [Color(0xFFF97316), Color(0xFFE11D48)],
        onTap: () => onOpenTab(4),
      ),
      Promo(
        title: 'Bayar cuma 1 ketuk',
        body: 'Scan QRIS, unggah bukti, beres. Bendahara langsung dapat notifikasi.',
        icon: Icons.bolt_rounded,
        colors: [p.primary, const Color(0xFF7C3AED)],
        onTap: () => payNow(context, open),
      ),
      Promo(
        title: 'Rapor kas bulanan sudah siap',
        body: 'Lihat nilai kas dan anggota paling rajin, lalu pamerkan ke grup.',
        icon: Icons.auto_awesome_rounded,
        colors: const [Color(0xFF0284C7), Color(0xFF6D28D9)],
        onTap: () => pickFundThen(context, funds: funds, title: 'Rapor kas yang mana? ✨', onPick: (f) => go(RaporScreen(fundId: f.id))),
      ),
      Promo(
        title: 'Ajak teman gabung kas',
        body: 'Bagikan kode undangan lewat WhatsApp, cukup sekali ketuk.',
        icon: Icons.group_add_rounded,
        colors: const [Color(0xFF059669), Color(0xFF0284C7)],
        onTap: managed.isEmpty ? () => joinFundDialog(context) : () => pickFundThen(context, funds: managed, title: 'Undang ke kas yang mana? 🤝', onPick: (f) => showInvite(context, f)),
      ),
    ]);

    final actionsPanel = actions.isEmpty
        ? Panel(
            child: Row(children: [
              const IconTile(Icons.celebration_rounded, color: kGood, size: 44),
              const SizedBox(width: 12),
              Expanded(child: Text('Semua beres! Tidak ada yang perlu ditindaklanjuti.', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600))),
            ]),
          )
        : Panel(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: actions));

    final schedulePanel = Panel(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: upcoming.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Tidak ada jadwal dalam 7 hari ke depan.', style: TextStyle(color: p.muted)),
            )
          : Column(children: [
              for (final b in upcoming)
                ListTile(
                  leading: IconTile(Icons.event_rounded, color: Color(s.fundById(b.fundId)!.color), size: 40),
                  title: Text('${s.fundById(b.fundId)!.name} · ${b.period}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: Text('${rp(b.amount)} · ${fmtDate(b.due)}', style: TextStyle(color: p.muted, fontSize: 12)),
                  trailing: Pill(relativeDay(b.due), color: p.primaryText),
                ),
            ]),
    );

    final fundsTitle = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final f in s.myPendingFunds)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Panel(
            color: p.tint(kWarn),
            child: Row(children: [
              const IconTile(Icons.hourglass_top_rounded, color: kWarn, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Menunggu persetujuan pemilik ${f.name}. Kasnya terbuka setelah kamu diterima.',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      SectionTitle('Kas kamu', trailing: TextButton(onPressed: () => onOpenTab(1), child: const Text('Lihat semua'))),
    ]);
    final emptyFunds = EmptyState(
      icon: Icons.account_balance_wallet_rounded,
      text: 'Kamu belum punya kas. Buat kas baru atau gabung dengan kode dari bendahara.',
      action: FilledButton.icon(onPressed: () => showNewFundSheet(context), icon: const Icon(Icons.add), label: const Text('Mulai')),
    );

    // ---------------------------------------------------- web / laptop
    if (desktop) {
      return Backdrop(
        child: RefreshIndicator(
          color: p.primary,
          onRefresh: () async => s.refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(36, 28, 36, 40),
            children: [
              MaxWidth(
                maxWidth: 1240,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  FadeSlideIn(child: header),
                  const SizedBox(height: 24),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      flex: 3,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        FadeSlideIn(index: 1, child: hero),
                        const SizedBox(height: 16),
                        FadeSlideIn(index: 2, child: Panel(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8), child: quick)),
                      ]),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 2,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        FadeSlideIn(index: 2, child: billCard),
                        const SizedBox(height: 12),
                        FadeSlideIn(index: 3, child: streakCard),
                        const SizedBox(height: 12),
                        FadeSlideIn(index: 4, child: promo),
                      ]),
                    ),
                  ]),
                  fundsTitle,
                  if (funds.isEmpty) emptyFunds else fundGrid(context, funds, withNewTile: true),
                  const SizedBox(height: 8),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const SectionTitle('Perlu tindakan'),
                        FadeSlideIn(index: 5, child: actionsPanel),
                      ]),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const SectionTitle('Jadwal terdekat'),
                        FadeSlideIn(index: 6, child: schedulePanel),
                      ]),
                    ),
                  ]),
                ]),
              ),
            ],
          ),
        ),
      );
    }

    // ---------------------------------------------------- HP dan tablet
    final tablet = Screen.isWide(context);
    final sections = <Widget>[
      header,
      const SizedBox(height: 18),
      hero,
      const SizedBox(height: 14),
      quick,
      const SizedBox(height: 12),
      billCard,
      const SizedBox(height: 16),
      promo,
      const SizedBox(height: 8),
      if (stats.paidCount > 0 || open.isNotEmpty) ...[const SizedBox(height: 8), streakCard],
      if (actions.isNotEmpty) ...[const SectionTitle('Perlu tindakan'), actionsPanel],
      fundsTitle,
      if (funds.isEmpty)
        emptyFunds
      else if (tablet)
        fundGrid(context, funds, withNewTile: true)
      else
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: funds.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => i == funds.length
                ? SizedBox(
                    width: 130,
                    child: Panel(
                      onTap: () => showNewFundSheet(context),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        IconTile(Icons.add_rounded, color: p.primary, size: 44),
                        const SizedBox(height: 8),
                        const Text('Kas baru', style: TextStyle(fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  )
                : FundCard(fund: funds[i], compact: true),
          ),
        ),
      const SectionTitle('Jadwal terdekat'),
      schedulePanel,
    ];

    return Backdrop(
      child: RefreshIndicator(
        color: p.primary,
        onRefresh: () async => s.refresh(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            MaxWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < sections.length; i++) FadeSlideIn(index: i ~/ 2, child: sections[i]),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool dot;
  const _SquareButton({required this.icon, required this.onTap, required this.tooltip, this.dot = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Tooltip(
      message: tooltip,
      child: PressScale(
        child: Material(
          color: p.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: p.line, width: 1.5)),
          child: InkWell(
            customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onTap: onTap,
            child: SizedBox(
              width: 46,
              height: 46,
              child: Stack(alignment: Alignment.center, children: [
                Icon(icon, color: p.ink),
                if (dot)
                  Positioned(
                    top: 11,
                    right: 12,
                    child: Pulse(child: Container(width: 8, height: 8, decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle))),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Beranda: satu kartu per kas (bisa digeser), saldo tiap kas tidak digabung.
class _FundCarousel extends StatefulWidget {
  final List<Fund> funds;
  const _FundCarousel({required this.funds});

  @override
  State<_FundCarousel> createState() => _FundCarouselState();
}

class _FundCarouselState extends State<_FundCarousel> {
  final _pc = PageController(viewportFraction: .94);
  int _page = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Widget _chip(IconData icon, String text, {bool hot = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: hot ? const Color(0x66FFD54F) : Colors.white24, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
        ]),
      );

  Widget _card(BuildContext context, AppState s, Fund f) {
    final c = Color(f.color);
    final manage = s.canManage(f.id);
    final me = s.myMembership(f.id);
    final open = me == null ? const <Bill>[] : s.openBillsOfMember(me.id);
    final late = open.where((b) => s.statusOf(b) == BillStatus.overdue).length;
    final pendingIn = manage ? s.pendingIn(f.id) : 0;
    final decisions = s.decisionCount(f.id);
    return PressScale(
      child: GestureDetector(
        onTap: () => Navigator.push(context, pageRoute((_) => FundDetailScreen(fundId: f.id))),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c, shiftHue(c, 34, lighten: 0.02), const Color(0xFF4C1D95)]),
            boxShadow: [BoxShadow(color: fade(c, .38), blurRadius: 26, offset: const Offset(0, 12))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(clipBehavior: Clip.none, children: [
            const Positioned(left: -40, right: -40, top: -40, bottom: -40, child: MoneyRain(opacity: 0.2, count: 8)),
            Positioned(right: -6, top: -6, child: Opacity(opacity: .25, child: Bob(child: Icon(fundIcon(f), size: 64, color: Colors.white)))),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(11)),
                  child: Icon(fundIcon(f), color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                  child: Text(s.myRole(f.id)?.label ?? '', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
                ),
              ]),
              const SizedBox(height: 14),
              const Text('Saldo kas', style: TextStyle(color: Colors.white70, fontSize: 13)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AnimatedMoney(s.balance(f.id), style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -0.8)),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _chip(Icons.people_alt_rounded, '${s.membersOf(f.id).length} anggota'),
                if (open.isNotEmpty)
                  _chip(Icons.receipt_long_rounded, 'Tagihanmu ${rp(open.fold(0, (a, b) => a + b.amount))}${late > 0 ? ' · $late telat' : ''}', hot: late > 0)
                else if (f.mode != FundMode.bebas)
                  _chip(Icons.verified_rounded, 'Tagihanmu lunas'),
                if (pendingIn > 0) _chip(Icons.hourglass_top_rounded, '+${rp(pendingIn)} dicek', hot: true),
                if (decisions > 0) _chip(Icons.how_to_vote_rounded, '$decisions pengajuan', hot: true),
              ]),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final funds = widget.funds;
    if (_page >= funds.length) _page = 0;
    return Column(children: [
      SizedBox(
        height: 236,
        child: PageView.builder(
          controller: _pc,
          itemCount: funds.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => AnimatedBuilder(
            animation: _pc,
            builder: (_, child) {
              var d = 0.0;
              if (_pc.hasClients && _pc.position.haveDimensions) d = ((_pc.page ?? 0) - i).abs().clamp(0.0, 1.0);
              return Transform.scale(scale: 1 - d * .06, child: Opacity(opacity: 1 - d * .35, child: child));
            },
            child: _card(context, s, funds[i]),
          ),
        ),
      ),
      if (funds.length > 1) ...[
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < funds.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _page ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == _page ? Color(funds[i].color) : p.line,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
        ]),
        const SizedBox(height: 2),
        Text('Geser untuk lihat kas lain · ketuk kartu untuk membuka', style: TextStyle(color: p.muted, fontSize: 11.5)),
      ],
    ]);
  }
}

class _HeroTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _HeroTile({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: p.heroTile, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(icon, color: p.heroMuted, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.heroMuted, fontSize: 11)),
            const SizedBox(height: 2),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.heroInk, fontSize: 14, fontWeight: FontWeight.w800)),
          ]),
        ),
      ]),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ActionRow({required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListTile(
      leading: IconTile(icon, color: color, size: 40),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: Text(subtitle, style: TextStyle(color: p.muted, fontSize: 12)),
      trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
      onTap: onTap,
    );
  }
}

// ================================================================ Kas

class FundsPage extends StatelessWidget {
  const FundsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final funds = s.myFunds;
    final p = context.pal;
    final desktop = Screen.isDesktop(context);
    final total = funds.where((f) => s.canManage(f.id)).fold(0, (a, f) => a + s.balance(f.id));
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        onPressed: () => showNewFundSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Kas baru', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Backdrop(
        child: ListView(
          padding: EdgeInsets.fromLTRB(desktop ? 36 : 20, desktop ? 28 : 16, desktop ? 36 : 20, 100),
          children: [
            MaxWidth(
              maxWidth: 1240,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FadeSlideIn(
                  child: PageTitle('Kas saya', subtitle: '${funds.length} kas aktif · peranmu bisa berbeda di setiap kas'),
                ),
                const SizedBox(height: 16),
                if (funds.isNotEmpty)
                  FadeSlideIn(
                    index: 1,
                    child: Wrap(spacing: 10, runSpacing: 10, children: [
                      Pill('${funds.where((f) => s.canManage(f.id)).length} dikelola', color: p.primaryText, icon: Icons.shield_rounded),
                      Pill('Total ${rp(total)}', color: kGood, icon: Icons.savings_rounded),
                      Pill('${s.myOpenBills().length} tagihanmu', color: kWarn, icon: Icons.receipt_long_rounded),
                    ]),
                  ),
                const SizedBox(height: 18),
                if (funds.isEmpty)
                  const EmptyState(icon: Icons.account_balance_wallet_rounded, text: 'Belum ada kas. Buat kas baru atau gabung dengan kode.')
                else
                  fundGrid(context, funds),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

// ================================================================ Tagihan

class MyBillsPage extends StatefulWidget {
  const MyBillsPage({super.key});

  @override
  State<MyBillsPage> createState() => _MyBillsPageState();
}

class _MyBillsPageState extends State<MyBillsPage> {
  String? _fundId;
  int _tab = 0; // 0 perlu dibayar · 1 menunggu · 2 riwayat

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final desktop = Screen.isDesktop(context);
    final funds = s.myFunds.where((f) => f.mode != FundMode.bebas).toList();

    if (funds.isEmpty) {
      return Backdrop(
        child: ListView(padding: const EdgeInsets.all(20), children: const [
          PageTitle('Tagihan saya', subtitle: 'Belum ada kas dengan iuran.'),
          SizedBox(height: 20),
          EmptyState(icon: Icons.receipt_long_rounded, text: 'Tagihan muncul otomatis saat kas punya jadwal iuran.'),
        ]),
      );
    }
    // kas yang dipilih: default kas yang paling banyak tagihan terbukanya
    if (_fundId == null || !funds.any((f) => f.id == _fundId)) {
      funds.sort((a, b) => s.openBillsOfMember(s.myMembership(b.id)!.id).length.compareTo(s.openBillsOfMember(s.myMembership(a.id)!.id).length));
      _fundId = funds.first.id;
    }
    final fund = s.fundById(_fundId!)!;
    final color = Color(fund.color);
    final me = s.myMembership(fund.id)!;
    final mine = s.bills.where((b) => b.membershipId == me.id).toList()..sort((a, b) => a.due.compareTo(b.due));
    final open = mine.where(s.isOpen).toList();
    final pending = mine.where((b) => b.status == BillStatus.pending).toList();
    final done = mine.where((b) => b.status == BillStatus.paid || b.status == BillStatus.waived).toList().reversed.toList();
    final total = open.fold(0, (a, b) => a + b.amount);
    final late = open.where((b) => s.statusOf(b) == BillStatus.overdue).toList();
    final lateTotal = late.fold(0, (a, b) => a + b.amount);
    final paidTotal = done.where((b) => b.status == BillStatus.paid).fold(0, (a, b) => a + b.amount);
    final plan = s.recurringPlan(fund.id);

    Widget fundChip(Fund f) {
      final sel = f.id == _fundId;
      final c = Color(f.color);
      final n = s.openBillsOfMember(s.myMembership(f.id)!.id).length;
      return PressScale(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() {
            _fundId = f.id;
            _tab = 0;
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: sel ? LinearGradient(colors: [c, shiftHue(c, 28, lighten: 0.04)]) : null,
              color: sel ? null : p.surface,
              border: Border.all(color: sel ? Colors.transparent : fade(c, .4)),
              boxShadow: sel ? [BoxShadow(color: fade(c, .35), blurRadius: 14, offset: const Offset(0, 6))] : null,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.account_balance_wallet_rounded, size: 18, color: sel ? Colors.white : c),
              const SizedBox(width: 8),
              Text(f.name, style: TextStyle(fontWeight: FontWeight.w900, color: sel ? Colors.white : p.ink)),
              if (n > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: sel ? Colors.white : kBad, borderRadius: BorderRadius.circular(10)),
                  child: Text('$n', style: TextStyle(color: sel ? kBad : Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900)),
                ),
              ],
            ]),
          ),
        ),
      );
    }

    Widget stat(String label, String value, IconData icon) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 14, color: Colors.white70),
              const SizedBox(width: 4),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12))),
            ]),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
            ),
          ]),
        );

    final hero = HeroCard(
      color: color,
      child: Stack(clipBehavior: Clip.none, children: [
        const Positioned(left: -30, right: -30, top: -30, bottom: -30, child: MoneyRain(opacity: 0.18, count: 7)),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(fund.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
            ),
            if (plan != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                child: Text('${rp(plan.amount)}${plan.freq.per}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
          ]),
          const SizedBox(height: 12),
          Text(open.isEmpty ? 'Semua tagihan lunas 🎉' : 'Harus dibayar', style: const TextStyle(color: Colors.white70, fontSize: 13)),
          AnimatedMoney(total, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Row(children: [
            stat('Terlambat', lateTotal == 0 ? 'Aman ✓' : rp(lateTotal), Icons.alarm_rounded),
            stat('Menunggu dicek', '${pending.length}', Icons.hourglass_top_rounded),
            stat('Sudah dibayar', rp(paidTotal), Icons.verified_rounded),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: color, minimumSize: const Size.fromHeight(46)),
                onPressed: () => showQuickPay(context, fund.id),
                icon: const Icon(Icons.bolt_rounded),
                label: FittedBox(child: Text(open.isEmpty ? 'Bayar di muka' : 'Bayar sekarang', style: const TextStyle(fontWeight: FontWeight.w900))),
              ),
            ),
            if (plan != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70), minimumSize: const Size.fromHeight(46)),
                  onPressed: () => Navigator.push(context, pageRoute((_) => RecapScreen(fundId: fund.id))),
                  icon: const Icon(Icons.table_chart_rounded),
                  label: const FittedBox(child: Text('Rekap iuran', style: TextStyle(fontWeight: FontWeight.w900))),
                ),
              ),
            ],
          ]),
        ]),
      ]),
    );

    Widget tabBtn(int i, String label, int count, Color c) {
      final sel = _tab == i;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _tab = i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: sel ? p.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              boxShadow: sel ? [BoxShadow(color: fade(c, .25), blurRadius: 10, offset: const Offset(0, 4))] : null,
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w900, color: sel ? c : p.muted, fontSize: 13)),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: fade(c, sel ? .9 : .2), borderRadius: BorderRadius.circular(10)),
                  child: Text('$count', style: TextStyle(color: sel ? Colors.white : c, fontSize: 11, fontWeight: FontWeight.w900)),
                ),
              ],
            ]),
          ),
        ),
      );
    }

    Widget billRow(Bill b, int i) {
      final st = s.statusOf(b);
      final c = switch (st) {
        BillStatus.overdue => kBad,
        BillStatus.pending => kWarn,
        BillStatus.paid => kGood,
        _ => color,
      };
      final pay = b.paymentId == null || b.paymentId == kSaldoAwal ? null : s.paymentById(b.paymentId!);
      return FadeSlideIn(
        index: i,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Panel(
            onTap: () {
              if (st == BillStatus.paid && pay != null) {
                showReceipt(context, pay);
              } else if (s.isOpen(b)) {
                showQuickPay(context, fund.id);
              }
            },
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(colors: [c, shiftHue(c, 24, lighten: 0.05)]),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('${b.due.day}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16, height: 1)),
                  Text(monthShort(b.due.month), style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.period, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                    switch (st) {
                      BillStatus.paid when b.paymentId == kSaldoAwal => '${rp(b.amount)} · lunas sebelum pakai KASIN',
                      BillStatus.paid => '${rp(b.amount)} · dibayar ${b.paidAt == null ? '' : fmtDate(b.paidAt!)}${pay == null ? '' : ' · ${pay.method.label}'}',
                      BillStatus.waived => 'Dibebaskan: ${b.waiveReason ?? '-'}',
                      BillStatus.pending => '${rp(b.amount)} · menunggu dicek bendahara',
                      _ => '${rp(b.amount)} · jatuh tempo ${fmtDate(b.due)}',
                    },
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              BillPill(st),
              if (st == BillStatus.paid && pay != null) ...[
                const SizedBox(width: 4),
                Icon(Icons.receipt_rounded, color: p.muted, size: 20),
              ],
            ]),
          ),
        ),
      );
    }

    final list = switch (_tab) { 0 => open, 1 => pending, _ => done };
    final emptyText = switch (_tab) {
      0 => 'Tidak ada tagihan yang harus dibayar di ${fund.name}. Mantap! 🎉',
      1 => 'Tidak ada pembayaran yang sedang dicek.',
      _ => 'Belum ada riwayat pembayaran.',
    };

    return Backdrop(
      child: ListView(
        padding: EdgeInsets.fromLTRB(desktop ? 36 : 20, desktop ? 28 : 16, desktop ? 36 : 20, 28),
        children: [
          MaxWidth(
            maxWidth: 900,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const FadeSlideIn(child: PageTitle('Tagihan saya', subtitle: 'Pilih kas untuk melihat tagihannya')),
              const SizedBox(height: 14),
              if (funds.length > 1) ...[
                FadeSlideIn(
                  index: 1,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: Row(children: [
                      for (final f in funds) Padding(padding: const EdgeInsets.only(right: 10), child: fundChip(f)),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              FadeSlideIn(index: 2, child: hero),
              const SizedBox(height: 16),
              FadeSlideIn(
                index: 3,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(color: fade(color, .1), borderRadius: BorderRadius.circular(18)),
                  child: Row(children: [
                    tabBtn(0, 'Perlu dibayar', open.length, late.isNotEmpty ? kBad : color),
                    tabBtn(1, 'Dicek', pending.length, kWarn),
                    tabBtn(2, 'Riwayat', 0, kGood),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              if (_tab == 0 && open.isNotEmpty) ...[
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: color, alignment: Alignment.centerLeft),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    showDragHandle: true,
                    isScrollControlled: true,
                    backgroundColor: p.surface,
                    builder: (_) => CashHandoverSheet(fundId: fund.id, bills: open),
                  ),
                  icon: const Icon(Icons.payments_rounded),
                  label: const Text('Sudah kasih uang tunai ke bendahara? Tandai di sini', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 6),
              ],
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: Column(
                  key: ValueKey('${fund.id}-$_tab'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: list.isEmpty
                      ? [EmptyState(icon: _tab == 2 ? Icons.history_rounded : Icons.celebration_rounded, text: emptyText)]
                      : [for (final (i, b) in list.take(_tab == 2 ? 60 : 200).indexed) billRow(b, i)],
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}


/// Kuitansi digital: bisa disalin atau dibagikan ke WhatsApp.
void showReceipt(BuildContext context, Payment payment) {
  final s = context.read<AppState>();
  final p = context.pal;
  final text = s.receiptText(payment);
  final fund = s.fundById(payment.fundId)!;
  final color = Color(fund.color);
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: p.surface,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          HeroCard(
            color: color,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.verified_rounded, color: Colors.white),
                SizedBox(width: 8),
                Text('KUITANSI LUNAS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
              ]),
              const SizedBox(height: 12),
              Text(text.split('\n').skip(1).join('\n'),
                  style: const TextStyle(color: Colors.white, height: 1.5, fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => copyText(ctx, text, 'Kuitansi disalin.'),
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Salin'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: const Color(0xFF16A34A)),
                onPressed: () => openWhatsApp(ctx, text),
                icon: const Icon(Icons.share_rounded),
                label: const Text('WhatsApp'),
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
}

/// Anggota menandai sudah menyerahkan uang tunai; bendahara tinggal mengonfirmasi.
class CashHandoverSheet extends StatefulWidget {
  final String fundId;
  final List<Bill> bills;
  const CashHandoverSheet({super.key, required this.fundId, required this.bills});

  @override
  State<CashHandoverSheet> createState() => _CashHandoverSheetState();
}

class _CashHandoverSheetState extends State<CashHandoverSheet> {
  late final Set<String> _picked = {if (widget.bills.isNotEmpty) widget.bills.first.id};

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = context.pal;
    final total = widget.bills.where((b) => _picked.contains(b.id)).fold(0, (a, b) => a + b.amount);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Bayar tunai 💵', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Pilih tagihan yang uangnya sudah kamu serahkan. Bendahara akan mengonfirmasi setelah menerima uangnya.',
              style: TextStyle(color: p.muted, height: 1.4)),
          const SizedBox(height: 10),
          for (final b in widget.bills)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _picked.contains(b.id),
              onChanged: (v) => setState(() => v == true ? _picked.add(b.id) : _picked.remove(b.id)),
              title: Text(b.period, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${rp(b.amount)} · jatuh tempo ${fmtDate(b.due)}'),
            ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            onPressed: _picked.isEmpty
                ? null
                : () {
                    final r = s.submitPayment(fundId: widget.fundId, billIds: _picked.toList(), method: PayMethod.tunai, note: 'Diserahkan tunai');
                    Navigator.pop(context);
                    showResult(context, r);
                  },
            icon: const Icon(Icons.check_circle_rounded),
            label: Text(_picked.isEmpty ? 'Pilih tagihan dulu' : 'Tandai sudah bayar · ${rp(total)}', style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ]),
      ),
    );
  }
}


/// Tombol Bayar: kalau ada tagihan, bayar itu. Kalau sudah lunas semua,
/// tawarkan bayar di muka untuk minggu/bulan berikutnya.
/// Tombol "Bayar" di Beranda: pilih dulu kas mana yang mau dibayar
/// (kalau ikut lebih dari satu kas), lalu buka lembar bayar kas itu.
void payNow(BuildContext context, List<Bill> open) {
  final s = context.read<AppState>();
  final funds = s.myFunds.where((f) => f.mode != FundMode.bebas && s.recurringPlan(f.id) != null).toList();
  if (funds.isEmpty) {
    toast(context, 'Belum ada kas dengan iuran.');
    return;
  }
  if (funds.length == 1) {
    showQuickPay(context, funds.first.id);
    return;
  }
  List<Bill> openOf(Fund f) => s.openBillsOfMember(s.myMembership(f.id)!.id);
  // kas dengan tagihan terlambat / paling banyak tagihan di atas
  funds.sort((a, b) {
    final la = openOf(a).where((x) => s.statusOf(x) == BillStatus.overdue).length;
    final lb = openOf(b).where((x) => s.statusOf(x) == BillStatus.overdue).length;
    if (la != lb) return lb.compareTo(la);
    return openOf(b).length.compareTo(openOf(a).length);
  });
  final p = context.pal;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: p.surface,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Bayar kas yang mana? 💸', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Pilih kasnya dulu, nanti tinggal atur mau bayar berapa minggu.', style: TextStyle(color: p.muted, fontSize: 13)),
          const SizedBox(height: 14),
          for (final (i, f) in funds.indexed)
            Builder(builder: (_) {
              final list = openOf(f);
              final late = list.where((x) => s.statusOf(x) == BillStatus.overdue).length;
              final total = list.fold(0, (a, x) => a + x.amount);
              final c = Color(f.color);
              return FadeSlideIn(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PressScale(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        Navigator.pop(ctx);
                        showQuickPay(context, f.id);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(colors: [c, shiftHue(c, 28, lighten: 0.04)]),
                          boxShadow: [BoxShadow(color: fade(c, .3), blurRadius: 14, offset: const Offset(0, 6))],
                        ),
                        child: Row(children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(14)),
                            child: Icon(list.isEmpty ? Icons.fast_forward_rounded : Icons.bolt_rounded, color: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15.5)),
                              Text(
                                list.isEmpty
                                    ? 'Lunas semua · bisa bayar di muka'
                                    : '${list.length} tagihan${late > 0 ? ' · $late terlambat' : ''}',
                                style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                            ]),
                          ),
                          if (total > 0)
                            Text(rp(total), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
                          const SizedBox(width: 6),
                          const Icon(Icons.chevron_right_rounded, color: Colors.white),
                        ]),
                      ),
                    ),
                  ),
                ),
              );
            }),
        ]),
      ),
    ),
  );
}


/// Kalau ikut lebih dari satu kas, tanya dulu kas yang mana (supaya tidak asal ambil kas pertama).
void pickFundThen(BuildContext context, {required List<Fund> funds, required String title, required void Function(Fund) onPick}) {
  if (funds.isEmpty) {
    toast(context, 'Belum ada kas. Buat kas baru atau gabung dengan kode.');
    return;
  }
  if (funds.length == 1) {
    onPick(funds.first);
    return;
  }
  final p = context.pal;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: p.surface,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          for (final (i, f) in funds.indexed)
            FadeSlideIn(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PressScale(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Navigator.pop(ctx);
                      onPick(f);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(colors: [Color(f.color), shiftHue(Color(f.color), 28, lighten: 0.04)]),
                        boxShadow: [BoxShadow(color: fade(Color(f.color), .3), blurRadius: 14, offset: const Offset(0, 6))],
                      ),
                      child: Row(children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(13)),
                          child: Icon(fundIcon(f), color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15.5)),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: Colors.white),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    ),
  );
}
