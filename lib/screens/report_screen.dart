import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/backup.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';

(DateTime, DateTime, String) _monthRange(int offset) {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month - offset, 1);
  final end = DateTime(start.year, start.month + 1, 1);
  return (start, end, '${monthName(start.month)} ${start.year}');
}

// ================================================================ Laporan

class ReportTab extends StatefulWidget {
  final String fundId;
  const ReportTab({super.key, required this.fundId});

  @override
  State<ReportTab> createState() => _ReportTabState();
}

class _ReportTabState extends State<ReportTab> {
  int _mode = 1; // 0 minggu · 1 bulan · 2 tahun · 3 semua · 4 pilih tanggal
  int _offset = 0; // 0 = periode sekarang, -1 = sebelumnya, dst.
  DateTimeRange? _custom;

  static const _roman = ['I', 'II', 'III', 'IV'];

  /// Minggu ala KASIN: 4 minggu per bulan (1–7, 8–14, 15–21, 22–akhir).
  (DateTime, DateTime) _weekOf(int offset) {
    final now = DateTime.now();
    final wk = (now.day - 1) ~/ 7;
    final cur = (now.year * 12 + now.month - 1) * 4 + (wk > 3 ? 3 : wk);
    final t = cur + offset;
    final mIdx = (t / 4).floor();
    final w = t - mIdx * 4;
    final start = DateTime(mIdx ~/ 12, mIdx % 12 + 1, w * 7 + 1);
    final end = w < 3 ? DateTime(start.year, start.month, start.day + 7) : DateTime(start.year, start.month + 1, 1);
    return (start, end);
  }

  (DateTime, DateTime, String) _range() {
    final now = DateTime.now();
    switch (_mode) {
      case 0:
        final (a, b) = _weekOf(_offset);
        final w = (a.day - 1) ~/ 7;
        return (a, b, 'Minggu ${_roman[w]} ${monthName(a.month)} ${a.year} · ${dayRange(a, b.subtract(const Duration(days: 1)))}');
      case 1:
        final a = DateTime(now.year, now.month + _offset, 1);
        return (a, DateTime(a.year, a.month + 1, 1), '${monthName(a.month)} ${a.year}');
      case 2:
        final y = now.year + _offset;
        return (DateTime(y, 1, 1), DateTime(y + 1, 1, 1), 'Tahun $y');
      case 4:
        final r = _custom ?? DateTimeRange(start: DateTime(now.year, now.month, 1), end: now);
        return (dateOnly(r.start), dateOnly(r.end).add(const Duration(days: 1)), '${fmtDate(r.start)} – ${fmtDate(r.end)}');
      default:
        return (DateTime(2000), DateTime(now.year, now.month, now.day + 1), 'Sejak kas dibuat');
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: _custom ?? DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'Pilih rentang laporan',
    );
    if (r != null) {
      setState(() {
        _custom = r;
        _mode = 4;
      });
    }
  }

