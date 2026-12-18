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
import '../widgets/money_art.dart';
import '../widgets/motion.dart';
import 'activity_screen.dart';
import 'approvals_screen.dart';
import 'cash_checklist_screen.dart';
import 'compliance_screen.dart';
import 'fund_settings_screen.dart';
import 'join_requests_screen.dart';
import 'recap_screen.dart';
import 'pay_screen.dart';
import 'report_screen.dart';
import 'txn_form_screen.dart';
import 'verify_screen.dart';

class FundDetailScreen extends StatelessWidget {
  final String fundId;
  const FundDetailScreen({super.key, required this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(fundId);
    if (fund == null || fund.archived || s.myMembership(fundId) == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.lock_outline_rounded, text: 'Kas ini tidak tersedia untukmu.'));
    }
    final isTarget = fund.mode == FundMode.target;
    final tabs = <String>['Transaksi', 'Anggota', 'Laporan', if (isTarget) 'Target', 'Log audit'];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: p.bg,
          surfaceTintColor: Colors.transparent,
          title: Text(fund.name, style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (s.isOwner(fundId) && s.pendingJoins(fundId).isNotEmpty)
              IconButton(
                tooltip: 'Permintaan bergabung',
                icon: Badge(
                  label: Text('${s.pendingJoins(fundId).length}'),
                  child: const Icon(Icons.how_to_reg_rounded),
                ),
                onPressed: () => Navigator.push(context, pageRoute((_) => JoinRequestsScreen(fundId: fundId))),
              ),
            if (!s.isPersonal(fundId) || s.canManage(fundId))
              IconButton(tooltip: 'Undang anggota', icon: const Icon(Icons.person_add_alt_1_rounded), onPressed: () => showInvite(context, fund)),
            if (s.isOwner(fundId))
              IconButton(
                tooltip: 'Pengaturan kas',
                icon: const Icon(Icons.tune_rounded),
                onPressed: () => Navigator.push(context, pageRoute((_) => FundSettingsScreen(fundId: fundId))),
              ),
          ],
        ),
        body: Backdrop(
          child: NestedScrollView(
          headerSliverBuilder: (ctx, _) => [
            SliverToBoxAdapter(child: _Header(fund: fund)),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarDelegate(
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(12)),
                  labelColor: p.onPrimary,
                  unselectedLabelColor: p.muted,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 16),
                  tabs: [for (final t in tabs) Tab(text: t, height: 38)],
                ),
                fade(p.bg, 0.92),
              ),
            ),
          ],
          body: TabBarView(children: [
            _LedgerTab(fundId: fundId),
            _MembersTab(fundId: fundId),
            ReportTab(fundId: fundId),
            if (isTarget) TargetTab(fundId: fundId),
            AuditList(fundId: fundId),
          ]),
          ),
        ),
      ),
    );
  }
}

void showInvite(BuildContext context, Fund fund) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: context.pal.surface,
    builder: (ctx) => SafeArea(child: SingleChildScrollView(child: InviteCard(fundId: fund.id, inSheet: true))),
  );
}

/// Kartu undangan: kode besar, salin, bagikan WhatsApp, dan buat kode baru.
class InviteCard extends StatelessWidget {
  final String fundId;
  final bool inSheet;
  const InviteCard({super.key, required this.fundId, this.inSheet = false});

