import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/motion.dart';
import 'approvals_screen.dart';
import 'fund_detail_screen.dart';
import 'join_requests_screen.dart';
import 'pay_screen.dart';
import 'verify_screen.dart';

class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final desktop = Screen.isDesktop(context);
    return Backdrop(
      child: DefaultTabController(
        length: 2,
        child: MaxWidth(
          maxWidth: 1000,
          child: Column(children: [
            Padding(
              padding: EdgeInsets.fromLTRB(desktop ? 36 : 20, desktop ? 28 : 16, desktop ? 28 : 12, 8),
              child: PageTitle(
                'Aktivitas',
                subtitle: 'Notifikasi dan riwayat semua perubahan kas',
                trailing: TextButton(onPressed: () => context.read<AppState>().markAllRead(), child: const Text('Tandai dibaca')),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: desktop ? 36 : 20),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.line)),
                child: TabBar(
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(12)),
                  labelColor: p.onPrimary,
                  unselectedLabelColor: p.muted,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w800),
                  tabs: const [Tab(text: 'Notifikasi', height: 40), Tab(text: 'Log audit per kas', height: 40)],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Expanded(child: TabBarView(children: [_NotifList(), AuditList()])),
          ]),
        ),
      ),
    );
  }
}

class _NotifList extends StatefulWidget {
  const _NotifList();

  @override
  State<_NotifList> createState() => _NotifListState();
}

class _NotifListState extends State<_NotifList> {
  String? _fund; // null = semua kas

  (IconData, Color) _style(String title) {
    final t = title.toLowerCase();
    if (t.contains('terlambat') || t.contains('ditolak')) return (Icons.error_rounded, kBad);
    if (t.contains('jatuh tempo') || t.contains('pengingat')) return (Icons.alarm_rounded, kWarn);
    if (t.contains('persetujuan') || t.contains('pengajuan') || t.contains('reimburse')) return (Icons.how_to_vote_rounded, kInfo);
    if (t.contains('diterima') || t.contains('disetujui') || t.contains('tercatat')) return (Icons.check_circle_rounded, kGood);
    if (t.contains('verifikasi') || t.contains('pembayaran')) return (Icons.payments_rounded, const Color(0xFF0284C7));
    return (Icons.notifications_rounded, const Color(0xFFD61F69));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final all = s.myNotifs;
    final pad = Screen.isDesktop(context) ? 36.0 : 20.0;
    if (all.isEmpty) return const EmptyState(icon: Icons.notifications_none_rounded, text: 'Belum ada notifikasi.');
    final fundIds = <String>{for (final n in all) if (n.fundId != null && s.fundById(n.fundId!) != null) n.fundId!}.toList();
    if (_fund != null && !fundIds.contains(_fund)) _fund = null;
    final list = _fund == null ? all : all.where((n) => n.fundId == _fund).toList();
    Widget chip(String? id, String label, Color c, int unread) {
      final sel = _fund == id;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => setState(() => _fund = id),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: sel ? c : p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: sel ? c : fade(c, .4)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: sel ? Colors.white : p.ink)),
              if (unread > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: sel ? Colors.white : kBad, borderRadius: BorderRadius.circular(10)),
                  child: Text('$unread', style: TextStyle(color: sel ? c : Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                ),
              ],
            ]),
          ),
        ),
      );
    }

    final header = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (fundIds.length >= 2)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            chip(null, 'Semua kas', p.primary, all.where((n) => !n.read).length),
            for (final id in fundIds)
              chip(id, s.fundById(id)!.name, Color(s.fundById(id)!.color), all.where((n) => n.fundId == id && !n.read).length),
          ]),
        ),
      Row(children: [
        Expanded(
          child: Text('Geser ke kiri atau ketuk × untuk menghapus satu notifikasi.',
              style: TextStyle(color: p.muted, fontSize: 12)),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: kBad),
          icon: const Icon(Icons.delete_sweep_rounded, size: 20),
          label: Text(_fund == null ? 'Hapus semua' : 'Hapus semua di kas ini'),
          onPressed: () async {
            final ok = await confirm(context,
                title: 'Hapus ${list.length} notifikasi?',
                message: 'Notifikasi hilang dari semua perangkatmu. Riwayat kas (log audit) tidak ikut terhapus.',
                ok: 'Hapus',
                danger: true);
            if (ok && context.mounted) {
              s.deleteNotifs(list.map((n) => n.id).toList());
              toast(context, 'Notifikasi dihapus.');
            }
          },
        ),
      ]),
    ]);
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(pad, 8, pad, 24),
      itemCount: list.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        if (idx == 0) return header;
        final i = idx - 1;
        final n = list[i];
        final (icon, color) = _style(n.title);
        final fund = n.fundId == null ? null : s.fundById(n.fundId!);
        final go = _target(n.title);
        return FadeSlideIn(
          index: i,
          child: Dismissible(
            key: ValueKey('notif-${n.id}'),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(colors: [fade(kBad, .2), kBad]),
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Text('Hapus', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                SizedBox(width: 6),
                Icon(Icons.delete_rounded, color: Colors.white),
              ]),
            ),
            onDismissed: (_) {
              s.deleteNotifs([n.id]);
              toast(context, 'Notifikasi dihapus.');
            },
            child: Panel(
            onTap: () => openNotif(context, n),
            color: n.read ? null : p.tint(p.primary),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconTile(icon, color: color, size: 42),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w700 : FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(n.body, style: TextStyle(color: p.muted, height: 1.35)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (fund != null) Pill(fund.name, color: Color(fund.color)),
                    Text(fmtDateTime(n.at), style: TextStyle(fontSize: 11, color: p.muted)),
                  ]),
                ]),
              ),
              if (fund != null && go != _Go.none)
                Padding(
                  padding: const EdgeInsets.only(top: 10, left: 6),
                  child: Icon(Icons.chevron_right_rounded, color: p.muted),
                ),
              if (!n.read)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(top: 6, left: 6),
                  decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
                ),
              IconButton(
                tooltip: 'Hapus notifikasi',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded, size: 18, color: p.muted),
                onPressed: () => s.deleteNotifs([n.id]),
              ),
            ]),
          ),
          ),
        );
      },
    );
  }
}

