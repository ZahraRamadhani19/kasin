import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// Rekap iuran ala spreadsheet: baris = anggota, kolom = minggu (dikelompokkan
/// per bulan), isi = tanggal bayar. Ada total per anggota dan per minggu.
class RecapScreen extends StatefulWidget {
  final String fundId;
  const RecapScreen({super.key, required this.fundId});

  @override
  State<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends State<RecapScreen> {
  String? _planId;

  static const _nameW = 132.0;
  static const _cellW = 74.0;
  static const _cellH = 46.0;
  static const _totalW = 96.0;

  String _two(int n) => n.toString().padLeft(2, '0');

  /// "M3" + "15–21 Des" dari label "Minggu 3 Desember (15–21 Des)".
  (String, String) _head(Period pr) {
    final range = RegExp(r'\((.*)\)').firstMatch(pr.label)?.group(1) ?? fmtDate(pr.due);
    if (pr.label.startsWith('Minggu ')) {
      final w = min((pr.due.day - 1) ~/ 7 + 1, 4);
      return ('M$w', range);
    }
    if (pr.label.startsWith('Periode ')) return ('P${pr.index + 1}', range);
    return (pr.label.split(' ').first, range);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(widget.fundId);
    if (fund == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.lock_outline_rounded, text: 'Kas tidak tersedia.'));
    }
    final plans = s.plansOf(widget.fundId).where((x) => x.freq != Freq.once).toList();
    if (plans.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Rekap iuran')),
        body: const EmptyState(icon: Icons.table_chart_outlined, text: 'Kas ini belum punya iuran rutin.'),
      );
    }
    _planId ??= (plans.where((x) => x.active).firstOrNull ?? plans.first).id;
    final data = s.compliance(widget.fundId, _planId!);
    final today = dateOnly(DateTime.now());
    // hanya sampai minggu ini (+ yang sudah dibayar di muka)
    final periods = data.periods.where((pr) {
      if (!dateOnly(pr.due).isAfter(today)) return true;
      return data.members.any((m) {
        final b = data.cells['${m.id}|${pr.index}'];
        return b != null && (b.status == BillStatus.paid || b.status == BillStatus.pending);
      });
    }).toList();

    int paidOf(Bill? b) => b != null && b.status == BillStatus.paid ? b.amount : 0;
    final memberTotal = {for (final m in data.members) m.id: periods.fold(0, (a, pr) => a + paidOf(data.cells['${m.id}|${pr.index}']))};
    final periodTotal = {for (final pr in periods) pr.index: data.members.fold(0, (a, m) => a + paidOf(data.cells['${m.id}|${pr.index}']))};
    final grand = memberTotal.values.fold(0, (a, b) => a + b);
    final opening = s.txns.where((t) => t.fundId == widget.fundId && t.source == 'saldo_awal' && !t.corrected).fold(0, (a, t) => a + t.amount);

    // kelompok bulan untuk baris judul paling atas
    final months = <(String, int)>[];
    for (final pr in periods) {
      final name = '${monthName(pr.due.month)} ${pr.due.year}';
      if (months.isNotEmpty && months.last.$1 == name) {
        months[months.length - 1] = (name, months.last.$2 + 1);
      } else {
        months.add((name, 1));
      }
    }
    const monthColors = [Color(0xFFF9C9D4), Color(0xFFB9DCE0), Color(0xFFE3C3E6), Color(0xFFFDE2B8)];

    Widget box(Widget child, {double w = _cellW, double h = _cellH, Color? color, bool bold = false}) => Container(
          width: w,
          height: h,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, border: Border.all(color: p.line, width: .6)),
          child: DefaultTextStyle.merge(
            style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: 12),
            textAlign: TextAlign.center,
            child: child,
          ),
        );

    Widget cellOf(Membership m, Period pr) {
      final b = data.cells['${m.id}|${pr.index}'];
      if (b == null) return box(const Text(''));
      final st = s.statusOf(b);
      final (Widget content, Color? bg) = switch (st) {
        BillStatus.paid => (
            Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.check_circle_rounded, color: kGood, size: 16),
              Text(b.paidAt == null ? 'Lunas' : '${_two(b.paidAt!.day)}/${_two(b.paidAt!.month)}',
                  style: const TextStyle(fontSize: 11.5, color: kGood, fontWeight: FontWeight.w800)),
            ]),
            fade(kGood, .10)
          ),
        BillStatus.pending => (const Text('⏳ dicek', style: TextStyle(color: kWarn, fontSize: 11.5)), fade(kWarn, .12)),
        BillStatus.overdue => (const Text('Belum', style: TextStyle(color: kBad, fontWeight: FontWeight.w800)), fade(kBad, .12)),
        BillStatus.waived => (Text('Bebas', style: TextStyle(color: p.muted)), null),
        BillStatus.unpaid => (Text('–', style: TextStyle(color: p.muted)), null),
      };
      return InkWell(onTap: () => _detail(context, s, b, st), child: box(content, color: bg));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Rekap iuran', style: TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Text(fund.name, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          if (plans.length > 1) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final pl in plans)
                ChoiceChip(
                  label: Text(pl.name),
                  selected: _planId == pl.id,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _planId = pl.id),
                ),
            ]),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: StatBox(label: 'Terkumpul dari iuran', value: rp(grand), color: kGood)),
            const SizedBox(width: 8),
            Expanded(child: StatBox(label: 'Anggota', value: '${data.members.length} orang', color: p.primaryText)),
          ]),
          const SizedBox(height: 10),
          Text('Isi kotak = tanggal bayar (tgl/bln). ⏳ = menunggu verifikasi, "Belum" = lewat jatuh tempo, "–" = belum waktunya. '
              'Ketuk kotak untuk detail. Geser tabel ke kanan untuk minggu lainnya.',
              style: TextStyle(color: p.muted, fontSize: 12)),
          if (opening > 0) ...[
            const SizedBox(height: 6),
            Text('Saldo awal ${rp(opening)} (uang yang terkumpul sebelum pakai KASIN) tidak masuk tabel ini.',
                style: TextStyle(color: p.muted, fontSize: 12, fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 12),
          if (periods.isEmpty)
            const EmptyState(icon: Icons.table_chart_outlined, text: 'Belum ada tagihan iuran.')
          else
            Container(
              decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line)),
              clipBehavior: Clip.antiAlias,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // kolom nama (tetap)
                Column(children: [
                  box(const Text('NAMA'), w: _nameW, h: _cellH * 2, bold: true, color: p.soft),
                  for (final m in data.members)
                    box(
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(m.displayName, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.left),
                        ),
                      ),
                      w: _nameW,
                    ),
                  box(const Text('Terkumpul'), w: _nameW, bold: true, color: p.soft),
                ]),
                // minggu-minggu (geser) + total per anggota
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        for (final (i, mo) in months.indexed)
                          box(Text(mo.$1.toUpperCase()), w: _cellW * mo.$2, bold: true, color: monthColors[i % monthColors.length]),
                        box(const Text('TOTAL'), w: _totalW, bold: true, color: p.soft),
                      ]),
                      Row(children: [
                        for (final pr in periods)
                          box(
                            Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(_head(pr).$1, style: const TextStyle(fontWeight: FontWeight.w900)),
                              Text(_head(pr).$2, style: TextStyle(fontSize: 9.5, color: p.muted)),
                            ]),
                            color: p.soft,
                          ),
                        box(const Text('per orang'), w: _totalW, color: p.soft),
                      ]),
                      for (final m in data.members)
                        Row(children: [
                          for (final pr in periods) cellOf(m, pr),
                          box(Text(rp(memberTotal[m.id] ?? 0)), w: _totalW, bold: true),
                        ]),
                      Row(children: [
                        for (final pr in periods) box(Text(rp(periodTotal[pr.index] ?? 0), style: const TextStyle(fontSize: 10.5)), bold: true, color: p.soft),
                        box(Text(rp(grand)), w: _totalW, bold: true, color: fade(kGood, .15)),
                      ]),
                    ]),
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }

  void _detail(BuildContext context, AppState s, Bill b, BillStatus st) {
    final pay = b.paymentId == null ? null : s.paymentById(b.paymentId!);
    final rows = <(String, String)>[
      ('Anggota', s.memberName(b.membershipId)),
      ('Periode', b.period),
      ('Iuran', rp(b.amount)),
      ('Status', st.label),
      if (b.paidAt != null) ('Dibayar', fmtDateTime(b.paidAt!)),
      if (pay != null) ('Metode', pay.method.label),
      if (pay?.verifiedBy != null) ('Disetujui oleh', s.userName(pay!.verifiedBy!)),
      if (b.status == BillStatus.waived && (b.waiveReason ?? '').isNotEmpty) ('Alasan bebas', b.waiveReason!),
    ];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Detail iuran'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 110, child: Text(r.$1, style: TextStyle(color: ctx.pal.muted))),
                Expanded(child: Text(r.$2, style: const TextStyle(fontWeight: FontWeight.w700))),
              ]),
            ),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup'))],
      ),
    );
  }
}