  Widget _periodPicker(BuildContext context, Color color, String label) {
    const modes = [
      (Icons.view_week_rounded, 'Mingguan'),
      (Icons.calendar_view_month_rounded, 'Bulanan'),
      (Icons.event_note_rounded, 'Tahunan'),
      (Icons.all_inclusive_rounded, 'Semua'),
      (Icons.date_range_rounded, 'Pilih tanggal'),
    ];
    final canNav = _mode <= 2;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, const Color(0xFF6D28D9)]),
        boxShadow: [BoxShadow(color: fade(color, .3), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, m) in modes.indexed)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => i == 4
                      ? _pickRange()
                      : setState(() {
                          _mode = i;
                          _offset = 0;
                        }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _mode == i ? Colors.white : Colors.white24,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(m.$1, size: 16, color: _mode == i ? color : Colors.white),
                      const SizedBox(width: 6),
                      Text(m.$2, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: _mode == i ? color : Colors.white)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          if (canNav)
            IconButton.filledTonal(
              style: IconButton.styleFrom(backgroundColor: Colors.white24, foregroundColor: Colors.white),
              onPressed: () => setState(() => _offset--),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
          Expanded(
            child: GestureDetector(
              onTap: _mode == 4 ? _pickRange : null,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a), child: c)),
                child: Column(key: ValueKey(label), children: [
                  Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                  if (canNav && _offset != 0)
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Colors.white70, visualDensity: VisualDensity.compact),
                      onPressed: () => setState(() => _offset = 0),
                      child: const Text('Kembali ke sekarang'),
                    ),
                  if (_mode == 4) const Text('Ketuk untuk ganti tanggal', style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                ]),
              ),
            ),
          ),
          if (canNav)
            IconButton.filledTonal(
              style: IconButton.styleFrom(backgroundColor: Colors.white24, foregroundColor: Colors.white, disabledBackgroundColor: Colors.white10),
              onPressed: _offset >= 0 ? null : () => setState(() => _offset++),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(widget.fundId)!;
    final color = Color(fund.color);
    final (from, to, label) = _range();
    final r = s.report(widget.fundId, from, to);
    final series = s.balanceSeries(widget.fundId);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      children: [
        Panel(
            color: p.tint(const Color(0xFFF97316)),
            border: false,
            onTap: () => Navigator.push(context, pageRoute((_) => RaporScreen(fundId: widget.fundId))),
            child: Row(children: [
              const IconTile(Icons.auto_awesome_rounded, color: Color(0xFFF97316), size: 44),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Rapor kas bulanan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Text('Nilai, anggota paling rajin, siap dibagikan ke grup', style: TextStyle(fontSize: 12.5)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: p.muted),
            ]),
          ),
        const SizedBox(height: 14),
        _periodPicker(context, color, label),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.85,
          children: [
            StatBox(label: 'Saldo di awal periode', value: rp(r.opening), icon: Icons.account_balance_wallet_rounded),
            StatBox(label: 'Saldo di akhir periode', value: rp(r.closing), icon: Icons.savings_rounded, color: color),
            StatBox(label: 'Pemasukan', value: rp(r.totalIn), icon: Icons.south_west_rounded, color: kGood),
            StatBox(label: 'Pengeluaran', value: rp(r.totalOut), icon: Icons.north_east_rounded, color: kBad),
          ],
        ),
        const SectionTitle('Perkembangan saldo'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('8 minggu terakhir · saat ini ${rp(series.last)}', style: TextStyle(color: p.muted, fontSize: 12)),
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
                width: 60,
                height: 60,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox(
                    width: 60,
                    height: 60,
                    child: CircularProgressIndicator(value: r.compliance, strokeWidth: 7, color: color, backgroundColor: p.line, strokeCap: StrokeCap.round),
                  ),
                  Text('${(r.compliance * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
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
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Salin'),
              onPressed: () => copyText(context, s.reportShareText(widget.fundId, label, r), 'Ringkasan laporan disalin.'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.share_rounded),
              label: const Text('Bagikan'),
              onPressed: () => openWhatsApp(context, s.reportShareText(widget.fundId, label, r)),
            ),
          ),
        ]),
        if (s.canManage(widget.fundId)) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: fade(kGood, .08),
              border: Border.all(color: fade(kGood, .35)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.cloud_download_rounded, color: kGood),
                SizedBox(width: 8),
                Expanded(child: Text('Cadangan data kas', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
              ]),
              const SizedBox(height: 6),
              Text('Unduh semua anggota, transaksi, tagihan, pembayaran, dan pengajuan dalam satu file (bisa dibuka di Excel / Google Sheets). '
                  'Simpan di Google Drive sebagai cadangan. Isinya data pribadi anggota, jadi jangan dibagikan sembarangan.',
                  style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kGood),
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Unduh cadangan (CSV)'),
                  onPressed: () async {
                    try {
                      await shareCsvBackup(s.backupFileName(widget.fundId), s.backupCsv(widget.fundId));
                    } catch (e) {
                      if (context.mounted) toast(context, 'Gagal membuat cadangan: $e');
                    }
                  },
                ),
              ),
            ]),
          ),
        ],
      ],
    );
  }
}

