import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/templates.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'activity_screen.dart';
import 'approvals_screen.dart';
import 'compliance_screen.dart';
import 'fund_settings_screen.dart';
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
    final fund = s.fundById(fundId);
    if (fund == null || fund.archived || s.myMembership(fundId) == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.lock_outline, text: 'Kas ini tidak tersedia untukmu.'));
    }
    final isTarget = fund.mode == FundMode.target;
    final tabs = <String>['Transaksi', 'Anggota', 'Laporan', if (isTarget) 'Target', 'Log audit'];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(fund.name),
          backgroundColor: kBackground,
          actions: [
            if (!s.isPersonal(fundId) || s.canManage(fundId))
              IconButton(tooltip: 'Undang anggota', icon: const Icon(Icons.person_add_alt_1_outlined), onPressed: () => showInvite(context, fund)),
            if (s.isOwner(fundId))
              IconButton(
                tooltip: 'Pengaturan kas',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FundSettingsScreen(fundId: fundId))),
              ),
          ],
        ),
        body: NestedScrollView(
          headerSliverBuilder: (ctx, _) => [
            SliverToBoxAdapter(child: _Header(fund: fund)),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarDelegate(TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [for (final t in tabs) Tab(text: t)],
              )),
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
    );
  }
}

void showInvite(BuildContext context, Fund fund) {
  final text = 'Yuk gabung ke kas "${fund.name}" di aplikasi KASIN. Masukkan kode: ${fund.inviteCode}';
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Kode undangan', style: TextStyle(color: kMuted)),
          const SizedBox(height: 8),
          SelectableText(fund.inviteCode, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: 8)),
          const SizedBox(height: 8),
          const Text('Bagikan kode ini. Anggota memasukkannya di menu Kas > Gabung dengan kode.', textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => copyText(ctx, fund.inviteCode, 'Kode disalin.'),
                icon: const Icon(Icons.copy),
                label: const Text('Salin'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => openWhatsApp(ctx, text),
                icon: const Icon(Icons.share),
                label: const Text('WhatsApp'),
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar bar;
  _TabBarDelegate(this.bar);

  @override
  double get minExtent => bar.preferredSize.height;
  @override
  double get maxExtent => bar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(color: kBackground, child: bar);

  @override
  bool shouldRebuild(covariant _TabBarDelegate oldDelegate) => true;
}

class _Header extends StatelessWidget {
  final Fund fund;
  const _Header({required this.fund});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final color = Color(fund.color);
    final tpl = templateOf(fund.template);
    final role = s.myRole(fund.id)!;
    final manage = s.canManage(fund.id);
    final personal = s.isPersonal(fund.id);
    final target = s.targetInfo(fund.id);
    final pendingIn = s.pendingIn(fund.id);
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    final actions = <_Action>[
      if (fund.mode != FundMode.bebas || !personal) _Action(Icons.payments_outlined, fund.mode == FundMode.bebas ? 'Setor' : 'Bayar', () => go(PayScreen(fundId: fund.id))),
      if (manage) _Action(Icons.south_west, 'Pemasukan', () => go(TxnFormScreen(fundId: fund.id, kind: TxnFormKind.income))),
      if (manage) _Action(Icons.north_east, 'Pengeluaran', () => go(TxnFormScreen(fundId: fund.id, kind: TxnFormKind.expense))),
      if (manage && !personal) _Action(Icons.fact_check_outlined, 'Verifikasi', () => go(VerifyScreen(fundId: fund.id)), badge: s.pendingPayments(fund.id).length),
      if (!personal) _Action(Icons.how_to_vote_outlined, 'Persetujuan', () => go(ApprovalsScreen(fundId: fund.id)), badge: s.decisionCount(fund.id)),
      if (manage && fund.mode != FundMode.bebas && !personal) _Action(Icons.grid_view_rounded, 'Kepatuhan', () => go(ComplianceScreen(fundId: fund.id))),
      if (!manage && !personal) _Action(Icons.receipt_long_outlined, 'Reimburse', () => go(TxnFormScreen(fundId: fund.id, kind: TxnFormKind.reimburse))),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(tpl.icon, color: Colors.white70, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text('${fund.mode.label} · ${s.membersOf(fund.id).length} anggota', style: const TextStyle(color: Colors.white70, fontSize: 12))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                child: Text(role.label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ),
            ]),
            const SizedBox(height: 14),
            const Text('Saldo saat ini', style: TextStyle(color: Colors.white70)),
            Text(rp(s.balance(fund.id)), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
            if (pendingIn > 0)
              Text('+ ${rp(pendingIn)} menunggu verifikasi', style: const TextStyle(color: Colors.white70, fontSize: 12)),
            if (target != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: target.progress, minHeight: 8, color: Colors.white, backgroundColor: Colors.white24),
              ),
              const SizedBox(height: 6),
              Text('Terkumpul ${rp(target.collected)} dari ${rp(target.target)} · ${target.daysLeft} hari lagi',
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
            ],
            if (fund.description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(fund.description, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, c) {
          final w = (c.maxWidth - 3 * 8) / 4;
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in actions) SizedBox(width: w, child: _ActionButton(action: a, color: color)),
          ]);
        }),
      ]),
    );
  }
}

