import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class ApprovalsScreen extends StatelessWidget {
  final String fundId;
  const ApprovalsScreen({super.key, required this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fund = s.fundById(fundId)!;
    final all = s.requestsOf(fundId);
    final pending = all.where((r) => r.status == ReqStatus.pending).toList();
    final history = all.where((r) => r.status != ReqStatus.pending).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Persetujuan pengeluaran'),
          bottom: TabBar(tabs: [Tab(text: 'Menunggu (${pending.length})'), const Tab(text: 'Riwayat')]),
        ),
        body: TabBarView(children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Panel(
                color: context.pal.soft,
                child: Text('Aturan ${fund.name}: pengeluaran di atas ${rp(fund.approvalThreshold)} wajib disetujui '
                    '(${fund.quorum.label.toLowerCase()}). Pengaju tidak bisa menyetujui pengajuannya sendiri, '
                    'dan pengajuan kedaluwarsa setelah 3 hari.'),
              ),
              const SizedBox(height: 12),
              if (pending.isEmpty) const EmptyState(icon: Icons.how_to_vote_outlined, text: 'Tidak ada pengajuan yang menunggu.'),
              for (final r in pending) Padding(padding: const EdgeInsets.only(bottom: 12), child: RequestCard(request: r)),
            ],
          ),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (history.isEmpty) const EmptyState(icon: Icons.history, text: 'Belum ada riwayat pengajuan.'),
              for (final r in history) Padding(padding: const EdgeInsets.only(bottom: 12), child: RequestCard(request: r)),
            ],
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
        ] else if (r.status == ReqStatus.pending && mine)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Menunggu keputusan penyetuju lain.', style: TextStyle(color: context.pal.muted, fontSize: 12)),
          ),
      ]),
    );
  }
}
