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

/// "Absen bayar": bendahara mencentang siapa saja yang sudah menyerahkan uang
/// tunai, lalu menyimpan sekaligus. Cocok untuk anggota yang malas buka aplikasi.
class CashChecklistScreen extends StatefulWidget {
  final String fundId;
  const CashChecklistScreen({super.key, required this.fundId});

  @override
  State<CashChecklistScreen> createState() => _CashChecklistScreenState();
}

class _CashChecklistScreenState extends State<CashChecklistScreen> {
  final Map<String, int> _count = {};

  int _sum(List<Bill> open, int n) => open.take(n).fold(0, (a, b) => a + b.amount);

  Future<void> _save(AppState s, Color color, int total) async {
    final ok = await confirm(
      context,
      title: 'Simpan absen bayar?',
      message: '${_count.values.where((v) => v > 0).length} anggota akan dicatat lunas tunai, total ${rp(total)}.',
      ok: 'Simpan',
    );
    if (!ok || !mounted) return;
    final r = s.recordCashBatch(widget.fundId, Map.of(_count));
    if (!r.ok) return showResult(context, r);
    await showCelebration(context, color: color, icon: Icons.task_alt_rounded, title: 'Tercatat! 🎉', subtitle: r.message, button: 'Mantap');
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(widget.fundId)!;
    final color = Color(fund.color);
    final rows = <(Membership, List<Bill>)>[];
    var lunas = 0;
    for (final m in s.membersOf(widget.fundId)) {
      final open = s.openBillsOfMember(m.id);
      if (open.isEmpty) {
        lunas++;
      } else {
        rows.add((m, open));
      }
    }
    var total = 0;
    var checked = 0;
    for (final (m, open) in rows) {
      final n = _count[m.id] ?? 0;
      if (n > 0) {
        checked++;
        total += _sum(open, n);
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Absen bayar', style: TextStyle(fontWeight: FontWeight.w800))),
      body: Backdrop(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
          FadeSlideIn(
            child: HeroCard(
              color: color,
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Uang tunai diterima', style: TextStyle(color: Colors.white.withAlpha(225), fontWeight: FontWeight.w600)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AnimatedMoney(total, style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(height: 4),
                    Text('$checked dicentang · $lunas sudah lunas semua',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ]),
                ),
                const Coin(size: 52),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Text('Centang anggota yang sudah menyerahkan uang tunai. Tagihan paling lama dilunasi duluan.',
              style: TextStyle(color: p.muted)),
          const SizedBox(height: 8),
          if (rows.isNotEmpty)
            Wrap(spacing: 8, children: [
              ActionChip(
                avatar: const Icon(Icons.done_all_rounded, size: 18),
                label: const Text('Centang semua (1 tagihan)'),
                onPressed: () => setState(() {
                  for (final (m, _) in rows) {
                    _count[m.id] = 1;
                  }
                }),
              ),
              ActionChip(
                avatar: const Icon(Icons.clear_all_rounded, size: 18),
                label: const Text('Kosongkan'),
                onPressed: () => setState(_count.clear),
              ),
            ]),
          const SizedBox(height: 8),
          if (rows.isEmpty) const EmptyState(icon: Icons.celebration_rounded, text: 'Semua anggota sudah lunas. Keren!'),
          for (final (i, (m, open)) in rows.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FadeSlideIn(
                index: i,
                child: Builder(builder: (context) {
                  final n = _count[m.id] ?? 0;
                  final on = n > 0;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: on ? color : Colors.transparent, width: 2),
                    ),
                    child: Panel(
                      onTap: () => setState(() => _count[m.id] = on ? 0 : 1),
                      child: Row(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: on ? color : Colors.transparent,
                            shape: BoxShape.circle,
                            border: Border.all(color: on ? color : p.line, width: 2),
                          ),
                          child: on ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
                        ),
                        const SizedBox(width: 12),
                        Avatar(m.displayName, radius: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(m.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text(
                              on ? '${open.take(n).map((b) => b.period).join(', ')} · ${rp(_sum(open, n))}' : '${open.length} tagihan · ${rp(_sum(open, open.length))}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: p.muted, fontSize: 12),
                            ),
                          ]),
                        ),
                        if (on && open.length > 1) ...[
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _count[m.id] = n - 1),
                            icon: const Icon(Icons.remove_circle_outline_rounded),
                          ),
                          Text('$n', style: const TextStyle(fontWeight: FontWeight.w900)),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: n < open.length ? () => setState(() => _count[m.id] = n + 1) : null,
                            icon: const Icon(Icons.add_circle_outline_rounded),
                          ),
                        ],
                      ]),
                    ),
                  );
                }),
              ),
            ),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: PressScale(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), backgroundColor: color, foregroundColor: Colors.white),
              onPressed: checked == 0 ? null : () => _save(s, color, total),
              icon: const Icon(Icons.save_rounded),
              label: Text(checked == 0 ? 'Centang dulu anggotanya' : 'Simpan $checked anggota · ${rp(total)}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
            ),
          ),
        ),
      ),
    );
  }
}
