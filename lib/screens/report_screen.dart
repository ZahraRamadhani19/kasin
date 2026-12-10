import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class ReportTab extends StatefulWidget {
  final String fundId;
  const ReportTab({super.key, required this.fundId});

  @override
  State<ReportTab> createState() => _ReportTabState();
}

class _ReportTabState extends State<ReportTab> {
  int _period = 0;

  (DateTime, DateTime, String) _range() {
    final now = DateTime.now();
    return switch (_period) {
      0 => (DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1), '${monthName(now.month)} ${now.year}'),
      1 => (
          DateTime(now.year, now.month - 1, 1),
          DateTime(now.year, now.month, 1),
          '${monthName(DateTime(now.year, now.month - 1, 1).month)} ${DateTime(now.year, now.month - 1, 1).year}'
        ),
      2 => (DateTime(now.year, 1, 1), DateTime(now.year + 1, 1, 1), 'Tahun ${now.year}'),
      _ => (DateTime(2000), DateTime(now.year, now.month, now.day + 1), 'Sejak kas dibuat'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fund = s.fundById(widget.fundId)!;
    final color = Color(fund.color);
    final (from, to, label) = _range();
    final r = s.report(widget.fundId, from, to);
    final series = s.balanceSeries(widget.fundId);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        chipsWrap([
          for (final (i, l) in [(0, 'Bulan ini'), (1, 'Bulan lalu'), (2, 'Tahun ini'), (3, 'Semua')])
            ChoiceChip(label: Text(l), selected: _period == i, onSelected: (_) => setState(() => _period = i)),
        ]),
        const SizedBox(height: 12),
        Text(label, style: const TextStyle(color: kMuted)),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.9,
          children: [
            StatBox(label: 'Saldo awal', value: rp(r.opening), icon: Icons.account_balance_wallet_outlined),
            StatBox(label: 'Saldo akhir', value: rp(r.closing), icon: Icons.savings_outlined, color: color),
            StatBox(label: 'Pemasukan', value: rp(r.totalIn), icon: Icons.south_west, color: kGood),
            StatBox(label: 'Pengeluaran', value: rp(r.totalOut), icon: Icons.north_east, color: kBad),
          ],
        ),
        const SectionTitle('Perkembangan saldo'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('8 minggu terakhir · saat ini ${rp(series.last)}', style: const TextStyle(color: kMuted, fontSize: 12)),
            const SizedBox(height: 12),
            LineChart(values: series, color: color),
          ]),
        ),
        const SectionTitle('Pengeluaran per kategori'),
        Panel(child: CategoryBars(data: r.outByCategory, color: kBad)),
        const SectionTitle('Pemasukan per kategori'),
        Panel(child: CategoryBars(data: r.inByCategory, color: kGood)),
        if (r.billsDue > 0) ...[
          const SectionTitle('Kepatuhan iuran'),
          Panel(
            child: Row(children: [
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(alignment: Alignment.center, children: [
                  CircularProgressIndicator(value: r.compliance, strokeWidth: 6, color: color, backgroundColor: Colors.grey.shade200),
                  Text('${(r.compliance * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                ]),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text('${r.billsPaid} dari ${r.billsDue} tagihan yang sudah jatuh tempo pada periode ini telah lunas.')),
            ]),
          ),
        ],
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('Salin laporan'),
              onPressed: () => copyText(context, s.reportShareText(widget.fundId, label, r), 'Ringkasan laporan disalin.'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.share),
              label: const Text('Bagikan'),
              onPressed: () => openWhatsApp(context, s.reportShareText(widget.fundId, label, r)),
            ),
          ),
        ]),
      ],
    );
  }
}

class TargetTab extends StatelessWidget {
  final String fundId;
  const TargetTab({super.key, required this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fund = s.fundById(fundId)!;
    final t = s.targetInfo(fundId);
    if (t == null) return const EmptyState(icon: Icons.flag_outlined, text: 'Target belum diatur.');
    final color = Color(fund.color);

    String prediction;
    Color tone;
    if (t.reached) {
      prediction = 'Target sudah tercapai. Selamat!';
      tone = kGood;
    } else if (t.predicted == null) {
      prediction = 'Belum ada setoran, jadi perkiraan belum bisa dihitung. Butuh ${rp(t.neededPerWeek)} per minggu agar tepat waktu.';
      tone = kWarn;
    } else if (t.onTrack) {
      final diff = dateOnly(t.deadline).difference(dateOnly(t.predicted!)).inDays;
      prediction = 'Dengan laju ${rp(t.weeklyRate)} per minggu, target tercapai sekitar ${fmtDateLong(t.predicted!)}, '
          '$diff hari sebelum tenggat.';
      tone = kGood;
    } else {
      final diff = dateOnly(t.predicted!).difference(dateOnly(t.deadline)).inDays;
      prediction = 'Dengan laju ${rp(t.weeklyRate)} per minggu, target baru tercapai sekitar ${fmtDateLong(t.predicted!)}, '
          '$diff hari setelah tenggat. Agar tepat waktu, setiap anggota perlu menambah sekitar '
          '${rp(t.extraPerMemberPerWeek)} per minggu.';
      tone = kWarn;
    }

    final members = s.membersOf(fundId);
    final contrib = <Membership, int>{
      for (final m in members)
        m: s.payments.where((p) => p.membershipId == m.id && p.status == PayStatus.approved).fold(0, (a, p) => a + p.amount),
    };
    final maxC = contrib.values.fold(0, (a, b) => a > b ? a : b);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Panel(
          child: Column(children: [
            SizedBox(
              width: 150,
              height: 150,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(
                  width: 150,
                  height: 150,
                  child: CircularProgressIndicator(value: t.progress, strokeWidth: 12, color: color, backgroundColor: Colors.grey.shade200),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${(t.progress * 100).round()}%', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
                  const Text('terkumpul', style: TextStyle(color: kMuted)),
                ]),
              ]),
            ),
            const SizedBox(height: 16),
            Text('${rp(t.collected)} dari ${rp(t.target)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            Text('Tenggat ${fmtDateLong(t.deadline)} · ${t.daysLeft} hari lagi', style: const TextStyle(color: kMuted)),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: StatBox(label: 'Kekurangan', value: rp(t.remaining), color: t.remaining > 0 ? kBad : kGood)),
          const SizedBox(width: 8),
          Expanded(child: StatBox(label: 'Laju / minggu', value: rp(t.weeklyRate))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: StatBox(label: 'Butuh / minggu', value: rp(t.neededPerWeek))),
          const SizedBox(width: 8),
          Expanded(child: StatBox(label: 'Per anggota / minggu', value: rp(t.neededPerMemberPerWeek))),
        ]),
        const SectionTitle('Prediksi'),
        Panel(
          color: fade(tone, 0.08),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(t.onTrack ? Icons.trending_up : Icons.warning_amber_rounded, color: tone),
            const SizedBox(width: 12),
            Expanded(child: Text(prediction)),
          ]),
        ),
        const SectionTitle('Setoran per anggota'),
        Panel(
          child: Column(children: [
            for (final e in contrib.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  SizedBox(width: 110, child: Text(e.key.displayName, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: maxC == 0 ? 0 : e.value / maxC,
                        minHeight: 10,
                        color: color,
                        backgroundColor: Colors.grey.shade200,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 96, child: Text(rp(e.value), textAlign: TextAlign.right, style: const TextStyle(fontSize: 12))),
                ]),
              ),
          ]),
        ),
      ],
    );
  }
}
