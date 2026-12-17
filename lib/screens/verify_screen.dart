import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class VerifyScreen extends StatelessWidget {
  final String fundId;
  const VerifyScreen({super.key, required this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fund = s.fundById(fundId)!;
    final list = s.pendingPayments(fundId);
    final recent = s.payments
        .where((p) => p.fundId == fundId && p.status != PayStatus.pending && p.verifiedBy != null)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi pembayaran')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('${fund.name} · ${list.length} menunggu', style: TextStyle(color: context.pal.muted)),
          const SizedBox(height: 8),
          if (list.isEmpty)
            const EmptyState(icon: Icons.task_alt, text: 'Tidak ada pembayaran yang menunggu verifikasi.'),
          if (list.where((p) => p.method == PayMethod.tunai).length > 1)
            Builder(builder: (context) {
              final cash = list.where((p) => p.method == PayMethod.tunai).toList();
              final total = cash.fold(0, (a, p) => a + p.amount);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: kGood),
                  onPressed: () async {
                    final ok = await confirm(context,
                        title: 'Terima ${cash.length} pembayaran tunai?',
                        message: 'Pastikan uang ${rp(total)} sudah kamu pegang semua.',
                        ok: 'Terima semua');
                    if (ok && context.mounted) showResult(context, s.verifyMany(cash.map((p) => p.id).toList()));
                  },
                  icon: const Icon(Icons.done_all_rounded),
                  label: Text('Terima semua tunai (${cash.length}) · ${rp(total)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              );
            }),
          for (final p in list) Padding(padding: const EdgeInsets.only(bottom: 12), child: _PaymentCard(payment: p)),
          if (recent.isNotEmpty) ...[
            const SectionTitle('Baru diproses'),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final p in recent.take(10))
                  ListTile(
                    dense: true,
                    title: Text('${s.memberName(p.membershipId)} · ${rp(p.amount)}'),
                    subtitle: Text(p.status == PayStatus.rejected
                        ? 'Ditolak: ${p.rejectReason ?? '-'}'
                        : '${p.method.label} · ${fmtDate(p.createdAt)} · oleh ${s.userName(p.verifiedBy!)}'),
                    trailing: Pill(p.status == PayStatus.approved ? 'Diterima' : 'Ditolak',
                        color: p.status == PayStatus.approved ? kGood : kBad),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  final Payment payment;
  const _PaymentCard({required this.payment});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = payment;
    final periods = p.billIds.map(s.billById).whereType<Bill>().map((b) => b.period).join(', ');
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ProofThumb(p.proofPath, size: 72),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.memberName(p.membershipId), style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(rp(p.amount), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text(periods.isEmpty ? 'Setoran bebas' : periods, style: TextStyle(color: context.pal.muted, fontSize: 12)),
              Text('${p.method.label} · ${fmtDateTime(p.createdAt)}', style: TextStyle(color: context.pal.muted, fontSize: 12)),
              if (p.proofPath == null && p.method != PayMethod.tunai)
                const Text('Bukti tidak tersedia di data demo', style: TextStyle(color: kWarn, fontSize: 12)),
            ]),
          ),
        ]),
        if (p.note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('"${p.note}"', style: const TextStyle(fontStyle: FontStyle.italic)),
        ],
        const SizedBox(height: 8),
        Text(p.method == PayMethod.tunai ? 'Setujui kalau uang tunainya sudah kamu terima.' : 'Cocokkan dengan mutasi rekening sebelum menyetujui.',
            style: TextStyle(color: context.pal.muted, fontSize: 12)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: kBad),
              onPressed: () async {
                final reason = await askText(context, title: 'Alasan penolakan', hint: 'Contoh: nominal tidak sesuai', ok: 'Tolak');
                if (reason != null && context.mounted) showResult(context, s.verifyPayment(p.id, false, reason: reason));
              },
              child: const Text('Tolak'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              onPressed: () => showResult(context, s.verifyPayment(p.id, true)),
              child: const Text('Setujui'),
            ),
          ),
        ]),
      ]),
    );
  }
}