// ================================================================ Rapor bulanan

class RaporScreen extends StatefulWidget {
  final String fundId;
  const RaporScreen({super.key, required this.fundId});

  @override
  State<RaporScreen> createState() => _RaporScreenState();
}

class _RaporScreenState extends State<RaporScreen> {
  int _offset = 0;

  String _grade(ReportData r) {
    if (r.billsDue == 0) return '-';
    final pct = r.compliance * 100;
    if (pct >= 90) return 'A';
    if (pct >= 75) return 'B';
    if (pct >= 60) return 'C';
    return 'D';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(widget.fundId)!;
    final color = Color(fund.color);
    final (from, to, label) = _monthRange(_offset);
    final d = s.rapor(widget.fundId, from, to, label);
    final r = d.report;
    const medal = [Color(0xFFF5B301), Color(0xFF9CA3AF), Color(0xFFCD7F32)];

    return Scaffold(
      appBar: AppBar(title: const Text('Rapor kas', style: TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          chipsWrap([
            for (final (i, l) in [(0, 'Bulan ini'), (1, 'Bulan lalu'), (2, '2 bulan lalu')])
              ChoiceChip(
                label: Text(l),
                selected: _offset == i,
                showCheckmark: false,
                selectedColor: p.soft,
                labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _offset == i ? p.primaryText : p.muted),
                side: BorderSide(color: _offset == i ? p.primary : p.line),
                onSelected: (_) => setState(() => _offset = i),
              ),
          ]),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: p.line),
              boxShadow: [BoxShadow(color: fade(color, 0.18), blurRadius: 30, offset: const Offset(0, 16), spreadRadius: -12)],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HeroCard(
                color: color,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('RAPOR KAS', style: TextStyle(color: Colors.white.withAlpha(220), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 2)),
                      const SizedBox(height: 4),
                      Text(fund.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                      Text(label, style: TextStyle(color: Colors.white.withAlpha(220), fontSize: 13)),
                    ]),
                  ),
                  Container(
                    width: 70,
                    height: 70,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(_grade(r), style: TextStyle(color: color, fontSize: 34, fontWeight: FontWeight.w800)),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.headline, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.1,
                    children: [
                      _MiniStat(label: 'Saldo akhir', value: rp(r.closing), color: color),
                      _MiniStat(label: 'Kepatuhan', value: r.billsDue == 0 ? '-' : '${(r.compliance * 100).round()}%', color: kGood),
                      _MiniStat(label: 'Masuk', value: rp(r.totalIn), color: kGood),
                      _MiniStat(label: 'Keluar', value: rp(r.totalOut), color: kBad),
                    ],
                  ),
                  if (d.top.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text('Paling rajin', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 8),
                    for (var i = 0; i < d.top.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(color: medal[i], shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(d.top[i].$1.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('Level ${d.top[i].$2.level} · ${d.top[i].$2.onTime}x tepat waktu', style: TextStyle(color: p.muted, fontSize: 12)),
                            ]),
                          ),
                          StreakChip(d.top[i].$2.streak),
                        ]),
                      ),
                  ],
                  if (d.biggestOut != null) ...[
                    const SizedBox(height: 14),
                    Row(children: [
                      const IconTile(Icons.receipt_long_rounded, color: kBad, size: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Pengeluaran terbesar', style: TextStyle(color: p.muted, fontSize: 12)),
                          Text('${d.biggestOut!.note} · ${rp(d.biggestOut!.amount)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ]),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: p.tint(d.lateMembers == 0 ? kGood : kWarn), borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      Icon(d.lateMembers == 0 ? Icons.celebration_rounded : Icons.alarm_rounded, color: d.lateMembers == 0 ? kGood : kWarn),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          d.lateMembers == 0
                              ? 'Semua ${d.memberCount} anggota bebas tunggakan!'
                              : '${d.lateMembers} dari ${d.memberCount} anggota masih menunggak. Semangat lunasi!',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
            icon: const Icon(Icons.share_rounded),
            label: const Text('Bagikan rapor ke grup WhatsApp', style: TextStyle(fontWeight: FontWeight.w800)),
            onPressed: () => openWhatsApp(context, s.raporShareText(widget.fundId, d)),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Salin teks rapor'),
            onPressed: () => copyText(context, s.raporShareText(widget.fundId, d), 'Rapor disalin.'),
          ),
          const SizedBox(height: 10),
          Text('Tip: screenshot kartu rapor di atas lalu kirim ke grup supaya lebih menarik.',
              textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: p.tint(color), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(label, style: TextStyle(color: p.muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w800))),
      ]),
    );
  }
}

