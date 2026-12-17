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
import 'txn_form_screen.dart';

class ApprovalsScreen extends StatelessWidget {
  final String fundId;
  const ApprovalsScreen({super.key, required this.fundId});

  void _newRequest(BuildContext context) {
    final p = context.pal;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: p.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Ajukan pengeluaran', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            _ChoiceTile(
              icon: Icons.payments_rounded,
              color: const Color(0xFFF97316),
              title: 'Minta dana dulu',
              subtitle: 'Belum belanja, butuh uang di depan. Nota dilaporkan setelah belanja.',
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, pageRoute((_) => TxnFormScreen(fundId: fundId, kind: TxnFormKind.advance)));
              },
            ),
            const SizedBox(height: 10),
            _ChoiceTile(
              icon: Icons.receipt_long_rounded,
              color: const Color(0xFF7C3AED),
              title: 'Reimburse (ganti uang)',
              subtitle: 'Sudah belanja pakai uang sendiri. Lampirkan foto nota.',
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, pageRoute((_) => TxnFormScreen(fundId: fundId, kind: TxnFormKind.reimburse)));
              },
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fund = s.fundById(fundId)!;
    final all = s.requestsOf(fundId);
    final pending = all.where((r) => r.status == ReqStatus.pending).toList();
    final advances = s.openAdvances(fundId);
    final history = all.where((r) => r.status != ReqStatus.pending && !advances.contains(r)).toList();

    Widget list(List<Widget> children) => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: children);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Pengajuan & persetujuan', style: TextStyle(fontWeight: FontWeight.w800)),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Menunggu (${pending.length})'),
              Tab(text: 'Dana di muka (${advances.length})'),
              const Tab(text: 'Riwayat'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _newRequest(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Ajukan', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        body: Backdrop(
          child: TabBarView(children: [
            list([
              HeroCard(
                color: Color(fund.color),
                child: Row(children: [
                  const Icon(Icons.gavel_rounded, color: Colors.white, size: 30),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Pengeluaran di atas ${rp(fund.approvalThreshold)} wajib disetujui (${fund.quorum.label.toLowerCase()}). '
                      'Pengaju tidak bisa menyetujui pengajuannya sendiri, dan pengajuan kedaluwarsa setelah 3 hari.',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, height: 1.35),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              if (pending.isEmpty) const EmptyState(icon: Icons.how_to_vote_outlined, text: 'Tidak ada pengajuan yang menunggu.'),
              for (final (i, r) in pending.indexed)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: FadeSlideIn(index: i, child: RequestCard(request: r))),
            ]),
            list([
              Panel(
                color: fade(const Color(0xFFF97316), 0.10),
                border: false,
                child: const Text('Dana yang sudah diberikan di depan. Peminta dana melaporkan nota setelah belanja, '
                    'lalu bendahara menandai sisa uang sudah dikembalikan.'),
              ),
              const SizedBox(height: 12),
              if (advances.isEmpty) const EmptyState(icon: Icons.payments_outlined, text: 'Tidak ada dana di muka yang belum selesai.'),
              for (final (i, r) in advances.indexed)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: FadeSlideIn(index: i, child: RequestCard(request: r))),
            ]),
            list([
              if (history.isEmpty) const EmptyState(icon: Icons.history, text: 'Belum ada riwayat pengajuan.'),
              for (final (i, r) in history.indexed)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: FadeSlideIn(index: i, child: RequestCard(request: r))),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ChoiceTile({required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Panel(
      onTap: onTap,
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: LinearGradient(colors: [color, shiftHue(color, 28, lighten: 0.06)]),
          ),
          child: Icon(icon, color: Colors.white),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 2),
            Text(subtitle, style: TextStyle(color: context.pal.muted, fontSize: 12.5, height: 1.3)),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: context.pal.muted),
      ]),
    );
  }
}

/// Lembar laporan belanja untuk dana di muka.
class _ReportSheet extends StatefulWidget {
  final ExpenseRequest request;
  const _ReportSheet({required this.request});

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  late final _spent = TextEditingController(text: '${widget.request.amount}');
  String? _proof;

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final spent = parseRp(_spent.text);
    final left = r.amount - spent;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Laporkan belanja', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Dana diterima ${rp(r.amount)} untuk "${r.reason}".', style: TextStyle(color: context.pal.muted)),
          const SizedBox(height: 16),
          MoneyField(controller: _spent, label: 'Yang benar-benar terpakai', onChanged: (_) => setState(() {})),
          const SizedBox(height: 8),
          if (spent <= r.amount)
            Text(left > 0 ? 'Sisa yang dikembalikan ke bendahara: ${rp(left)}' : 'Dana terpakai pas, tidak ada sisa 👍',
                style: TextStyle(fontWeight: FontWeight.w700, color: left > 0 ? const Color(0xFFF97316) : kGood))
          else
            Text('Lebih ${rp(spent - r.amount)} dari dana. Laporkan ${rp(r.amount)} dulu, lalu ajukan Reimburse untuk selisihnya.',
                style: const TextStyle(color: kBad, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          ProofPicker(path: _proof, label: 'Foto nota belanja (wajib)', onChanged: (p) => setState(() => _proof = p)),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () {
              final res = context.read<AppState>().reportAdvance(r.id, spent: spent, receiptPath: _proof);
              showResult(context, res);
              if (res.ok) Navigator.pop(context);
            },
            child: const Text('Kirim laporan', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ]),
      ),
    );
  }
}

