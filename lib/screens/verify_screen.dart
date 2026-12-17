import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class VerifyScreen extends StatefulWidget {
  final String fundId;
  const VerifyScreen({super.key, required this.fundId});

  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  final Set<String> _picked = {};

  Future<void> _approve(AppState s, List<Payment> list, String what) async {
    if (list.isEmpty) return;
    final total = list.fold(0, (a, p) => a + p.amount);
    final hasTransfer = list.any((p) => p.method != PayMethod.tunai);
    final ok = await confirm(
      context,
      title: 'Setujui $what (${list.length})?',
      message: 'Total ${rp(total)}. '
          '${hasTransfer ? 'Pastikan bukti transfer sudah cocok dengan mutasi rekening. ' : ''}'
          'Pembayaran tunai: pastikan uangnya sudah kamu terima.',
      ok: 'Setujui',
    );
    if (!ok || !mounted) return;
    showResult(context, s.verifyMany(list.map((p) => p.id).toList()));
    setState(_picked.clear);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fund = s.fundById(widget.fundId)!;
    final list = s.pendingPayments(widget.fundId);
    _picked.removeWhere((id) => !list.any((p) => p.id == id));
    final picked = list.where((p) => _picked.contains(p.id)).toList();
    final recent = s.payments
        .where((p) => p.fundId == widget.fundId && p.status != PayStatus.pending && p.verifiedBy != null)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi pembayaran', style: TextStyle(fontWeight: FontWeight.w800))),
      bottomNavigationBar: list.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  if (picked.isNotEmpty) ...[
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: () => _approve(s, picked, 'yang dipilih'),
                        child: FittedBox(child: Text('Setujui pilihan (${picked.length})', style: const TextStyle(fontWeight: FontWeight.w800))),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: kGood),
                      onPressed: () => _approve(s, list, 'semua'),
                      icon: const Icon(Icons.done_all_rounded),
                      label: FittedBox(
                        child: Text('Setujui semua (${list.length}) · ${rp(list.fold(0, (a, p) => a + p.amount))}',
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('${fund.name} · ${list.length} menunggu', style: TextStyle(color: context.pal.muted)),
          if (list.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Centang beberapa untuk disetujui sekaligus, atau tekan Setujui di tiap kartu satu per satu.',
                  style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
            ),
          const SizedBox(height: 8),
          if (list.isEmpty) const EmptyState(icon: Icons.task_alt, text: 'Tidak ada pembayaran yang menunggu verifikasi.'),
          for (final p in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PaymentCard(
                payment: p,
                picked: _picked.contains(p.id),
                onPick: list.length > 1 ? (v) => setState(() => v ? _picked.add(p.id) : _picked.remove(p.id)) : null,
              ),
            ),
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
  final bool picked;
  final ValueChanged<bool>? onPick;
  const _PaymentCard({required this.payment, this.picked = false, this.onPick});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = payment;
    final periods = p.billIds.map(s.billById).whereType<Bill>().map((b) => b.period).join(', ');
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (onPick != null) Checkbox(value: picked, onChanged: (v) => onPick!(v ?? false)),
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
