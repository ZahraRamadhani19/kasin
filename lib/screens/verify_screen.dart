import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/money_art.dart';
import '../widgets/motion.dart';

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
      body: Backdrop(
        child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          FadeSlideIn(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: list.isEmpty ? [kGood, const Color(0xFF0F766E)] : [kWarn, Color(fund.color)],
                ),
                boxShadow: [BoxShadow(color: fade(list.isEmpty ? kGood : kWarn, .35), blurRadius: 24, offset: const Offset(0, 10))],
              ),
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(right: -4, top: -8, child: Opacity(opacity: .3, child: Bob(child: Icon(list.isEmpty ? Icons.verified_rounded : Icons.fact_check_rounded, size: 70, color: Colors.white)))),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(fund.name, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(list.isEmpty ? 'Semua sudah dicek 🎉' : '${list.length} pembayaran menunggu',
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                  AnimatedMoney(list.fold(0, (a, p) => a + p.amount),
                      style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final (icon, label) in [
                      (Icons.payments_rounded, 'Tunai ${list.where((p) => p.method == PayMethod.tunai).length}'),
                      (Icons.account_balance_rounded, 'Transfer/QRIS ${list.where((p) => p.method != PayMethod.tunai).length}'),
                      (Icons.history_rounded, 'Sudah diproses ${recent.length}'),
                    ])
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(icon, size: 14, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                        ]),
                      ),
                  ]),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          if (list.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Centang beberapa untuk disetujui sekaligus, atau tekan Setujui di tiap kartu satu per satu.',
                  style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
            ),
          const SizedBox(height: 8),
          if (list.isEmpty) const EmptyState(icon: Icons.task_alt, text: 'Tidak ada pembayaran yang menunggu verifikasi.'),
          for (final (i, p) in list.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FadeSlideIn(
                index: i + 1,
                child: _PaymentCard(
                  key: ValueKey(p.id),
                  payment: p,
                  picked: _picked.contains(p.id),
                  onPick: list.length > 1 ? (v) => setState(() => v ? _picked.add(p.id) : _picked.remove(p.id)) : null,
                ),
              ),
            ),
          if (recent.isNotEmpty) ...[
            const SectionTitle('Baru diproses'),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Salah setujui? Tekan ↶ untuk membatalkan. Saldo dikoreksi dan anggota diberi tahu.',
                  style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
            ),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final p in recent.take(20))
                  Builder(builder: (context) {
                    final canceled = (p.rejectReason ?? '').startsWith('Dibatalkan');
                    final periods = p.billIds.map(s.billById).whereType<Bill>().map((b) => b.period).join(', ');
                    return ListTile(
                      dense: true,
                      title: Text('${s.memberName(p.membershipId)} · ${rp(p.amount)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(p.status == PayStatus.rejected
                          ? (canceled ? p.rejectReason! : 'Ditolak: ${p.rejectReason ?? '-'}')
                          : '${periods.isEmpty ? '' : '$periods · '}${p.method.label} · ${fmtDate(p.createdAt)} · oleh ${s.userName(p.verifiedBy!)}'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Pill(p.status == PayStatus.approved ? 'Diterima' : (canceled ? 'Dibatalkan' : 'Ditolak'),
                            color: p.status == PayStatus.approved ? kGood : (canceled ? kWarn : kBad)),
                        if (p.status == PayStatus.approved)
                          IconButton(
                            tooltip: 'Batalkan pembayaran ini',
                            icon: const Icon(Icons.undo_rounded, color: kBad),
                            onPressed: () async {
                              final reason = await askText(context,
                                  title: 'Batalkan pembayaran ${s.memberName(p.membershipId)} ${rp(p.amount)}?',
                                  hint: 'Alasan, contoh: uang belum diterima',
                                  ok: 'Batalkan');
                              if (reason == null || !context.mounted) return;
                              showResult(context, s.cancelPayment(p.id, reason));
                            },
                          ),
                      ]),
                    );
                  }),
              ]),
            ),
          ],
        ],
        ),
      ),
    );
  }
}

class _PaymentCard extends StatefulWidget {
  final Payment payment;
  final bool picked;
  final ValueChanged<bool>? onPick;
  const _PaymentCard({super.key, required this.payment, this.picked = false, this.onPick});

  @override
  State<_PaymentCard> createState() => _PaymentCardState();
}

class _PaymentCardState extends State<_PaymentCard> {
  late final Set<String> _keep = {...widget.payment.billIds};

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = widget.payment;
    final pal = context.pal;
    final bills = p.billIds.map(s.billById).whereType<Bill>().toList();
    final multi = bills.length > 1;
    final keepBills = bills.where((b) => _keep.contains(b.id)).toList();
    final keepAmount = keepBills.fold(0, (a, b) => a + b.amount);
    final all = keepBills.length == bills.length;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.onPick != null) Checkbox(value: widget.picked, onChanged: (v) => widget.onPick!(v ?? false)),
          ProofThumb(p.proofPath, size: 72),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.memberName(p.membershipId), style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(rp(p.amount), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              if (!multi)
                Text(bills.isEmpty ? 'Setoran bebas' : bills.first.period, style: TextStyle(color: pal.muted, fontSize: 12)),
              Text('${p.method.label} · ${fmtDateTime(p.createdAt)}', style: TextStyle(color: pal.muted, fontSize: 12)),
              if (p.proofPath == null && p.method != PayMethod.tunai)
                const Text('Bukti tidak tersedia di data demo', style: TextStyle(color: kWarn, fontSize: 12)),
            ]),
          ),
        ]),
        if (multi) ...[
          const SizedBox(height: 10),
          Text('Centang periode yang uangnya sudah diterima:', style: TextStyle(color: pal.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
          for (final b in bills)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _keep.contains(b.id),
              onChanged: (v) => setState(() => v == true ? _keep.add(b.id) : _keep.remove(b.id)),
              title: Text(b.period, style: const TextStyle(fontWeight: FontWeight.w700)),
              secondary: Text(rp(b.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
        if (p.note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('"${p.note}"', style: const TextStyle(fontStyle: FontStyle.italic)),
        ],
        const SizedBox(height: 8),
        Text(p.method == PayMethod.tunai ? 'Setujui kalau uang tunainya sudah kamu terima.' : 'Cocokkan dengan mutasi rekening sebelum menyetujui.',
            style: TextStyle(color: pal.muted, fontSize: 12)),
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
              onPressed: keepBills.isEmpty
                  ? null
                  : () => showResult(context, all ? s.verifyPayment(p.id, true) : s.verifyPartial(p.id, _keep.toList())),
              child: FittedBox(child: Text(all ? 'Setujui' : 'Setujui ${keepBills.length} periode · ${rp(keepAmount)}')),
            ),
          ),
        ]),
      ]),
    );
  }
}