class RequestCard extends StatelessWidget {
  final ExpenseRequest request;
  const RequestCard({super.key, required this.request});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final r = request;
    final approvers = s.approversFor(r.fundId, r.requesterId);
    final needed = s.neededApprovals(r);
    final got = s.approvalCount(r);
    final canDecide = s.canDecide(r);
    final mine = s.myMembership(r.fundId)?.id == r.requesterId;

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              Pill(r.status.label, color: reqColor(r.status)),
              if (r.isReimburse) const Pill('Reimburse', color: Color(0xFF7C3AED)),
              if (r.isAdvance) const Pill('Dana di muka', color: Color(0xFFF97316)),
              Pill(r.category, color: context.pal.muted),
            ]),
          ),
          Text(rp(r.amount), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 10),
        Text(r.reason, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        const SizedBox(height: 4),
        Text('Diajukan ${s.memberName(r.requesterId)}${mine ? ' (kamu)' : ''} · ${fmtDateTime(r.createdAt)}',
            style: TextStyle(color: context.pal.muted, fontSize: 12)),
        if (r.status == ReqStatus.pending)
          Text('Batas keputusan ${fmtDateTime(r.deadline)}', style: TextStyle(color: context.pal.muted, fontSize: 12)),
        if (r.proofPath != null) ...[const SizedBox(height: 8), ProofThumb(r.proofPath, size: 80)],
        const Divider(height: 24),
        Text('Persetujuan $got dari $needed yang dibutuhkan', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        for (final a in approvers)
          Builder(builder: (_) {
            final vote = r.approvals.where((v) => v.membershipId == a.id).firstOrNull;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Icon(
                  vote == null ? Icons.radio_button_unchecked : (vote.approve ? Icons.check_circle : Icons.cancel),
                  size: 18,
                  color: vote == null ? context.pal.muted : (vote.approve ? kGood : kBad),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${a.displayName}${vote == null ? '' : (vote.approve ? ' menyetujui' : ' menolak')}'
                    '${vote != null && vote.reason.isNotEmpty ? ': "${vote.reason}"' : ''}',
                  ),
                ),
              ]),
            );
          }),
        if (canDecide) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: kBad),
                onPressed: () async {
                  final reason = await askText(context, title: 'Alasan menolak', hint: 'Contoh: belum ada rincian harga', ok: 'Tolak');
                  if (reason != null && context.mounted) showResult(context, s.decide(r.id, false, reason: reason));
                },
                child: const Text('Tolak'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () async {
                  final ok = await confirm(context,
                      title: 'Setujui ${rp(r.amount)}?', message: 'Jika persetujuan sudah cukup, uang langsung tercatat keluar dari kas.', ok: 'Setujui');
                  if (ok && context.mounted) showResult(context, s.decide(r.id, true));
                },
                child: const Text('Setujui'),
              ),
            ),
          ]),
        ] else if (r.isAdvance && r.status == ReqStatus.approved) ...[
          const Divider(height: 24),
          if (r.reportedAt == null) ...[
            Row(children: [
              const Icon(Icons.hourglass_top_rounded, color: Color(0xFFF97316), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(mine ? 'Sudah belanja? Laporkan nota dan sisa uangnya.' : 'Menunggu ${s.memberName(r.requesterId)} melaporkan nota belanja.',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
            if (mine) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: const Color(0xFFF97316)),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  backgroundColor: context.pal.surface,
                  builder: (_) => _ReportSheet(request: r),
                ),
                icon: const Icon(Icons.receipt_long_rounded),
                label: const Text('Laporkan belanja', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ] else ...[
            Text('Terpakai ${rp(r.spent ?? 0)} · sisa ${rp(s.advanceLeft(r))}', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (r.receiptPath != null) ProofThumb(r.receiptPath, size: 80),
            const SizedBox(height: 8),
            if (r.settled)
              const Pill('Selesai', color: kGood)
            else if (s.canManage(r.fundId))
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: kGood),
                onPressed: () async {
                  final ok = await confirm(context,
                      title: 'Sisa ${rp(s.advanceLeft(r))} sudah diterima?', message: 'Uang sisa akan dicatat masuk kembali ke kas.', ok: 'Sudah terima');
                  if (ok && context.mounted) showResult(context, s.confirmAdvanceReturn(r.id));
                },
                icon: const Icon(Icons.check_circle_rounded),
                label: const Text('Sisa sudah diterima', style: TextStyle(fontWeight: FontWeight.w800)),
              )
            else
              Text('Menunggu bendahara menerima sisa uang.', style: TextStyle(color: context.pal.muted)),
          ],
        ] else if (r.status == ReqStatus.pending && mine)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Menunggu keputusan penyetuju lain.', style: TextStyle(color: context.pal.muted, fontSize: 12)),
          ),
      ]),
    );
  }
}
