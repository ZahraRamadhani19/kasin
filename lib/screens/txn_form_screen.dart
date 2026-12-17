import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

enum TxnFormKind { income, expense, reimburse, advance }

class TxnFormScreen extends StatefulWidget {
  final String fundId;
  final TxnFormKind kind;
  const TxnFormScreen({super.key, required this.fundId, required this.kind});

  @override
  State<TxnFormScreen> createState() => _TxnFormScreenState();
}

class _TxnFormScreenState extends State<TxnFormScreen> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _category;
  DateTime _date = DateTime.now();
  String? _proof;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fund = s.fundById(widget.fundId)!;
    final kind = widget.kind;
    final categories = <String>[
      if (kind == TxnFormKind.income) ...['Donasi', 'Sponsor', 'Usaha dana'],
      ...fund.categories,
    ].toSet().toList();
    _category ??= categories.isEmpty ? 'Lainnya' : categories.first;
    final amount = parseRp(_amount.text);
    final balance = s.balance(widget.fundId);
    final needsApproval = kind == TxnFormKind.expense && !s.isPersonal(widget.fundId) && amount > fund.approvalThreshold;
    final title = switch (kind) {
      TxnFormKind.income => 'Catat pemasukan',
      TxnFormKind.expense => 'Catat pengeluaran',
      TxnFormKind.reimburse => 'Ajukan reimburse',
      TxnFormKind.advance => 'Minta dana dulu',
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('${fund.name} · saldo ${rp(balance)}', style: TextStyle(color: context.pal.muted)),
          const SizedBox(height: 16),
          if (kind == TxnFormKind.reimburse)
            Panel(
              color: context.pal.soft,
              child: const Text('Pakai ini jika kamu memakai uang pribadi untuk keperluan kas. '
                  'Setelah penyetuju menyetujui, bendahara mengganti uangmu dan transaksinya tercatat.'),
            ),
          if (kind == TxnFormKind.reimburse) const SizedBox(height: 16),
          if (kind == TxnFormKind.advance) ...[
            Panel(
              color: fade(const Color(0xFFF97316), 0.10),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.payments_rounded, color: Color(0xFFF97316)),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Pakai ini kalau kamu BELUM belanja dan butuh uang dulu. Setelah disetujui, bendahara memberi uangnya. '
                      'Sesudah belanja, laporkan nota dan kembalikan sisanya lewat menu Persetujuan.'),
                ),
              ]),
            ),
            const SizedBox(height: 16),
          ],
          MoneyField(
            controller: _amount,
            label: 'Nominal',
            onChanged: (_) => setState(() {}),
            helper: kind == TxnFormKind.expense && !s.isPersonal(widget.fundId)
                ? 'Di atas ${rp(fund.approvalThreshold)} wajib disetujui penyetuju.'
                : null,
          ),
          if (kind != TxnFormKind.income && amount > balance)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Melebihi saldo ${rp(balance)}', style: const TextStyle(color: kBad, fontSize: 12)),
            ),
          const SectionTitle('Kategori'),
          chipsWrap([
            for (final c in categories)
              ChoiceChip(label: Text(c), selected: _category == c, onSelected: (_) => setState(() => _category = c)),
          ]),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            maxLines: 2,
            decoration: fieldDeco(context, kind == TxnFormKind.income ? 'Keterangan (opsional)' : (kind == TxnFormKind.advance ? 'Mau dipakai untuk apa?' : 'Keterangan / untuk apa')),
          ),
          if (kind != TxnFormKind.reimburse && kind != TxnFormKind.advance) ...[
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: const Text('Tanggal'),
              subtitle: Text(fmtDateLong(_date)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (d != null) setState(() => _date = d);
              },
            ),
          ],
          if (kind != TxnFormKind.advance) const SizedBox(height: 12),
          if (kind != TxnFormKind.advance)
            ProofPicker(
            path: _proof,
            label: kind == TxnFormKind.income ? 'Bukti (opsional)' : 'Foto nota / bukti${kind == TxnFormKind.reimburse ? ' (wajib)' : ''}',
            onChanged: (p) => setState(() => _proof = p),
          ),
          if (needsApproval) ...[
            const SizedBox(height: 12),
            Panel(
              color: fade(const Color(0xFF2563EB), 0.08),
              child: Row(children: [
                const Icon(Icons.how_to_vote_outlined, color: Color(0xFF2563EB)),
                const SizedBox(width: 12),
                Expanded(child: Text('Nominal di atas ${rp(fund.approvalThreshold)}. Pengeluaran akan diajukan ke penyetuju (${fund.quorum.label.toLowerCase()}) sebelum tercatat.')),
              ]),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () {
              final r = switch (kind) {
                TxnFormKind.income => s.recordIncome(
                    fundId: widget.fundId, amount: amount, category: _category!, date: _date, note: _note.text, proofPath: _proof),
                TxnFormKind.expense => s.recordExpense(
                    fundId: widget.fundId, amount: amount, category: _category!, date: _date, note: _note.text, proofPath: _proof),
                TxnFormKind.reimburse => s.requestReimburse(
                    fundId: widget.fundId, amount: amount, category: _category!, note: _note.text, proofPath: _proof),
                TxnFormKind.advance => s.requestAdvance(fundId: widget.fundId, amount: amount, category: _category!, note: _note.text),
              };
              showResult(context, r);
              if (r.ok) Navigator.pop(context);
            },
            child: Text(needsApproval || kind == TxnFormKind.reimburse || kind == TxnFormKind.advance ? 'Ajukan persetujuan' : 'Simpan'),
          ),
        ],
      ),
    );
  }
}