class _Action {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  _Action(this.icon, this.label, this.onTap, {this.badge = 0});
}

class _ActionButton extends StatelessWidget {
  final _Action action;
  final Color color;
  const _ActionButton({required this.action, required this.color});

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      onTap: action.onTap,
      child: Column(children: [
        Badge(
          isLabelVisible: action.badge > 0,
          label: Text('${action.badge}'),
          child: Icon(action.icon, color: color),
        ),
        const SizedBox(height: 6),
        Text(action.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

// ================================================================ Transaksi

String sourceLabel(String source) => switch (source) {
      'payment' => 'Pembayaran iuran',
      'expense' => 'Pengeluaran',
      'reimburse' => 'Reimburse anggota',
      'koreksi' => 'Transaksi koreksi',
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
    if (!s.canSeeLedger(widget.fundId)) {
      final me = s.myMembership(widget.fundId)!;
      final mine = s.paymentsOfMember(me.id);
      return ListView(padding: const EdgeInsets.all(16), children: [
        Panel(
          color: fade(kWarn, 0.08),
          child: const Text('Rincian transaksi kas ini hanya terlihat oleh pengurus. Kamu tetap bisa melihat saldo, laporan, dan pembayaranmu sendiri.'),
        ),
        const SectionTitle('Pembayaranku'),
        for (final p in mine)
          ListTile(
            title: Text(rp(p.amount)),
            subtitle: Text('${p.method.label} · ${fmtDate(p.createdAt)}'),
            trailing: Pill(
              p.status == PayStatus.approved ? 'Diterima' : (p.status == PayStatus.pending ? 'Menunggu' : 'Ditolak'),
              color: p.status == PayStatus.approved ? kGood : (p.status == PayStatus.pending ? kWarn : kBad),
            ),
          ),
        if (mine.isEmpty) const EmptyState(icon: Icons.payments_outlined, text: 'Belum ada pembayaran.'),
      ]);
    }
    var list = s.txnsOf(widget.fundId);
    if (_filter == 1) list = list.where((t) => t.dir == TxnDir.masuk).toList();
    if (_filter == 2) list = list.where((t) => t.dir == TxnDir.keluar).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        chipsWrap([
          for (final (i, label) in [(0, 'Semua'), (1, 'Masuk'), (2, 'Keluar')])
            ChoiceChip(label: Text(label), selected: _filter == i, onSelected: (_) => setState(() => _filter = i)),
        ]),
        const SizedBox(height: 8),
        if (list.isEmpty) const EmptyState(icon: Icons.receipt_long_outlined, text: 'Belum ada transaksi.'),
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
    final t = txn;
    final inFlow = t.dir == TxnDir.masuk;
    final color = inFlow ? kGood : kBad;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: fade(color, 0.1),
        child: Icon(inFlow ? Icons.south_west : Icons.north_east, color: color, size: 18),
      ),
      title: Text(
        t.note.isEmpty ? t.category : t.note,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(decoration: t.corrected ? TextDecoration.lineThrough : null, fontSize: 14),
      ),
      subtitle: Row(children: [
        Flexible(child: Text('${t.category} · ${fmtDate(t.date)}', style: const TextStyle(fontSize: 12))),
        if (t.corrected) ...[const SizedBox(width: 6), const Pill('Dikoreksi', color: kMuted)],
        if (t.correctionOf != null) ...[const SizedBox(width: 6), const Pill('Koreksi', color: kWarn)],
        if (t.proofPath != null) ...[const SizedBox(width: 6), const Icon(Icons.attach_file, size: 14, color: kMuted)],
      ]),
      trailing: Text('${inFlow ? '+' : '-'}${rp(t.amount)}', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
      onTap: () => showTxnSheet(context, s, t),
    );
  }
}

void showTxnSheet(BuildContext context, AppState s, Txn t) {
  final inFlow = t.dir == TxnDir.masuk;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(sourceLabel(t.source), style: const TextStyle(color: kMuted)),
          Text('${inFlow ? '+' : '-'}${rp(t.amount)}',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: inFlow ? kGood : kBad)),
          const SizedBox(height: 12),
          _kv('Keterangan', t.note.isEmpty ? '-' : t.note),
          _kv('Kategori', t.category),
          _kv('Tanggal', fmtDateLong(t.date)),
          _kv('Dicatat oleh', '${s.userName(t.createdBy)} · ${fmtDateTime(t.createdAt)}'),
          if (t.corrected) _kv('Status', 'Sudah dibalik dengan transaksi koreksi'),
          const SizedBox(height: 12),
          if (t.proofPath != null) ...[
            const Text('Bukti', style: TextStyle(color: kMuted, fontSize: 12)),
            const SizedBox(height: 6),
            ProofThumb(t.proofPath, size: 140),
          ],
          if (s.canManage(t.fundId) && !t.corrected && t.correctionOf == null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.undo),
              label: const Text('Buat transaksi koreksi'),
              onPressed: () async {
                final reason = await askText(ctx, title: 'Alasan koreksi', hint: 'Contoh: nominal salah ketik', ok: 'Koreksi');
                if (reason == null || !ctx.mounted) return;
                final r = s.correctTxn(t.id, reason);
                showResult(ctx, r);
                Navigator.pop(ctx);
              },
            ),
            const Text('Transaksi tidak dihapus. Sistem membuat transaksi pembalik agar riwayat tetap utuh.',
                style: TextStyle(color: kMuted, fontSize: 12)),
          ],
        ]),
      ),
    ),
  );
}

