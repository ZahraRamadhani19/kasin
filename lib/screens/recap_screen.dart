import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/backup.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/money_art.dart';
import '../widgets/motion.dart';
import 'fund_detail_screen.dart';

/// Rekap iuran ala spreadsheet: baris = anggota, kolom = Minggu I–IV per bulan,
/// isi = tanggal bayar. Pemilik/bendahara bisa langsung mencentang siapa yang sudah bayar.
class RecapScreen extends StatefulWidget {
  final String fundId;
  /// Langsung buka pengaturan "rekap dari awal kas" (dipakai dari banner saldo awal).
  final bool openHistory;
  const RecapScreen({super.key, required this.fundId, this.openHistory = false});

  @override
  State<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends State<RecapScreen> {
  String? _planId;
  final _hScroll = ScrollController();
  bool _scrolled = false;
  bool _historyOpened = false;

  static const _noW = 44.0;
  static const _nameW = 150.0;
  static const _cellW = 86.0;
  static const _cellH = 58.0;
  static const _headH = 40.0;
  static const _totalW = 108.0;

  // warna bulan bergiliran, mirip spreadsheet: pink, toska, ungu, emas
  static const _monthBg = [Color(0xFFF7C6D0), Color(0xFFA9D8DC), Color(0xFFDDB5E3), Color(0xFFFFD99A), Color(0xFFBFD7FF), Color(0xFFC8EBC0)];
  static const _monthFg = [Color(0xFF8A1538), Color(0xFF0E5E66), Color(0xFF6B2275), Color(0xFF8A5300), Color(0xFF1E3A8A), Color(0xFF256B1E)];
  static const _roman = ['I', 'II', 'III', 'IV'];

  @override
  void dispose() {
    _hScroll.dispose();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  /// ("Minggu III", "15–21 Des") dari periode mingguan.
  (String, String) _head(Period pr) {
    final range = RegExp(r'\((.*)\)').firstMatch(pr.label)?.group(1) ?? fmtDate(pr.due);
    if (pr.label.startsWith('Minggu ')) {
      final w = min((pr.due.day - 1) ~/ 7 + 1, 4);
      return ('Minggu ${_roman[w - 1]}', range);
    }
    if (pr.label.startsWith('Periode ')) return ('Periode', range);
    return (pr.label, '');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(widget.fundId);
    if (fund == null || s.myMembership(widget.fundId) == null) {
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
    final plan = plans.firstWhere((x) => x.id == _planId, orElse: () => plans.first);
    final manage = s.canManage(widget.fundId);
    final seeAll = manage || s.canApprove(widget.fundId) || fund.transparent;
    final me = s.myMembership(widget.fundId)!;

    final data = s.compliance(widget.fundId, plan.id);
    final members = seeAll ? data.members : data.members.where((m) => m.id == me.id).toList();
    final today = dateOnly(DateTime.now());
    // kolom: dari awal rekap sampai akhir bulan depan (bertambah sendiri seiring waktu),
    // plus periode lain yang sudah punya tagihan (misal bayar di muka lebih jauh)
    final until = DateTime(today.year, today.month + 2, 0);
    final byIndex = <int, Period>{for (final pr in s.recapPeriods(plan, until)) pr.index: pr};
    for (final pr in data.periods) {
      byIndex.putIfAbsent(pr.index, () => pr);
    }
    final periods = byIndex.values.toList()..sort((a, b) => a.index.compareTo(b.index));

    int paidOf(Bill? b) => b != null && b.status == BillStatus.paid ? b.amount : 0;
    final memberTotal = {for (final m in members) m.id: periods.fold(0, (a, pr) => a + paidOf(data.cells['${m.id}|${pr.index}']))};
    final periodTotal = {for (final pr in periods) pr.index: members.fold(0, (a, m) => a + paidOf(data.cells['${m.id}|${pr.index}']))};
    final grand = memberTotal.values.fold(0, (a, b) => a + b);
    var dueCells = 0, paidCells = 0, lateCells = 0;
    for (final m in members) {
      for (final pr in periods) {
        final b = data.cells['${m.id}|${pr.index}'];
        if (b == null || b.status == BillStatus.waived || dateOnly(b.due).isAfter(today)) continue;
        dueCells++;
        final st = s.statusOf(b);
        if (st == BillStatus.paid) paidCells++;
        if (st == BillStatus.overdue) lateCells++;
      }
    }
    final rate = dueCells == 0 ? 1.0 : paidCells / dueCells;

    // kelompok bulan untuk baris judul paling atas
    final months = <(DateTime, int)>[];
    for (final pr in periods) {
      if (months.isNotEmpty && months.last.$1.month == pr.due.month && months.last.$1.year == pr.due.year) {
        months[months.length - 1] = (months.last.$1, months.last.$2 + 1);
      } else {
        months.add((DateTime(pr.due.year, pr.due.month), 1));
      }
    }
    final monthIdx = <int, int>{}; // periodIndex → nomor warna bulan
    var mi = 0, k = 0;
    for (final mo in months) {
      for (var j = 0; j < mo.$2; j++) {
        monthIdx[periods[k++].index] = mi;
      }
      mi++;
    }

    if (widget.openHistory && !_historyOpened && manage) {
      _historyOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _editHistory(context, s, plan);
      });
    }
    if (!_scrolled) {
      _scrolled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_hScroll.hasClients) {
          _hScroll.animateTo(_hScroll.position.maxScrollExtent, duration: const Duration(milliseconds: 900), curve: Curves.easeOutCubic);
        }
      });
    }

    final fundColor = Color(fund.color);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        title: const Text('Rekap iuran', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          if (periods.isNotEmpty && members.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kGood),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('Excel', style: TextStyle(fontWeight: FontWeight.w900)),
                onPressed: () async {
                  try {
                    await shareCsvBackup(_fileName(fund), _csv(s, fund, data, members, periods, memberTotal, periodTotal, grand));
                  } catch (e) {
                    if (context.mounted) toast(context, 'Gagal membuat file: $e');
                  }
                },
              ),
            ),
        ],
      ),
      extendBodyBehindAppBar: false,
      body: Backdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            FadeSlideIn(child: _hero(context, s, fund, fundColor, grand, rate, members.length, periods.where((pr) => !dateOnly(pr.due).isAfter(today)).length, lateCells, seeAll)),
            if (plans.length > 1) ...[
              const SizedBox(height: 12),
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
            if (manage) ...[
              const SizedBox(height: 12),
              FadeSlideIn(index: 1, child: _historyCard(context, s, plan)),
            ],
            const SizedBox(height: 14),
            FadeSlideIn(index: 2, child: _legend(context)),
            const SizedBox(height: 12),
            if (periods.isEmpty || members.isEmpty)
              const EmptyState(icon: Icons.table_chart_outlined, text: 'Belum ada tagihan iuran.')
            else
              FadeSlideIn(
                index: 3,
                child: Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: fade(fundColor, .35), width: 1.4),
                    boxShadow: [BoxShadow(color: fade(fundColor, .18), blurRadius: 24, offset: const Offset(0, 10))],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // ---- kolom tetap: NO + NAMA
                    Column(children: [
                      _fixedHead(context, fundColor),
                      for (final (i, m) in members.indexed)
                        manage
                            ? InkWell(
                                onTap: () => showModalBottomSheet(
                                  context: context,
                                  showDragHandle: true,
                                  isScrollControlled: true,
                                  backgroundColor: context.pal.surface,
                                  builder: (_) => MemberSheet(membershipId: m.id),
                                ),
                                child: _nameCell(context, s, i, m, data, periods, fundColor),
                              )
                            : _nameCell(context, s, i, m, data, periods, fundColor),
                      _corner(context, 'TERKUMPUL', fundColor),
                    ]),
                    // ---- minggu-minggu (geser) + total per anggota
                    Expanded(
                      child: Scrollbar(
                        controller: _hScroll,
                        thumbVisibility: true,
                        child: SingleChildScrollView(
                          controller: _hScroll,
                          scrollDirection: Axis.horizontal,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              for (final (i, mo) in months.indexed)
                                _box(
                                  Text('${monthName(mo.$1.month).toUpperCase()} ${mo.$1.year}',
                                      style: TextStyle(color: _monthFg[i % _monthFg.length], fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                                  w: _cellW * mo.$2,
                                  h: _headH,
                                  gradient: LinearGradient(colors: [_monthBg[i % _monthBg.length], fade(_monthBg[i % _monthBg.length], .7)]),
                                ),
                              _box(const Text('TOTAL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                                  w: _totalW, h: _headH, gradient: LinearGradient(colors: [fundColor, const Color(0xFF6D28D9)])),
                            ]),
                            Row(children: [
                              for (final pr in periods) _weekHead(context, s, pr, monthIdx[pr.index] ?? 0, manage, data, members),
                              _box(Text('per orang', style: TextStyle(color: p.muted, fontWeight: FontWeight.w700, fontSize: 12)),
                                  w: _totalW, h: _cellH, color: p.soft),
                            ]),
                            for (final (r, m) in members.indexed)
                              Row(children: [
                                for (final (c, pr) in periods.indexed) _cell(context, s, data.cells['${m.id}|${pr.index}'], r, c, manage, monthIdx[pr.index] ?? 0),
                                _box(
                                  AnimatedMoney(memberTotal[m.id] ?? 0, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                                  w: _totalW,
                                  color: r.isEven ? null : fade(p.soft, .5),
                                ),
                              ]),
                            Row(children: [
                              for (final pr in periods)
                                _box(
                                  Text(rp(periodTotal[pr.index] ?? 0), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                                  color: fade(_monthBg[(monthIdx[pr.index] ?? 0) % _monthBg.length], .45),
                                ),
                              _box(
                                AnimatedMoney(grand, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13.5)),
                                w: _totalW,
                                gradient: const LinearGradient(colors: [kGood, Color(0xFF059669)]),
                              ),
                            ]),
                          ]),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 12),
            Text(
              manage
                  ? '👆 Ketuk kotak untuk mencentang lunas atau melihat detail. Ketuk judul minggu untuk mencentang satu minggu sekaligus. Ketuk nama untuk atur / hapus anggota. Anggota otomatis dapat notifikasi.'
                  : seeAll
                      ? 'Ketuk kotak untuk melihat detail pembayaran. Geser tabel ke kanan/kiri untuk minggu lainnya.'
                      : 'Ini rekap iuranmu sejak awal. Ketuk kotak untuk melihat detailnya.',
              style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  String _fileName(Fund fund) {
    final clean = fund.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    final d = DateTime.now();
    return 'Rekap-${clean.isEmpty ? 'kas' : clean}-${d.year}-${_two(d.month)}-${_two(d.day)}.csv';
  }

  /// Tabel rekap ala spreadsheet (dibuka di Excel / Google Sheets), pemisah titik koma.
  String _csv(AppState s, Fund fund, ComplianceData data, List<Membership> members, List<Period> periods,
      Map<String, int> memberTotal, Map<int, int> periodTotal, int grand) {
    String c(Object? v) {
      final t = (v ?? '').toString().replaceAll('\n', ' ');
      return (t.contains(';') || t.contains('"')) ? '"${t.replaceAll('"', '""')}"' : t;
    }

    final out = StringBuffer();
    void row(List<Object?> cells) => out.writeln(cells.map(c).join(';'));
    row(['REKAP IURAN ${fund.name.toUpperCase()}']);
    row(['Diunduh ${fmtDateTime(DateTime.now())}']);
    row([]);
    // baris 1: nama bulan (diulang di tiap kolom minggunya supaya mudah difilter)
    row(['NO', 'NAMA', for (final pr in periods) '${monthName(pr.due.month).toUpperCase()} ${pr.due.year}', 'TOTAL']);
    row(['', '', for (final pr in periods) '${_head(pr).$1} (${_head(pr).$2})', 'per orang']);
    final today = dateOnly(DateTime.now());
    for (final (i, m) in members.indexed) {
      row([
        '${i + 1}',
        m.displayName,
        for (final pr in periods)
          () {
            final b = data.cells['${m.id}|${pr.index}'];
            if (b == null) return '-';
            final st = s.statusOf(b);
            if (st == BillStatus.paid && b.paymentId == kSaldoAwal) return 'Lunas (saldo awal)';
            if (st == BillStatus.paid) return b.paidAt == null ? 'Lunas' : 'Lunas ${_two(b.paidAt!.day)}/${_two(b.paidAt!.month)}/${b.paidAt!.year}';
            if (st == BillStatus.pending) return 'Dicek';
            if (st == BillStatus.waived) return 'Bebas';
            return dateOnly(b.due).isAfter(today) ? '-' : 'Belum';
          }(),
        memberTotal[m.id] ?? 0,
      ]);
    }
    row(['', 'TERKUMPUL', for (final pr in periods) periodTotal[pr.index] ?? 0, grand]);
    return out.toString();
  }

  // ============================================================ bagian atas

  Widget _hero(BuildContext context, AppState s, Fund fund, Color c, int grand, double rate, int people, int weeks, int late, bool seeAll) {
    final pct = (rate * 100).round();
    final opening = s.txns.where((t) => t.fundId == fund.id && t.source == 'saldo_awal' && !t.corrected).fold(0, (a, t) => a + t.amount);
    final balance = s.balance(fund.id);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c, const Color(0xFF6D28D9)]),
        boxShadow: [BoxShadow(color: fade(c, .35), blurRadius: 26, offset: const Offset(0, 12))],
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(right: -10, top: -14, child: Opacity(opacity: .25, child: Bob(child: const Coin(size: 54)))),
        Positioned(right: 70, bottom: -18, child: Opacity(opacity: .18, child: Bob(child: const Coin(size: 34)))),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(fund.name, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(seeAll ? 'Saldo kas sekarang' : 'Total iuranmu', style: const TextStyle(color: Colors.white, fontSize: 13)),
              AnimatedMoney(seeAll ? balance : grand, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (seeAll && opening > 0) _heroChip(Icons.savings_rounded, 'Saldo awal ${rp(opening)}'),
                if (seeAll) _heroChip(Icons.payments_rounded, 'Iuran tercatat ${rp(s.txns.where((t) => t.fundId == fund.id && t.source == 'payment' && !t.corrected).fold(0, (a, t) => a + t.amount))}'),
                _heroChip(Icons.groups_rounded, '$people orang'),
                _heroChip(Icons.date_range_rounded, '$weeks minggu'),
                if (late > 0) _heroChip(Icons.warning_amber_rounded, '$late telat', hot: true) else _heroChip(Icons.verified_rounded, 'Aman semua'),
              ]),
            ]),
          ),
          const SizedBox(width: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: rate),
            duration: const Duration(milliseconds: 1300),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => SizedBox(
              width: 92,
              height: 92,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CircularProgressIndicator(value: v, strokeWidth: 9, backgroundColor: Colors.white24, color: Colors.white, strokeCap: StrokeCap.round),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${(v * 100).round()}%', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                  Text(pct >= 100 ? 'lunas 🔥' : 'tertib', style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _heroChip(IconData icon, String text, {bool hot = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: hot ? const Color(0x55FFD54F) : Colors.white24, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
        ]),
      );

  Widget _historyCard(BuildContext context, AppState s, BillingPlan plan) {
    final p = context.pal;
    final start = s.recapStart(plan);
    return Panel(
      onTap: () => _editHistory(context, s, plan),
      child: Row(children: [
        const IconTile(Icons.history_edu_rounded, color: Color(0xFF7C3AED), size: 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Rekap mulai ${fmtDate(start)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 2),
            Text(
              plan.coveredUntil == null
                  ? 'Kas sudah jalan sebelum pakai KASIN? Ketuk untuk menampilkan rekap dari awal (misal Oktober).'
                  : 'Lunas lewat saldo awal sampai ${fmtDate(plan.coveredUntil!)} · ketuk untuk ubah',
              style: TextStyle(color: p.muted, fontSize: 12.5),
            ),
          ]),
        ),
        const Icon(Icons.edit_calendar_rounded, color: Color(0xFF7C3AED)),
      ]),
    );
  }

  Widget _legend(BuildContext context) {
    Widget chip(Widget icon, String label, Color c) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: fade(c, .12), borderRadius: BorderRadius.circular(20), border: Border.all(color: fade(c, .35))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            icon,
            const SizedBox(width: 5),
            Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 11.5)),
          ]),
        );
    return Wrap(spacing: 8, runSpacing: 8, children: [
      chip(const Icon(Icons.check_circle_rounded, size: 14, color: kGood), 'Lunas + tgl bayar', kGood),
      chip(const Icon(Icons.savings_rounded, size: 14, color: Color(0xFF0EA371)), 'Lunas (sebelum pakai KASIN)', const Color(0xFF0EA371)),
      chip(const Icon(Icons.hourglass_top_rounded, size: 14, color: kWarn), 'Dicek', kWarn),
      chip(const Icon(Icons.close_rounded, size: 14, color: kBad), 'Belum bayar', kBad),
      chip(Icon(Icons.more_horiz_rounded, size: 14, color: context.pal.muted), 'Belum waktunya', context.pal.muted),
    ]);
  }

  // ============================================================ tabel

  Widget _box(Widget child, {double w = _cellW, double h = _cellH, Color? color, Gradient? gradient}) => Container(
        width: w,
        height: h,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: gradient == null ? color : null,
          gradient: gradient,
          border: Border.all(color: const Color(0x14000000), width: .7),
        ),
        child: child,
      );

  Widget _fixedHead(BuildContext context, Color c) => Container(
        width: _noW + _nameW,
        height: _headH + _cellH,
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c, const Color(0xFF6D28D9)])),
        child: const Row(children: [
          SizedBox(width: _noW, child: Center(child: Text('NO', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)))),
          Expanded(child: Text('NAMA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5))),
        ]),
      );

  Widget _corner(BuildContext context, String text, Color c) => Container(
        width: _noW + _nameW,
        height: _cellH,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fade(c, .14)),
        child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
      );

  Widget _nameCell(BuildContext context, AppState s, int i, Membership m, ComplianceData data, List<Period> periods, Color c) {
    final p = context.pal;
    final today = dateOnly(DateTime.now());
    final allPaid = periods.every((pr) {
      final b = data.cells['${m.id}|${pr.index}'];
      return b == null || dateOnly(b.due).isAfter(today) || s.statusOf(b) == BillStatus.paid || b.status == BillStatus.waived;
    });
    return Container(
      width: _noW + _nameW,
      height: _cellH,
      decoration: BoxDecoration(
        color: i.isEven ? p.surface : fade(p.soft, .5),
        border: Border.all(color: const Color(0x14000000), width: .7),
      ),
      child: Row(children: [
        SizedBox(width: _noW, child: Center(child: Text('${i + 1}.', style: TextStyle(color: p.muted, fontWeight: FontWeight.w800)))),
        Avatar(m.displayName, radius: 14, color: c),
        const SizedBox(width: 8),
        Expanded(
          child: Text(m.displayName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        ),
        if (allPaid) const Padding(padding: EdgeInsets.only(right: 6), child: Pulse(child: Text('🔥', style: TextStyle(fontSize: 15)))),
      ]),
    );
  }

  Widget _weekHead(BuildContext context, AppState s, Period pr, int month, bool manage, ComplianceData data, List<Membership> members) {
    final (title, range) = _head(pr);
    final bg = _monthBg[month % _monthBg.length];
    final fg = _monthFg[month % _monthFg.length];
    final head = _box(
      Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 12.5)),
        const SizedBox(height: 2),
        Text(range, style: TextStyle(color: fade(fg, .8), fontSize: 10, fontWeight: FontWeight.w700)),
      ]),
      color: fade(bg, .55),
    );
    if (!manage) return head;
    final open = members
        .map((m) => data.cells['${m.id}|${pr.index}'])
        .whereType<Bill>()
        .where((b) => b.status == BillStatus.unpaid && b.paymentId == null)
        .toList();
    return InkWell(
      onTap: open.isEmpty
          ? () => toast(context,
              dateOnly(pr.due).isAfter(dateOnly(DateTime.now())) && members.every((m) => data.cells['${m.id}|${pr.index}'] == null)
                  ? '${pr.label} belum dimulai. Tagihannya muncul otomatis saat minggunya tiba.'
                  : '${pr.label}: semua sudah lunas / dicek 🎉')
          : () async {
              final ok = await confirm(context,
                  title: 'Centang ${open.length} anggota lunas?',
                  message: 'Semua yang belum bayar ${pr.label} dicatat lunas tunai (${rp(open.fold(0, (a, b) => a + b.amount))}). Mereka dapat notifikasi.',
                  ok: 'Centang semua');
              if (!ok || !context.mounted) return;
              var n = 0;
              for (final b in open) {
                if (s.markBillCash(b.id).ok) n++;
              }
              if (!context.mounted) return;
              await showCelebration(context,
                  color: kGood, icon: Icons.done_all_rounded, title: '$n anggota lunas! 🎉', subtitle: pr.label, button: 'Mantap');
            },
      child: head,
    );
  }

  Widget _cell(BuildContext context, AppState s, Bill? b, int row, int col, bool manage, int month) {
    final p = context.pal;
    final zebra = row.isEven ? null : fade(p.soft, .5);
    if (b == null) return _box(Text('–', style: TextStyle(color: fade(p.muted, .6), fontSize: 16)), color: zebra);
    final st = s.statusOf(b);
    final saldoAwal = b.paymentId == kSaldoAwal;
    final future = dateOnly(b.due).isAfter(dateOnly(DateTime.now()));

    Widget pill(Color c, Widget child, {bool solid = false}) => Container(
          width: _cellW - 12,
          height: _cellH - 14,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: solid ? LinearGradient(colors: [c, fade(c, .78)]) : null,
            color: solid ? null : fade(c, .12),
            border: Border.all(color: fade(c, .45)),
          ),
          child: child,
        );

    final Widget inner = switch (st) {
      BillStatus.paid when saldoAwal => pill(
          const Color(0xFF0EA371),
          const Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.check_circle_rounded, size: 15, color: Colors.white),
            Text('Lunas', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white)),
            Text('saldo awal', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: Colors.white70)),
          ]),
          solid: true),
      BillStatus.paid => pill(
          kGood,
          Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_rounded, size: 15, color: Colors.white),
            Text(b.paidAt == null ? 'Lunas' : '${_two(b.paidAt!.day)}/${_two(b.paidAt!.month)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white)),
          ]),
          solid: true),
      BillStatus.pending => pill(
          kWarn,
          const Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.hourglass_top_rounded, size: 15, color: kWarn),
            Text('Dicek', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: kWarn)),
          ])),
      BillStatus.overdue => Pulse(
          scale: 1.05,
          child: pill(
              kBad,
              const Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.close_rounded, size: 15, color: kBad),
                Text('Belum', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: kBad)),
              ])),
        ),
      BillStatus.waived => pill(p.muted, Text('Bebas', style: TextStyle(fontSize: 11, color: p.muted, fontWeight: FontWeight.w700))),
      BillStatus.unpaid => future
          ? Text('–', style: TextStyle(color: p.muted, fontSize: 16))
          : pill(kBad, const Text('Belum', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: kBad))),
    };

    return TweenAnimationBuilder<double>(
      key: ValueKey('${b.id}-${b.status.name}-${b.paymentId}'),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + min(row * 40 + col * 25, 700)),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Transform.scale(scale: .55 + .45 * v, child: Opacity(opacity: v.clamp(0.0, 1.0), child: child)),
      child: InkWell(
        onTap: () => _cellSheet(context, s, b, st, manage),
        child: _box(inner, color: zebra),
      ),
    );
  }

  // ============================================================ aksi

  Future<void> _cellSheet(BuildContext context, AppState s, Bill b, BillStatus st, bool manage) async {
    final pay = (b.paymentId == null || b.paymentId == kSaldoAwal) ? null : s.paymentById(b.paymentId!);
    final saldoAwal = b.paymentId == kSaldoAwal;
    final rows = <(String, String)>[
      ('Anggota', s.memberName(b.membershipId)),
      ('Periode', b.period),
      ('Iuran', rp(b.amount)),
      ('Status', saldoAwal ? 'Lunas (saldo awal)' : st.label),
      if (b.paidAt != null) ('Dibayar', fmtDateTime(b.paidAt!)),
      if (pay != null) ('Metode', pay.method.label),
      if (pay?.verifiedBy != null) ('Dicatat oleh', s.userName(pay!.verifiedBy!)),
    ];
    final canCash = manage && (st == BillStatus.unpaid || st == BillStatus.overdue || st == BillStatus.pending) && !saldoAwal;
    final canSaldo = manage && (saldoAwal || ((st == BillStatus.unpaid || st == BillStatus.overdue) && b.paymentId == null));
    final p = context.pal;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: p.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Avatar(s.memberName(b.membershipId), radius: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text('${s.memberName(b.membershipId)} · ${b.period}',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16.5)),
              ),
            ]),
            const SizedBox(height: 12),
            Panel(
              child: Column(children: [
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 110, child: Text(r.$1, style: TextStyle(color: p.muted))),
                      Expanded(child: Text(r.$2, style: const TextStyle(fontWeight: FontWeight.w800))),
                    ]),
                  ),
              ]),
            ),
            if (canCash) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: kGood),
                icon: const Icon(Icons.check_circle_rounded),
                label: Text(st == BillStatus.pending ? 'Setujui pembayarannya' : 'Centang lunas (sudah terima uang)',
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                onPressed: () async {
                  Navigator.pop(ctx);
                  final r = s.markBillCash(b.id);
                  if (!context.mounted) return;
                  if (!r.ok) return showResult(context, r);
                  await showCelebration(context,
                      color: kGood, icon: Icons.verified_rounded, title: 'Lunas! 🎉', subtitle: r.message, button: 'Sip');
                },
              ),
            ],
            if (canSaldo) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), foregroundColor: const Color(0xFF7C3AED)),
                icon: Icon(saldoAwal ? Icons.undo_rounded : Icons.savings_rounded),
                label: Text(saldoAwal ? 'Lepas tanda saldo awal (jadi belum bayar)' : 'Tandai lunas lewat saldo awal'),
                onPressed: () {
                  Navigator.pop(ctx);
                  showResult(context, s.toggleBillSaldoAwal(b.id));
                },
              ),
              if (!saldoAwal)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Pakai "saldo awal" untuk minggu yang uangnya sudah termasuk di saldo awal kas, supaya saldo tidak dihitung dua kali.',
                      style: TextStyle(color: p.muted, fontSize: 11.5)),
                ),
            ],
            if (manage && pay != null && pay.status == PayStatus.approved) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: kBad),
                icon: const Icon(Icons.undo_rounded),
                label: const Text('Batalkan pembayaran ini'),
                onPressed: () async {
                  Navigator.pop(ctx);
                  final reason = await askText(context, title: 'Alasan pembatalan', hint: 'Contoh: salah centang', ok: 'Batalkan');
                  if (reason == null || !context.mounted) return;
                  showResult(context, s.cancelPayment(pay.id, reason));
                },
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Future<void> _editHistory(BuildContext context, AppState s, BillingPlan plan) async {
    final opening = s.txns.where((t) => t.fundId == plan.fundId && t.source == 'saldo_awal').map((t) => t.date).fold<DateTime?>(
        null, (a, d) => a == null || d.isBefore(a) ? d : a);
    var from = plan.countFrom ?? opening ?? plan.start;
    if (from.isAfter(plan.start)) from = plan.start;
    DateTime? covered = plan.coveredUntil;
    final picked = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.pal.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final p = ctx.pal;
          // pilihan minggu: dari "from" sampai minggu ini
          final weeks = <DateTime>[];
          var d = DateTime(from.year, from.month, min((from.day - 1) ~/ 7, 3) * 7 + 1);
          final now = DateTime.now();
          while (!d.isAfter(now) && weeks.length < 120) {
            weeks.add(d);
            final w = min((d.day - 1) ~/ 7, 3);
            d = w < 3 ? DateTime(d.year, d.month, d.day + 7) : DateTime(d.year, d.month + 1, 1);
          }
          DateTime endOf(DateTime w) {
            final n = min((w.day - 1) ~/ 7, 3);
            return n < 3 ? DateTime(w.year, w.month, w.day + 6) : DateTime(w.year, w.month + 1, 0);
          }

          String label(DateTime w) => 'Minggu ${_roman[min((w.day - 1) ~/ 7, 3)]} ${monthName(w.month)} ${w.year}';
          final selected = covered == null ? null : weeks.where((w) => !endOf(w).isAfter(covered!)).lastOrNull;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Rekap dari awal kas 📅', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text('Tampilkan semua minggu sejak kas dimulai. Minggu yang uangnya sudah masuk saldo awal ditandai lunas (saldo tidak bertambah lagi).',
                  style: TextStyle(color: p.muted, fontSize: 12.5)),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const IconTile(Icons.flag_rounded, color: Color(0xFF7C3AED)),
                title: const Text('Iuran dihitung sejak', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(fmtDateLong(from)),
                trailing: const Icon(Icons.edit_calendar_rounded),
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: from,
                    firstDate: plan.start.subtract(const Duration(days: 730)),
                    lastDate: plan.start,
                  );
                  if (d != null) set(() => from = d);
                },
              ),
              const SizedBox(height: 6),
              const Text('Sudah lunas lewat saldo awal sampai', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              DropdownButtonFormField<DateTime?>(
                value: selected,
                isExpanded: true,
                decoration: fieldDeco(ctx, 'Pilih minggu terakhir yang sudah lunas'),
                items: [
                  const DropdownMenuItem<DateTime?>(value: null, child: Text('Tidak ada (semua belum dibayar)')),
                  for (final w in weeks) DropdownMenuItem<DateTime?>(value: w, child: Text(label(w))),
                ],
                onChanged: (w) => set(() => covered = w == null ? null : endOf(w)),
              ),
              const SizedBox(height: 8),
              Text('Contoh: saldo awal mencakup iuran Oktober sampai Minggu II Desember → pilih "Minggu II Desember". '
                  'Minggu III Desember dan seterusnya jadi tagihan biasa.',
                  style: TextStyle(color: p.muted, fontSize: 11.5)),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Simpan & tampilkan rekap', style: TextStyle(fontWeight: FontWeight.w900)),
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ]),
          );
        },
      ),
    );
    if (picked != true || !context.mounted) return;
    final r = s.setPlanHistory(plan.id, from, covered);
    showResult(context, r);
    _scrolled = false;
  }
}