  Future<void> _regenerate(BuildContext context, AppState s, Fund fund) async {
    final ok = await confirm(
      context,
      title: 'Buat kode baru?',
      message: 'Kode lama ${fund.inviteCode} langsung tidak bisa dipakai lagi. Anggota yang sudah bergabung tetap aman.',
      ok: 'Buat kode baru',
    );
    if (!ok || !context.mounted) return;
    showResult(context, s.regenerateInviteCode(fundId));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
        final fund = s.fundById(fundId)!;
    final color = Color(fund.color);
    final manage = s.canManage(fundId);
    final text = 'Yuk gabung ke kas "${fund.name}" di aplikasi KASIN! 💸\nBuka KASIN → Gabung → masukkan kode: ${fund.inviteCode}';

    return Padding(
      padding: EdgeInsets.fromLTRB(inSheet ? 20 : 0, 0, inSheet ? 20 : 0, inSheet ? 20 : 12),
      child: HeroCard(
        color: color,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Colors.white.withAlpha(60), borderRadius: BorderRadius.circular(13)),
              child: const Icon(Icons.group_add_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ajak anggota baru', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                Text('Bagikan kode ini, teman tinggal ketik di menu Gabung.',
                    style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.3)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              transitionBuilder: (c, a) => ScaleTransition(
                scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                child: FadeTransition(opacity: a, child: c),
              ),
              child: FittedBox(
                key: ValueKey(fund.inviteCode),
                fit: BoxFit.scaleDown,
                child: SelectableText(fund.inviteCode,
                    style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: 10, color: color)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: PressScale(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white.withAlpha(56),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: () => copyText(context, fund.inviteCode, 'Kode disalin.'),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const FittedBox(child: Text('Salin', style: TextStyle(fontWeight: FontWeight.w800))),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PressScale(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: () => openWhatsApp(context, text),
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: const FittedBox(child: Text('WhatsApp', style: TextStyle(fontWeight: FontWeight.w800))),
                ),
              ),
            ),
          ]),
          if (manage) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 4, children: [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => _regenerate(context, s, fund),
                icon: const Icon(Icons.autorenew_rounded, size: 18),
                label: const Text('Buat kode baru', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () async {
                  final name = await askText(context, title: 'Nama anggota', hint: 'Contoh: Budi Santoso', ok: 'Tambah');
                  if (name == null || !context.mounted) return;
                  showResult(context, s.addGuest(fundId, name));
                },
                icon: const Icon(Icons.person_add_alt_rounded, size: 18),
                label: const Text('Tambah tanpa akun', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar bar;
  final Color color;
  _TabBarDelegate(this.bar, this.color);

  @override
  double get minExtent => 52;
  @override
  double get maxExtent => 52;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(color: color, child: bar);

  @override
  bool shouldRebuild(covariant _TabBarDelegate oldDelegate) => true;
}

class _Header extends StatelessWidget {
  final Fund fund;
  const _Header({required this.fund});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final color = Color(fund.color);
    final tplIcon = fundIcon(fund);
    final role = s.myRole(fund.id)!;
    final manage = s.canManage(fund.id);
    final approve = s.canApprove(fund.id);
    final personal = s.isPersonal(fund.id);
    final target = s.targetInfo(fund.id);
    final pendingIn = s.pendingIn(fund.id);
    final me = s.myMembership(fund.id)!;
    final myOpen = s.openBillsOfMember(me.id);
    final plan = s.recurringPlan(fund.id);
    void go(Widget w) => Navigator.push(context, pageRoute((_) => w));

    final iuran = <_Action>[
      if (fund.mode != FundMode.bebas)
        _Action(Icons.bolt_rounded, 'Bayar', p.primary, () => showQuickPay(context, fund.id), badge: myOpen.length),
      if (fund.mode == FundMode.bebas) _Action(Icons.savings_rounded, 'Setor', p.primary, () => go(PayScreen(fundId: fund.id))),
      if (!manage && plan != null) _Action(Icons.fast_forward_rounded, 'Bayar di muka', const Color(0xFF6D28D9), () => go(PayScreen(fundId: fund.id))),
      if (fund.mode != FundMode.bebas && plan != null)
        _Action(Icons.table_chart_rounded, 'Rekap iuran', const Color(0xFF7C3AED), () => go(RecapScreen(fundId: fund.id))),
      if (manage && fund.mode != FundMode.bebas)
        _Action(Icons.checklist_rounded, 'Absen bayar', const Color(0xFF16A34A), () => go(CashChecklistScreen(fundId: fund.id))),
      if (manage)
        _Action(Icons.fact_check_rounded, 'Verifikasi', kWarn, () => go(VerifyScreen(fundId: fund.id)), badge: s.pendingPayments(fund.id).length),
    ];
    final uang = <_Action>[
      if (manage) _Action(Icons.south_west_rounded, 'Pemasukan', kGood, () => go(TxnFormScreen(fundId: fund.id, kind: TxnFormKind.income))),
      if (manage) _Action(Icons.north_east_rounded, 'Pengeluaran', kBad, () => go(TxnFormScreen(fundId: fund.id, kind: TxnFormKind.expense))),
      _Action(Icons.payments_rounded, 'Minta dana', const Color(0xFFF97316), () => go(TxnFormScreen(fundId: fund.id, kind: TxnFormKind.advance))),
      if (!manage) _Action(Icons.receipt_long_rounded, 'Reimburse', const Color(0xFF059669), () => go(TxnFormScreen(fundId: fund.id, kind: TxnFormKind.reimburse))),
      if (approve || manage)
        _Action(Icons.how_to_vote_rounded, 'Persetujuan', kInfo, () => go(ApprovalsScreen(fundId: fund.id)), badge: s.decisionCount(fund.id)),
      if (!manage && !approve)
        _Action(Icons.how_to_vote_rounded, 'Pengajuan', kInfo, () => go(ApprovalsScreen(fundId: fund.id))),
    ];
    final orang = <_Action>[
      if (manage) _Action(Icons.group_add_rounded, 'Undang', const Color(0xFFDB2777), () => showInvite(context, fund)),
      if (s.isOwner(fund.id) && s.pendingJoins(fund.id).isNotEmpty)
        _Action(Icons.how_to_reg_rounded, 'Permintaan', const Color(0xFF0EA5E9), () => go(JoinRequestsScreen(fundId: fund.id)),
            badge: s.pendingJoins(fund.id).length),
      _Action(Icons.auto_awesome_rounded, 'Rapor', const Color(0xFFF97316), () => go(RaporScreen(fundId: fund.id))),
      if (manage && fund.mode != FundMode.bebas)
        _Action(Icons.grid_view_rounded, 'Kepatuhan', const Color(0xFF0284C7), () => go(ComplianceScreen(fundId: fund.id))),
    ];
    final groups = <(String, IconData, Color, List<_Action>)>[
      if (iuran.isNotEmpty) ('Iuran', Icons.savings_rounded, const Color(0xFF7C3AED), iuran),
      if (uang.isNotEmpty) ('Uang masuk & keluar', Icons.swap_vert_rounded, kGood, uang),
      if (orang.isNotEmpty) ('Anggota', Icons.groups_rounded, const Color(0xFFDB2777), orang),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
FadeSlideIn(child: HeroCard(
          color: color,
          child: Stack(clipBehavior: Clip.none, children: [
            const Positioned(left: -30, right: -30, top: -30, bottom: -30, child: MoneyRain(opacity: 0.22, count: 9)),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: Colors.white.withAlpha(51), borderRadius: BorderRadius.circular(11)),
                child: Icon(tplIcon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${fundTypeLabel(fund)} · ${plan == null ? fund.mode.label : '${rp(plan.amount)}${plan.freq.per}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withAlpha(230), fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white.withAlpha(56), borderRadius: BorderRadius.circular(20)),
                child: Text(role.label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 16),
            Text('Saldo saat ini', style: TextStyle(color: Colors.white.withAlpha(220), fontSize: 13)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AnimatedMoney(s.balance(fund.id), style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900, letterSpacing: -0.8)),
            ),
            if (pendingIn > 0) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: Colors.white.withAlpha(46), borderRadius: BorderRadius.circular(20)),
                child: Text('+${rp(pendingIn)} menunggu verifikasi',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
            if (target != null) ...[
              const SizedBox(height: 14),
              ProgressBar(value: target.progress, color: Colors.white, background: Colors.white.withAlpha(64)),
              const SizedBox(height: 6),
              Text('${(target.progress * 100).round()}% dari ${rp(target.target)} · ${target.daysLeft} hari lagi',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (manage || !personal)
                _HeroChip(icon: Icons.qr_code_rounded, label: 'Kode ${fund.inviteCode}', onTap: () => showInvite(context, fund)),
              _HeroChip(icon: Icons.people_alt_rounded, label: '${s.membersOf(fund.id).length} anggota'),
              if (myOpen.isNotEmpty) _HeroChip(icon: Icons.receipt_long_rounded, label: '${myOpen.length} tagihanmu', onTap: () => showQuickPay(context, fund.id)),
            ]),
          ]),
          ]),
        )),
        const SizedBox(height: 14),
        if (manage && plan != null && plan.countFrom == null && s.txns.any((t) => t.fundId == fund.id && t.source == 'saldo_awal' && !t.corrected)) ...[
          FadeSlideIn(
            child: Pulse(
              scale: 1.02,
              child: Panel(
                color: fade(kGood, .12),
                onTap: () => go(RecapScreen(fundId: fund.id, openHistory: true)),
                child: Row(children: [
                  const IconTile(Icons.savings_rounded, color: kGood, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Saldo awal ${rp(s.txns.where((t) => t.fundId == fund.id && t.source == 'saldo_awal' && !t.corrected).fold(0, (a, t) => a + t.amount))} untuk iuran sampai minggu apa?',
                          style: const TextStyle(fontWeight: FontWeight.w900)),
                      Text('Atur sekali, minggu-minggu lama langsung tercatat lunas di rekap.', style: TextStyle(color: p.muted, fontSize: 12.5)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: kGood),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        for (final (gi, g) in groups.indexed) ...[
          Padding(
            padding: EdgeInsets.only(top: gi == 0 ? 0 : 14, bottom: 8, left: 2),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(color: fade(g.$3, .14), borderRadius: BorderRadius.circular(9)),
                child: Icon(g.$2, size: 15, color: g.$3),
              ),
              const SizedBox(width: 8),
              Text(g.$1, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: p.ink)),
              const SizedBox(width: 10),
              Expanded(child: Container(height: 1.2, decoration: BoxDecoration(gradient: LinearGradient(colors: [fade(g.$3, .4), fade(g.$3, 0)])))),
            ]),
          ),
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth < 300 ? 3 : (c.maxWidth >= 600 ? 6 : 4);
            final w = (c.maxWidth - (cols - 1) * 10) / cols;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final (i, a) in g.$4.indexed)
                SizedBox(width: w, child: FadeSlideIn(index: gi * 3 + i + 1, child: _ActionButton(action: a, wide: w >= 170))),
            ]);
          }),
        ],
        if (fund.description.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(children: [
            Icon(Icons.format_quote_rounded, size: 18, color: color),
            const SizedBox(width: 6),
            Expanded(child: Text(fund.description, style: TextStyle(color: p.muted, fontSize: 13, fontStyle: FontStyle.italic))),
          ]),
        ],
      ]),
    );
  }
}

