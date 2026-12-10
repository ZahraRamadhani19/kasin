import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class PayScreen extends StatefulWidget {
  final String fundId;
  const PayScreen({super.key, required this.fundId});

  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  final Set<String> _selected = {};
  final _extra = TextEditingController();
  final _note = TextEditingController();
  PayMethod _method = PayMethod.transfer;
  String? _proof;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final me = s.myMembership(widget.fundId);
    if (me != null) _selected.addAll(s.openBillsOfMember(me.id).map((b) => b.id));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fund = s.fundById(widget.fundId)!;
    final me = s.myMembership(widget.fundId)!;
    final open = s.openBillsOfMember(me.id);
    final allowExtra = fund.mode == FundMode.target || fund.mode == FundMode.bebas;
    final billTotal = open.where((b) => _selected.contains(b.id)).fold(0, (a, b) => a + b.amount);
    final total = billTotal + (allowExtra ? parseRp(_extra.text) : 0);
    final autoApproved = s.canManage(widget.fundId) && _method == PayMethod.tunai;

    return Scaffold(
      appBar: AppBar(title: Text(fund.mode == FundMode.bebas ? 'Setor ke kas' : 'Bayar iuran')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          Text(fund.name, style: const TextStyle(color: kMuted)),
          if (open.isNotEmpty) ...[
            const SectionTitle('Pilih tagihan'),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final b in open)
                  CheckboxListTile(
                    value: _selected.contains(b.id),
                    onChanged: (v) => setState(() => v == true ? _selected.add(b.id) : _selected.remove(b.id)),
                    title: Text('${b.period} · ${rp(b.amount)}'),
                    subtitle: Text('Jatuh tempo ${fmtDate(b.due)}'),
                    secondary: BillPill(s.statusOf(b)),
                  ),
              ]),
            ),
          ] else if (!allowExtra)
            const EmptyState(icon: Icons.check_circle_outline, text: 'Tidak ada tagihan yang perlu dibayar di kas ini.'),
          if (allowExtra) ...[
            SectionTitle(fund.mode == FundMode.target ? 'Setoran tambahan' : 'Nominal setoran'),
            MoneyField(
              controller: _extra,
              label: 'Nominal',
              helper: fund.mode == FundMode.target ? 'Opsional. Setoran lebih membantu target tercapai lebih cepat.' : null,
              onChanged: (_) => setState(() {}),
            ),
          ],
          if (fund.paymentInfo.isNotEmpty) ...[
            const SectionTitle('Tujuan pembayaran'),
            Panel(
              child: Row(children: [
                const Icon(Icons.account_balance_outlined, color: kPrimary),
                const SizedBox(width: 12),
                Expanded(child: Text(fund.paymentInfo)),
                IconButton(icon: const Icon(Icons.copy, size: 20), onPressed: () => copyText(context, fund.paymentInfo, 'Info pembayaran disalin.')),
              ]),
            ),
          ],
          const SectionTitle('Metode'),
          chipsWrap([
            for (final m in PayMethod.values)
              ChoiceChip(label: Text(m.label), selected: _method == m, onSelected: (_) => setState(() => _method = m)),
          ]),
          const SizedBox(height: 12),
          if (_method != PayMethod.tunai)
            ProofPicker(path: _proof, label: 'Bukti transfer / QRIS (wajib)', onChanged: (p) => setState(() => _proof = p))
          else
            Panel(
              color: fade(kWarn, 0.08),
              child: Text(autoApproved
                  ? 'Kamu pengelola kas ini, jadi pembayaran tunai langsung tercatat lunas.'
                  : 'Serahkan uang tunai ke bendahara. Status lunas setelah bendahara memverifikasi.'),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Catatan (opsional)', border: OutlineInputBorder()),
          ),
        ],
      ),
      bottomSheet: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withAlpha(20), blurRadius: 8)]),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Total', style: TextStyle(color: kMuted)),
                Text(rp(total), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ]),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(150, 48)),
              onPressed: _sending || total <= 0
                  ? null
                  : () {
                      setState(() => _sending = true);
                      final r = s.submitPayment(
                        fundId: widget.fundId,
                        billIds: _selected.toList(),
                        extraAmount: allowExtra ? parseRp(_extra.text) : 0,
                        method: _method,
                        proofPath: _proof,
                        note: _note.text,
                      );
                      showResult(context, r);
                      if (r.ok) {
                        Navigator.pop(context);
                      } else {
                        setState(() => _sending = false);
                      }
                    },
              child: const Text('Kirim pembayaran'),
            ),
          ]),
        ),
      ),
    );
  }
}