enum _Go { verify, approvals, pay, joins, fund, none }

/// Ke mana notifikasi ini membawa saat diketuk (dibaca dari judulnya,
/// jadi notifikasi lama pun ikut bisa diketuk).
_Go _target(String title) {
  final t = title.toLowerCase();
  if (t.contains('perlu diverifikasi') || t.contains('tunai belum dikonfirmasi')) return _Go.verify;
  if (t.contains('permintaan bergabung') && !t.contains('diterima') && !t.contains('ditolak')) return _Go.joins;
  if (t.contains('perlu persetujuan') || t.contains('reimburse') || t.contains('permintaan dana') ||
      t.contains('laporan belanja') || t.contains('nota belum')) {
    return _Go.approvals;
  }
  if (t.contains('jatuh tempo') || t.contains('terlambat') || t.contains('pengingat') ||
      t.contains('pembayaran ditolak') || t.contains('pembayaran dibatalkan')) {
    return _Go.pay;
  }
  if (t.contains('selamat datang')) return _Go.none;
  return _Go.fund;
}

/// Buka halaman yang sesuai dengan notifikasi, sekaligus tandai sudah dibaca.
Future<void> openNotif(BuildContext context, AppNotif n) async {
  final s = context.read<AppState>();
  s.markRead(n.id);
  final fid = n.fundId;
  if (fid == null) return;
  final fund = s.fundById(fid);
  if (fund == null || fund.archived) {
    toast(context, 'Kas ini sudah tidak tersedia.');
    return;
  }
  if (s.myMembership(fid) == null) {
    toast(context, 'Kamu belum bisa membuka kas ini. Tunggu persetujuan pemilik.');
    return;
  }
  final Widget? page = switch (_target(n.title)) {
    _Go.verify => s.canManage(fid) ? VerifyScreen(fundId: fid) : FundDetailScreen(fundId: fid),
    _Go.approvals => ApprovalsScreen(fundId: fid),
    _Go.joins => JoinRequestsScreen(fundId: fid),
    _Go.fund => FundDetailScreen(fundId: fid),
    _Go.pay => null,
    _Go.none => null,
  };
  if (_target(n.title) == _Go.pay) {
    await showQuickPay(context, fid);
    return;
  }
  if (page != null) await Navigator.push(context, pageRoute((_) => page));
}