class _Action {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final int badge;
  _Action(this.icon, this.label, this.color, this.onTap, {this.badge = 0});
}

class _ActionButton extends StatelessWidget {
  final _Action action;
  final bool wide;
  const _ActionButton({required this.action, this.wide = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = action.color;
    final tile = Container(
      width: wide ? 46 : 42,
      height: wide ? 46 : 42,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        gradient: LinearGradient(colors: [c, shiftHue(c, 28, lighten: 0.06)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: [BoxShadow(color: fade(c, 0.35), blurRadius: 12, offset: const Offset(0, 6), spreadRadius: -4)],
      ),
      child: Icon(action.icon, color: Colors.white, size: 21),
    );
    final badged = Badge(
      isLabelVisible: action.badge > 0,
      label: Text('${action.badge}'),
      backgroundColor: kBad,
      textColor: Colors.white,
      child: tile,
    );
    return Panel(
      padding: wide ? const EdgeInsets.symmetric(vertical: 12, horizontal: 14) : const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      onTap: action.onTap,
      child: wide
          ? Row(children: [
              badged,
              const SizedBox(width: 12),
              Expanded(
                child: Text(action.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              ),
              Icon(Icons.chevron_right_rounded, color: p.muted),
            ])
          : Column(children: [
              badged,
              const SizedBox(height: 7),
              Text(action.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
            ]),
    );
  }
}

class _HeroChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _HeroChip({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(color: Colors.white.withAlpha(50), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: Colors.white),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
      ]),
    );
    if (onTap == null) return chip;
    return PressScale(child: GestureDetector(onTap: onTap, child: chip));
  }
}

// ================================================================ Transaksi

String sourceLabel(String source) => switch (source) {
      'payment' => 'Pembayaran iuran',
      'expense' => 'Pengeluaran',
      'reimburse' => 'Reimburse anggota',
      'koreksi' => 'Transaksi koreksi',
      'saldo_awal' => 'Saldo awal (sebelum pakai KASIN)',
      'advance' => 'Dana di muka',
      'advance_return' => 'Sisa dana di muka dikembalikan',
      _ => 'Pemasukan lain',
    };

class _LedgerTab extends StatefulWidget {
  final String fundId;
  const _LedgerTab({required this.fundId});