Widget _kv(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 110, child: Text(k, style: const TextStyle(color: kMuted))),
        Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w500))),
      ]),
    );

// ================================================================ Anggota

class _MembersTab extends StatelessWidget {
  final String fundId;
  const _MembersTab({required this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final manage = s.canManage(fundId);
    final members = s.membersOf(fundId);
    final me = s.myMembership(fundId)!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (manage)
          OutlinedButton.icon(
            icon: const Icon(Icons.person_add_outlined),
            label: const Text('Tambah anggota tanpa akun'),
            onPressed: () async {
              final name = await askText(context, title: 'Nama anggota', hint: 'Contoh: Budi Santoso', ok: 'Tambah');
              if (name == null || !context.mounted) return;
              showResult(context, s.addGuest(fundId, name));
            },
          ),
        const SizedBox(height: 8),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final m in members)
              Builder(builder: (context) {
                final arrears = s.arrearsOf(m.id);
                final open = s.openBillsOfMember(m.id).length;
                return ListTile(
                  leading: Avatar(m.displayName, color: m.isGuest ? kMuted : null),
                  title: Text(m.displayName + (m.id == me.id ? ' (kamu)' : '')),
                  subtitle: Text(
                    m.isGuest
                        ? 'Tanpa akun · ${arrears > 0 ? 'tunggakan ${rp(arrears)}' : (open > 0 ? '$open tagihan berjalan' : 'lancar')}'
                        : (arrears > 0 ? 'Tunggakan ${rp(arrears)}' : (open > 0 ? '$open tagihan berjalan' : 'Lancar')),
                    style: TextStyle(color: arrears > 0 ? kBad : null),
                  ),
                  trailing: RolePill(m.role),
                  onTap: manage || s.isOwner(fundId)
                      ? () => showModalBottomSheet(
                            context: context,
                            showDragHandle: true,
                            isScrollControlled: true,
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
            icon: const Icon(Icons.logout, color: kBad),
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
    final m = s.membershipById(membershipId)!;
    final manage = s.canManage(m.fundId);
    final owner = s.isOwner(m.fundId);
    final isMe = s.myMembership(m.fundId)?.id == m.id;
    final open = s.openBillsOfMember(m.id);
    final total = open.fold(0, (a, b) => a + b.amount);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Row(children: [
              Avatar(m.displayName, radius: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.displayName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text(m.isGuest ? 'Anggota tanpa akun' : (s.userById(m.userId!)?.email ?? ''), style: const TextStyle(color: kMuted)),
                ]),
              ),
              RolePill(m.role),
            ]),
            if (!m.active) const Padding(padding: EdgeInsets.only(top: 12), child: Pill('Sudah keluar', color: kMuted)),
            if (owner && !isMe && !m.isGuest && m.role != Role.owner && m.active) ...[
              const SectionTitle('Peran'),
              chipsWrap([
                for (final r in [Role.member, Role.approver, Role.treasurer])
                  ChoiceChip(
                    label: Text(r.label),
                    selected: m.role == r,
                    onSelected: (_) => showResult(context, s.setRole(m.id, r)),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.swap_horiz, size: 18),
                  label: const Text('Jadikan pemilik'),
                  onPressed: () async {
                    final ok = await confirm(context,
                        title: 'Serahkan kepemilikan?',
                        message: '${m.displayName} menjadi pemilik dan kamu menjadi bendahara.',
                        ok: 'Serahkan');
                    if (ok && context.mounted) showResult(context, s.setRole(m.id, Role.owner));
                  },
                ),
              ]),
            ],
            SectionTitle('Tagihan terbuka', trailing: Text(rp(total), style: const TextStyle(fontWeight: FontWeight.w700))),
            if (open.isEmpty) const Text('Tidak ada tagihan terbuka.', style: TextStyle(color: kMuted)),
            for (final b in open)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${b.period} · ${rp(b.amount)}'),
                subtitle: Text('Jatuh tempo ${fmtDate(b.due)}'),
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
            if (manage && open.length > 1) ...[
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.payments_outlined),
                label: Text('Catat semua lunas tunai ${rp(total)}'),
                onPressed: () => showResult(context, s.recordCash(fundId: m.fundId, membershipId: m.id, billIds: open.map((b) => b.id).toList())),
              ),
            ],
            if (manage && !isMe && m.role != Role.owner && m.active) ...[
              const SizedBox(height: 16),
              TextButton.icon(
                icon: const Icon(Icons.person_remove_outlined, color: kBad),
                label: const Text('Keluarkan dari kas', style: TextStyle(color: kBad)),
                onPressed: () async {
                  final ok = await confirm(context,
                      title: 'Keluarkan ${m.displayName}?',
                      message: 'Tagihan berikutnya tidak dibuat lagi. Tunggakan lama tetap tercatat.',
                      ok: 'Keluarkan',
                      danger: true);
                  if (!ok || !context.mounted) return;
                  final r = s.removeMember(m.id);
                  showResult(context, r);
                  Navigator.pop(context);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