/// Log audit. Tanpa [fundId]: dikelompokkan per kas dengan filter.
/// Dengan [fundId]: linimasa satu kas (dipakai di halaman detail kas).
class AuditList extends StatefulWidget {
  final String? fundId;
  const AuditList({super.key, this.fundId});

  @override
  State<AuditList> createState() => _AuditListState();
}

class _AuditListState extends State<AuditList> {
  String? _filter;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final pad = widget.fundId == null && Screen.isDesktop(context) ? 36.0 : 20.0;

    if (widget.fundId != null) {
      final list = s.visibleLogs(fundId: widget.fundId);
      if (list.isEmpty) return const EmptyState(icon: Icons.history_rounded, text: 'Belum ada aktivitas.');
      return ListView(
        padding: EdgeInsets.fromLTRB(pad, 12, pad, 24),
        children: [Panel(child: _Timeline(logs: list))],
      );
    }

    final funds = s.myFunds.where((f) => s.visibleLogs(fundId: f.id).isNotEmpty).toList();
    if (funds.isEmpty) return const EmptyState(icon: Icons.history_rounded, text: 'Belum ada aktivitas.');
    final selected = funds.where((f) => f.id == _filter).firstOrNull;

    return ListView(
      padding: EdgeInsets.fromLTRB(pad, 8, pad, 24),
      children: [
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            _chip(context, 'Semua kas', null, p.primary),
            for (final f in funds) _chip(context, f.name, f.id, Color(f.color)),
          ]),
        ),
        const SizedBox(height: 14),
        if (selected != null)
          FadeSlideIn(child: _FundLogCard(fund: selected, logs: s.visibleLogs(fundId: selected.id)))
        else
          for (var i = 0; i < funds.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: FadeSlideIn(
                index: i,
                child: _FundLogCard(
                  fund: funds[i],
                  logs: s.visibleLogs(fundId: funds[i].id),
                  limit: 4,
                  onMore: () => setState(() => _filter = funds[i].id),
                ),
              ),
            ),
      ],
    );
  }

  Widget _chip(BuildContext context, String label, String? id, Color color) {
    final p = context.pal;
    final on = _filter == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: on,
        showCheckmark: false,
        avatar: id == null ? null : CircleAvatar(radius: 5, backgroundColor: color),
        selectedColor: p.tint(color),
        labelStyle: TextStyle(fontWeight: FontWeight.w700, color: on ? color : p.muted),
        side: BorderSide(color: on ? color : p.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onSelected: (_) => setState(() => _filter = id),
      ),
    );
  }
}

class _FundLogCard extends StatelessWidget {
  final Fund fund;
  final List<AuditLog> logs;
  final int? limit;
  final VoidCallback? onMore;
  const _FundLogCard({required this.fund, required this.logs, this.limit, this.onMore});

  @override
  Widget build(BuildContext context) {
    final color = Color(fund.color);
    final shown = limit == null ? logs : logs.take(limit!).toList();
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          decoration: BoxDecoration(gradient: LinearGradient(colors: [color, shiftHue(color, 28, lighten: 0.04)])),
          child: Row(children: [
            const Icon(Icons.history_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(fund.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(color: Colors.white.withAlpha(46), borderRadius: BorderRadius.circular(20)),
              child: Text('${logs.length} aktivitas', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
            if (onMore != null && logs.length > (limit ?? 0))
              TextButton(
                onPressed: onMore,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Lihat semua', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 2), child: _Timeline(logs: shown)),
      ]),
    );
  }
}

class _Timeline extends StatelessWidget {
  final List<AuditLog> logs;
  const _Timeline({required this.logs});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = context.pal;
    return Column(children: [
      for (var i = 0; i < logs.length; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(children: [
              Avatar(s.userName(logs[i].userId), radius: 16, color: logs[i].userId == AppState.systemUser ? p.muted : null),
              if (i < logs.length - 1) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 2), color: p.line)),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: s.userName(logs[i].userId), style: const TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: ' · ${logs[i].action}'),
                  ])),
                  const SizedBox(height: 2),
                  Text(logs[i].detail, style: TextStyle(color: p.muted, height: 1.35)),
                  const SizedBox(height: 2),
                  Text(fmtDateTime(logs[i].at), style: TextStyle(color: p.muted, fontSize: 11)),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}