  @override
  State<_LedgerTab> createState() => _LedgerTabState();
}

class _LedgerTabState extends State<_LedgerTab> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    if (!s.canSeeLedger(widget.fundId)) {
      final me = s.myMembership(widget.fundId)!;
      final mine = s.paymentsOfMember(me.id);
      return ListView(padding: const EdgeInsets.all(20), children: [
        Panel(
          color: p.tint(kWarn),
          border: false,
          child: const Text('Rincian transaksi kas ini hanya terlihat oleh pengurus. Kamu tetap bisa melihat saldo, laporan, dan pembayaranmu sendiri.'),
        ),
        const SectionTitle('Pembayaranku'),
        for (final pay in mine)
          ListTile(
            title: Text(rp(pay.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${pay.method.label} · ${fmtDate(pay.createdAt)}', style: TextStyle(color: p.muted)),
            trailing: Pill(
              pay.status == PayStatus.approved ? 'Diterima' : (pay.status == PayStatus.pending ? 'Menunggu' : 'Ditolak'),
              color: pay.status == PayStatus.approved ? kGood : (pay.status == PayStatus.pending ? kWarn : kBad),
            ),
          ),
        if (mine.isEmpty) const EmptyState(icon: Icons.payments_rounded, text: 'Belum ada pembayaran.'),
      ]);
    }
    var list = s.txnsOf(widget.fundId);
    if (_filter == 1) list = list.where((t) => t.dir == TxnDir.masuk).toList();
    if (_filter == 2) list = list.where((t) => t.dir == TxnDir.keluar).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      children: [
        chipsWrap([
          for (final (i, label) in [(0, 'Semua'), (1, 'Masuk'), (2, 'Keluar')])
            ChoiceChip(
              label: Text(label),
              selected: _filter == i,
              showCheckmark: false,
              selectedColor: p.soft,
              labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _filter == i ? p.primaryText : p.muted),
              side: BorderSide(color: _filter == i ? p.primary : p.line),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              onSelected: (_) => setState(() => _filter = i),
            ),
        ]),
        const SizedBox(height: 10),
        if (list.isEmpty) const EmptyState(icon: Icons.receipt_long_rounded, text: 'Belum ada transaksi.'),
        if (list.isNotEmpty)
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [for (final t in list) TxnTile(txn: t)]),
          ),
      ],
    );
  }
}