// ================================================================ Target

class TargetTab extends StatelessWidget {
  final String fundId;
  const TargetTab({super.key, required this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(fundId)!;
    final t = s.targetInfo(fundId);
    if (t == null) return const EmptyState(icon: Icons.flag_rounded, text: 'Target belum diatur.');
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
      prediction = 'Dengan laju ${rp(t.weeklyRate)} per minggu, target tercapai sekitar ${fmtDateLong(t.predicted!)}, $diff hari sebelum tenggat.';
      tone = kGood;
    } else {
      final diff = dateOnly(t.predicted!).difference(dateOnly(t.deadline)).inDays;
      prediction = 'Dengan laju ${rp(t.weeklyRate)} per minggu, target baru tercapai sekitar ${fmtDateLong(t.predicted!)}, '
          '$diff hari setelah tenggat. Agar tepat waktu, setiap anggota perlu menambah sekitar ${rp(t.extraPerMemberPerWeek)} per minggu.';
      tone = kWarn;
    }

    final members = s.membersOf(fundId);
    final contrib = <Membership, int>{
      for (final m in members)
        m: s.payments.where((x) => x.membershipId == m.id && x.status == PayStatus.approved).fold(0, (a, x) => a + x.amount),
    };
    final maxC = contrib.values.fold(0, (a, b) => a > b ? a : b);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        Panel(
          child: Column(children: [
            const SizedBox(height: 6),
            SizedBox(
              width: 160,
              height: 160,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(
                  width: 160,
                  height: 160,
                  child: CircularProgressIndicator(value: t.progress, strokeWidth: 14, color: color, backgroundColor: p.line, strokeCap: StrokeCap.round),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${(t.progress * 100).round()}%', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                  Text('terkumpul', style: TextStyle(color: p.muted)),
                ]),
              ]),
            ),
            const SizedBox(height: 16),
            Text('${rp(t.collected)} dari ${rp(t.target)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            Text('Tenggat ${fmtDateLong(t.deadline)} · ${t.daysLeft} hari lagi', style: TextStyle(color: p.muted)),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: StatBox(label: 'Kekurangan', value: rp(t.remaining), color: t.remaining > 0 ? kBad : kGood)),
          const SizedBox(width: 10),
          Expanded(child: StatBox(label: 'Laju / minggu', value: rp(t.weeklyRate))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: StatBox(label: 'Butuh / minggu', value: rp(t.neededPerWeek))),
          const SizedBox(width: 10),
          Expanded(child: StatBox(label: 'Per anggota / minggu', value: rp(t.neededPerMemberPerWeek))),
        ]),
        const SectionTitle('Prediksi'),
        Panel(
          color: p.tint(tone),
          border: false,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(t.onTrack ? Icons.trending_up_rounded : Icons.warning_amber_rounded, color: tone),
            const SizedBox(width: 12),
            Expanded(child: Text(prediction, style: const TextStyle(height: 1.4))),
          ]),
        ),
        const SectionTitle('Setoran per anggota'),
        Panel(
          child: Column(children: [
            for (final e in contrib.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  SizedBox(width: 110, child: Text(e.key.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                  Expanded(child: ProgressBar(value: maxC == 0 ? 0 : e.value / maxC, color: color, height: 10)),
                  const SizedBox(width: 8),
                  SizedBox(width: 96, child: Text(rp(e.value), textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                ]),
              ),
          ]),
        ),
      ],
    );
  }
}
