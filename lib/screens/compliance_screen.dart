import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'verify_screen.dart';

class ComplianceScreen extends StatefulWidget {
  final String fundId;
  const ComplianceScreen({super.key, required this.fundId});

  @override
  State<ComplianceScreen> createState() => _ComplianceScreenState();
}

class _ComplianceScreenState extends State<ComplianceScreen> {
  String? _planId;
  bool _onlyLate = false;

  String _short(Period p) {
    if (p.label.startsWith('Minggu ')) return 'M${p.index + 1}';
    if (p.label.startsWith('Periode ')) return 'P${p.index + 1}';
    final first = p.label.split(' ').first;
    return first.length > 3 ? first.substring(0, 3) : first;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fund = s.fundById(widget.fundId)!;
    final plans = s.plansOf(widget.fundId);
    if (plans.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Papan kepatuhan')),
        body: const EmptyState(icon: Icons.grid_off, text: 'Kas ini belum punya pos tagihan.'),
      );
    }
    _planId ??= (plans.where((p) => p.active).firstOrNull ?? plans.first).id;
    final data = s.compliance(widget.fundId, _planId!);
    var rows = data.members;
    if (_onlyLate) {
      rows = rows.where((m) => data.periods.any((p) {
            final b = data.cells['${m.id}|${p.index}'];
            return b != null && s.statusOf(b) == BillStatus.overdue;
          })).toList();
    }
    const cell = 34.0;
    const nameW = 118.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Papan kepatuhan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(fund.name, style: const TextStyle(color: kMuted)),
          if (plans.length > 1) ...[
            const SizedBox(height: 12),
            chipsWrap([
              for (final p in plans)
                ChoiceChip(label: Text(p.name), selected: _planId == p.id, onSelected: (_) => setState(() => _planId = p.id)),
            ]),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: StatBox(label: 'Kepatuhan', value: '${(data.rate * 100).round()}%', color: data.rate >= 0.8 ? kGood : kWarn)),
            const SizedBox(width: 8),
            Expanded(child: StatBox(label: 'Menunggak', value: '${data.lateMembers} orang', color: data.lateMembers > 0 ? kBad : kGood)),
            const SizedBox(width: 8),
            Expanded(child: StatBox(label: 'Tunggakan', value: rp(data.arrearsTotal), color: data.arrearsTotal > 0 ? kBad : kGood)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Wrap(spacing: 10, runSpacing: 4, children: [
                for (final st in [BillStatus.paid, BillStatus.pending, BillStatus.unpaid, BillStatus.overdue, BillStatus.waived])
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: billColor(st), borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 4),
                    Text(st.label, style: const TextStyle(fontSize: 11)),
                  ]),
              ]),
            ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hanya yang menunggak'),
            value: _onlyLate,
            onChanged: (v) => setState(() => _onlyLate = v),
          ),
          Panel(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: nameW,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SizedBox(height: cell),
                  for (final m in rows)
                    SizedBox(
                      height: cell,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(m.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                      ),
                    ),
                ]),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      for (final p in data.periods)
                        SizedBox(
                          width: cell,
                          height: cell,
                          child: Center(child: Text(_short(p), style: const TextStyle(fontSize: 10.5, color: kMuted, fontWeight: FontWeight.w600))),
                        ),
                    ]),
                    for (final m in rows)
                      Row(children: [
                        for (final p in data.periods)
                          _Cell(bill: data.cells['${m.id}|${p.index}'], size: cell, fundId: widget.fundId),
                      ]),
                  ]),
                ),
              ),
            ]),
          ),
          if (rows.isEmpty) const EmptyState(icon: Icons.celebration_outlined, text: 'Tidak ada yang menunggak.'),
          const SizedBox(height: 8),
          const Text('Ketuk kotak untuk mencatat pembayaran tunai atau membebaskan tagihan.', style: TextStyle(color: kMuted, fontSize: 12)),
          const SectionTitle('Ingatkan anggota'),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: const Color(0xFF16A34A)),
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Kirim pengingat ke grup WhatsApp'),
            onPressed: () => _previewReminder(context, s),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.notifications_active_outlined),
            label: const Text('Kirim notifikasi di aplikasi'),
            onPressed: () => showResult(context, s.sendReminders(widget.fundId)),
          ),
        ],
      ),
    );
  }

  void _previewReminder(BuildContext context, AppState s) {
    final text = s.reminderText(widget.fundId);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pratinjau pesan'),
        content: SingleChildScrollView(child: SelectableText(text)),
        actions: [
          TextButton(onPressed: () => copyText(ctx, text, 'Pesan disalin.'), child: const Text('Salin')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              openWhatsApp(context, text);
            },
            child: const Text('Buka WhatsApp'),
          ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final Bill? bill;
  final double size;
  final String fundId;
  const _Cell({required this.bill, required this.size, required this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final b = bill;
    if (b == null) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: Container(width: size - 8, height: size - 8, decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade200), borderRadius: BorderRadius.circular(6)))),
      );
    }
    final st = s.statusOf(b);
    final future = dateOnly(b.due).isAfter(dateOnly(DateTime.now()));
    final color = billColor(st);
    return Tooltip(
      message: '${s.memberName(b.membershipId)} · ${b.period} · ${st.label}',
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => _onTap(context, s, b, st),
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Container(
              width: size - 8,
              height: size - 8,
              decoration: BoxDecoration(
                color: future && st == BillStatus.unpaid ? Colors.white : fade(color, st == BillStatus.unpaid ? 0.25 : 0.9),
                border: future && st == BillStatus.unpaid ? Border.all(color: color) : null,
                borderRadius: BorderRadius.circular(6),
              ),
              child: st == BillStatus.paid
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : (st == BillStatus.overdue ? const Icon(Icons.priority_high, size: 14, color: Colors.white) : null),
            ),
          ),
        ),
      ),
    );
  }

  void _onTap(BuildContext context, AppState s, Bill b, BillStatus st) {
    if (st == BillStatus.pending) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VerifyScreen(fundId: fundId)));
      return;
    }
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('${s.memberName(b.membershipId)} · ${b.period}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${rp(b.amount)} · jatuh tempo ${fmtDate(b.due)}${b.waiveReason != null ? '\nDibebaskan: ${b.waiveReason}' : ''}'),
            trailing: BillPill(st),
          ),
          if (s.isOpen(b)) ...[
            ListTile(
              leading: const Icon(Icons.payments_outlined, color: kGood),
              title: const Text('Catat lunas (tunai)'),
              onTap: () {
                final r = s.recordCash(fundId: fundId, membershipId: b.membershipId, billIds: [b.id]);
                showResult(ctx, r);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.volunteer_activism_outlined, color: kMuted),
              title: const Text('Bebaskan tagihan (dispensasi)'),
              onTap: () async {
                final reason = await askText(ctx, title: 'Alasan dispensasi', hint: 'Contoh: sedang cuti kuliah', ok: 'Bebaskan');
                if (reason == null || !ctx.mounted) return;
                showResult(ctx, s.waiveBill(b.id, reason));
                Navigator.pop(ctx);
              },
            ),
          ],
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}