class TxnTile extends StatelessWidget {
  final Txn txn;
  const TxnTile({super.key, required this.txn});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = context.pal;
    final t = txn;
    final inFlow = t.dir == TxnDir.masuk;
    final color = inFlow ? kGood : kBad;
    return ListTile(
      leading: IconTile(inFlow ? Icons.south_west_rounded : Icons.north_east_rounded, color: color, size: 40),
      title: Text(
        t.note.isEmpty ? t.category : t.note,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(decoration: t.corrected ? TextDecoration.lineThrough : null, fontSize: 14, fontWeight: FontWeight.w700),
      ),
      subtitle: Row(children: [
        Flexible(child: Text('${t.category} · ${fmtDate(t.date)}', style: TextStyle(fontSize: 12, color: p.muted))),
        if (t.corrected) ...[const SizedBox(width: 6), Pill('Dikoreksi', color: p.muted)],
        if (t.correctionOf != null) ...[const SizedBox(width: 6), const Pill('Koreksi', color: kWarn)],
        if (t.proofPath != null) ...[const SizedBox(width: 6), Icon(Icons.attach_file_rounded, size: 14, color: p.muted)],
      ]),
      trailing: Text('${inFlow ? '+' : '-'}${rp(t.amount)}', style: TextStyle(color: color, fontWeight: FontWeight.w800)),
      onTap: () => showTxnSheet(context, s, t),
    );
  }
}

void showTxnSheet(BuildContext context, AppState s, Txn t) {
  final p = context.pal;
  final inFlow = t.dir == TxnDir.masuk;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: p.surface,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(sourceLabel(t.source), style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          Text('${inFlow ? '+' : '-'}${rp(t.amount)}',
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: inFlow ? kGood : kBad, letterSpacing: -0.5)),
          const SizedBox(height: 12),
          _kv(ctx, 'Keterangan', t.note.isEmpty ? '-' : t.note),
          _kv(ctx, 'Kategori', t.category),
          _kv(ctx, 'Tanggal', fmtDateLong(t.date)),
          _kv(ctx, 'Dicatat oleh', '${s.userName(t.createdBy)} · ${fmtDateTime(t.createdAt)}'),
          if (t.corrected) _kv(ctx, 'Status', 'Sudah dibalik dengan transaksi koreksi'),
          if (t.proofPath != null) ...[
            const SizedBox(height: 12),
            Text('Bukti', style: TextStyle(color: p.muted, fontSize: 12)),
            const SizedBox(height: 6),
            ProofThumb(t.proofPath, size: 140),
          ],
          if (s.canManage(t.fundId) && !t.corrected && t.correctionOf == null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.undo_rounded),
              label: const Text('Buat transaksi koreksi'),
              onPressed: () async {
                final reason = await askText(ctx, title: 'Alasan koreksi', hint: 'Contoh: nominal salah ketik', ok: 'Koreksi');
                if (reason == null || !ctx.mounted) return;
                final r = s.correctTxn(t.id, reason);
                showResult(ctx, r);
                Navigator.pop(ctx);
              },
            ),
            const SizedBox(height: 6),
            Text('Transaksi tidak dihapus. Sistem membuat transaksi pembalik agar riwayat tetap utuh.',
                style: TextStyle(color: p.muted, fontSize: 12)),
          ],
        ]),
      ),
    ),
  );
}

Widget _kv(BuildContext context, String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 110, child: Text(k, style: TextStyle(color: context.pal.muted))),
        Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
    );

// ================================================================ Anggota

class _MembersTab extends StatelessWidget {
  final String fundId;
  const _MembersTab({required this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final manage = s.canManage(fundId);
    final fund = s.fundById(fundId)!;
    final board = s.leaderboard(fundId);
    final me = s.myMembership(fundId)!;
    final showStreak = fund.mode != FundMode.bebas;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      children: [
        if (manage) FadeSlideIn(child: InviteCard(fundId: fundId)),
        if (showStreak) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Diurutkan dari streak tepat waktu tertinggi', style: TextStyle(color: p.muted, fontSize: 12.5)),
          ),
        ],
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final (m, st) in board)
              Builder(builder: (context) {
                final arrears = s.arrearsOf(m.id);
                final open = s.openBillsOfMember(m.id).length;
                final status = arrears > 0 ? 'Tunggakan ${rp(arrears)}' : (open > 0 ? '$open tagihan berjalan' : 'Lancar');
                return ListTile(
                  leading: Avatar(m.displayName, color: m.isGuest ? p.muted : null, radius: 20),
                  title: Text(m.displayName + (m.id == me.id ? ' (kamu)' : ''), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: Text(
                    '${m.isGuest ? 'Tanpa akun · ' : ''}$status${showStreak ? ' · ${st.level}' : ''}',
                    style: TextStyle(color: arrears > 0 ? kBad : p.muted, fontSize: 12),
                  ),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (showStreak) ...[StreakChip(st.streak, compact: true), const SizedBox(width: 6)],
                    RolePill(m.role),
                    if (manage && m.role != Role.owner && m.id != me.id) ...[
                      const SizedBox(width: 2),
                      Icon(Icons.more_vert_rounded, color: p.muted, size: 20),
                    ],
                  ]),
                  onTap: manage || s.isOwner(fundId)
                      ? () => showModalBottomSheet(
                            context: context,
                            showDragHandle: true,
                            isScrollControlled: true,
                            backgroundColor: p.surface,
                            builder: (_) => MemberSheet(membershipId: m.id),
                          )
                      : null,
                );
              }),
          ]),
        ),
        if (me.role != Role.owner) ...[
          const SizedBox(height: 24),
          TextButton.icon(
            icon: const Icon(Icons.logout_rounded, color: kBad),
            label: const Text('Keluar dari kas ini', style: TextStyle(color: kBad)),
            onPressed: () async {
              final ok = await confirm(context, title: 'Keluar dari kas?', message: 'Tunggakanmu tetap tercatat.', ok: 'Keluar', danger: true);
              if (!ok || !context.mounted) return;
              final r = s.leaveFund(fundId);
              showResult(context, r);
              if (r.ok) Navigator.pop(context);
            },
          ),
        ],
      ],
    );
  }
}

class MemberSheet extends StatelessWidget {
  final String membershipId;
  const MemberSheet({super.key, required this.membershipId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final m0 = s.membershipById(membershipId);
    if (m0 == null) return const SizedBox(height: 80); // baru saja dihapus
    final m = m0;
    final manage = s.canManage(m.fundId);
    final owner = s.isOwner(m.fundId);
    final isMe = s.myMembership(m.fundId)?.id == m.id;
    final open = s.openBillsOfMember(m.id);
    final total = open.fold(0, (a, b) => a + b.amount);
    final st = s.statsOf(m.id);
    final phone = s.phoneOf(m.id);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Row(children: [
              Avatar(m.displayName, radius: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.displayName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(m.isGuest ? 'Anggota tanpa akun' : (s.userById(m.userId!)?.email ?? ''), style: TextStyle(color: p.muted)),
                ]),
              ),
              RolePill(m.role),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: StatBox(label: 'Streak', value: '${st.streak}x', icon: Icons.local_fire_department_rounded, color: const Color(0xFFF97316))),
              const SizedBox(width: 8),
              Expanded(child: StatBox(label: 'Tepat waktu', value: '${st.onTime}', icon: Icons.check_circle_rounded, color: kGood)),
              const SizedBox(width: 8),
              Expanded(child: StatBox(label: 'Level', value: st.level, icon: Icons.military_tech_rounded)),
            ]),
            if (!m.active) const Padding(padding: EdgeInsets.only(top: 12), child: Pill('Sudah keluar', color: Color(0xFF8B7A86))),
            if (owner && !isMe && !m.isGuest && m.role != Role.owner && m.active) ...[
              const SectionTitle('Peran'),
              chipsWrap([
                for (final r in [Role.member, Role.approver, Role.treasurer])
                  ChoiceChip(
                    label: Text(r.label),
                    selected: m.role == r,
                    showCheckmark: false,
                    selectedColor: p.soft,
                    onSelected: (_) => showResult(context, s.setRole(m.id, r)),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: const Text('Jadikan pemilik'),
                  onPressed: () async {
                    final ok = await confirm(context,
                        title: 'Serahkan kepemilikan?', message: '${m.displayName} menjadi pemilik dan kamu menjadi bendahara.', ok: 'Serahkan');
                    if (ok && context.mounted) showResult(context, s.setRole(m.id, Role.owner));
                  },
                ),
              ]),
            ],
            SectionTitle('Tagihan terbuka', trailing: Text(rp(total), style: const TextStyle(fontWeight: FontWeight.w800))),
            if (open.isEmpty) Text('Tidak ada tagihan terbuka.', style: TextStyle(color: p.muted)),
            for (final b in open)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${b.period} · ${rp(b.amount)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: Text('Jatuh tempo ${fmtDate(b.due)}', style: TextStyle(color: p.muted, fontSize: 12)),
                trailing: manage
                    ? PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'cash') {
                            showResult(context, s.recordCash(fundId: m.fundId, membershipId: m.id, billIds: [b.id]));
                          } else {
                            final reason = await askText(context, title: 'Alasan dispensasi', hint: 'Contoh: cuti kuliah', ok: 'Bebaskan');
                            if (reason != null && context.mounted) showResult(context, s.waiveBill(b.id, reason));
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'cash', child: Text('Catat lunas (tunai)')),
                          PopupMenuItem(value: 'waive', child: Text('Bebaskan tagihan')),
                        ],
                        child: BillPill(s.statusOf(b)),
                      )
                    : BillPill(s.statusOf(b)),
              ),
            if (manage && open.isNotEmpty) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                icon: const Icon(Icons.chat_rounded),
                label: const Text('Ingatkan lewat WhatsApp', style: TextStyle(fontWeight: FontWeight.w800)),
                onPressed: () => showReminderSheet(context, m.id),
              ),
              if (open.length > 1) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  icon: const Icon(Icons.payments_rounded),
                  label: Text('Catat semua lunas tunai ${rp(total)}'),
                  onPressed: () => showResult(context, s.recordCash(fundId: m.fundId, membershipId: m.id, billIds: open.map((b) => b.id).toList())),
                ),
              ],
            ],
            if (manage) ...[
              const SectionTitle('Kontak'),
              Panel(
                onTap: () async {
                  final v = await askText(context,
                      title: 'Nomor WhatsApp', hint: '08xxxxxxxxxx', ok: 'Simpan', initial: m.phone, mustFill: false, keyboard: TextInputType.phone);
                  if (v != null && context.mounted) showResult(context, s.setMemberPhone(m.id, v));
                },
                child: Row(children: [
                  IconTile(Icons.phone_rounded, color: const Color(0xFF16A34A), size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(phone == null ? 'Tambahkan nomor WhatsApp' : '+$phone',
                        style: TextStyle(fontWeight: FontWeight.w700, color: phone == null ? p.muted : p.ink)),
                  ),
                  Icon(Icons.edit_rounded, color: p.muted, size: 18),
                ]),
              ),
            ],
            if (manage && !isMe && m.role != Role.owner && m.active) ...[
              const SizedBox(height: 16),
              TextButton.icon(
                icon: const Icon(Icons.person_remove_rounded, color: kBad),
                label: const Text('Keluarkan dari kas', style: TextStyle(color: kBad)),
                onPressed: () async {
                  final ok = await confirm(context,
                      title: 'Keluarkan ${m.displayName}?',
                      message: 'Tagihan berikutnya tidak dibuat lagi. Riwayat pembayaran dan tunggakan lama tetap tercatat.',
                      ok: 'Keluarkan',
                      danger: true);
                  if (!ok || !context.mounted) return;
                  final r = s.removeMember(m.id);
                  showResult(context, r);
                  Navigator.pop(context);
                },
              ),
              if (s.canDeleteMember(m.id))
                TextButton.icon(
                  icon: const Icon(Icons.delete_forever_rounded, color: kBad),
                  label: const Text('Hapus permanen (salah tambah / belum pernah bayar)', style: TextStyle(color: kBad)),
                  onPressed: () async {
                    final ok = await confirm(context,
                        title: 'Hapus ${m.displayName} permanen?',
                        message: 'Anggota ini dan semua tagihannya hilang dari kas. Tidak bisa dibatalkan.',
                        ok: 'Hapus',
                        danger: true);
                    if (!ok || !context.mounted) return;
                    final r = s.deleteMember(m.id);
                    showResult(context, r);
                    if (r.ok) Navigator.pop(context);
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}
