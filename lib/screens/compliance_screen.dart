import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';
import 'verify_screen.dart';

// ================================================================ pengingat personal

const _tones = [('lucu', 'Lucu'), ('santai', 'Santai'), ('formal', 'Formal')];

Future<void> showReminderSheet(BuildContext context, String membershipId) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.pal.surface,
    builder: (_) => _ReminderSheet(membershipId: membershipId),
  );
}

class _ReminderSheet extends StatefulWidget {
  final String membershipId;
  const _ReminderSheet({required this.membershipId});

  @override
  State<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<_ReminderSheet> {
  String _tone = 'lucu';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final m = s.membershipById(widget.membershipId)!;
    final text = s.funReminder(m.id, _tone);
    final phone = s.phoneOf(m.id);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Ingatkan ${m.displayName}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(phone == null ? 'Belum ada nomor, jadi kamu pilih kontaknya sendiri di WhatsApp.' : 'Langsung ke chat +$phone',
              style: TextStyle(color: p.muted, fontSize: 12.5)),
          const SizedBox(height: 14),
          Row(children: [
            for (final (key, label) in _tones) ...[
              Expanded(
                child: ChoiceChip(
                  label: Text(label),
                  selected: _tone == key,
                  showCheckmark: false,
                  selectedColor: p.soft,
                  labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _tone == key ? p.primaryText : p.muted),
                  side: BorderSide(color: _tone == key ? p.primary : p.line),
                  onSelected: (_) => setState(() => _tone = key),
                ),
              ),
              if (key != _tones.last.$1) const SizedBox(width: 8),
            ],
          ]),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            constraints: const BoxConstraints(maxHeight: 240),
            decoration: BoxDecoration(
              color: p.dark ? const Color(0xFF13342A) : const Color(0xFFDCF8C6),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: SingleChildScrollView(child: Text(text, style: const TextStyle(height: 1.4))),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
            icon: const Icon(Icons.send_rounded),
            label: const Text('Kirim lewat WhatsApp', style: TextStyle(fontWeight: FontWeight.w800)),
            onPressed: () {
              s.logReminder(m.id);
              openWhatsApp(context, text, phone: phone);
            },
          ),
          TextButton(onPressed: () => copyText(context, text, 'Pesan disalin.'), child: const Text('Salin pesan')),
        ]),
      ),
    );
  }
}

// ================================================================ papan kepatuhan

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
    if (p.label.startsWith('Minggu ')) return 'M${(p.due.day - 1) ~/ 7 + 1 > 4 ? 4 : (p.due.day - 1) ~/ 7 + 1} ${monthShort(p.due.month)}';
    if (p.label.startsWith('Periode ')) return 'P${p.index + 1}';
    final first = p.label.split(' ').first;
    return first.length > 3 ? first.substring(0, 3) : first;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(widget.fundId)!;
    final plans = s.plansOf(widget.fundId);
    if (plans.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Papan kepatuhan')),
        body: const EmptyState(icon: Icons.grid_off_rounded, text: 'Kas ini belum punya pos tagihan.'),
      );
    }
    _planId ??= (plans.where((x) => x.active).firstOrNull ?? plans.first).id;
    final data = s.compliance(widget.fundId, _planId!);
    var rows = data.members;
    if (_onlyLate) {
      rows = rows.where((m) => data.periods.any((pr) {
            final b = data.cells['${m.id}|${pr.index}'];
            return b != null && s.statusOf(b) == BillStatus.overdue;
          })).toList();
    }
    const cell = 34.0;
    const nameW = 118.0;
    final lateMembers = data.members.where((m) => s.openBillsOfMember(m.id).any((b) => s.statusOf(b) == BillStatus.overdue)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Papan kepatuhan', style: TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Text(fund.name, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          if (plans.length > 1) ...[
            const SizedBox(height: 12),
            chipsWrap([
              for (final pl in plans)
                ChoiceChip(
                  label: Text(pl.name),
                  selected: _planId == pl.id,
                  showCheckmark: false,
                  selectedColor: p.soft,
                  onSelected: (_) => setState(() => _planId = pl.id),
                ),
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
          Wrap(spacing: 12, runSpacing: 6, children: [
            for (final st in [BillStatus.paid, BillStatus.pending, BillStatus.unpaid, BillStatus.overdue, BillStatus.waived])
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: billColor(st), borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 4),
                Text(st.label, style: TextStyle(fontSize: 11.5, color: p.muted)),
              ]),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hanya yang menunggak', style: TextStyle(fontWeight: FontWeight.w600)),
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
                        child: Text(m.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
                      for (final pr in data.periods)
                        SizedBox(
                          width: cell,
                          height: cell,
                          child: Center(child: Text(_short(pr), style: TextStyle(fontSize: 10.5, color: p.muted, fontWeight: FontWeight.w700))),
                        ),
                    ]),
                    for (final m in rows)
                      Row(children: [
                        for (final pr in data.periods) _Cell(bill: data.cells['${m.id}|${pr.index}'], size: cell, fundId: widget.fundId),
                      ]),
                  ]),
                ),
              ),
            ]),
          ),
          if (rows.isEmpty) const EmptyState(icon: Icons.celebration_rounded, text: 'Tidak ada yang menunggak. Mantap!'),
          const SizedBox(height: 8),
          Text('Ketuk kotak untuk mencatat pembayaran tunai, membebaskan tagihan, atau mengingatkan anggota.',
              style: TextStyle(color: p.muted, fontSize: 12)),
          if (lateMembers.isNotEmpty) ...[
            const SectionTitle('Ingatkan satu per satu'),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final m in lateMembers)
                  ListTile(
                    leading: Avatar(m.displayName, radius: 18),
                    title: Text(m.displayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: Text('Tunggakan ${rp(s.arrearsOf(m.id))}', style: const TextStyle(color: kBad, fontSize: 12)),
                    trailing: IconButton.filled(
                      tooltip: 'Ingatkan lewat WhatsApp',
                      style: IconButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      onPressed: () => showReminderSheet(context, m.id),
                    ),
                  ),
              ]),
            ),
          ],
          const SectionTitle('Ingatkan semua'),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
            icon: const Icon(Icons.groups_rounded),
            label: const Text('Kirim pengingat ke grup WhatsApp', style: TextStyle(fontWeight: FontWeight.w800)),
            onPressed: () => _previewGroup(context, s),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: const Icon(Icons.notifications_active_rounded),
            label: const Text('Kirim notifikasi di aplikasi'),
            onPressed: () => showResult(context, s.sendReminders(widget.fundId)),
          ),
        ],
      ),
    );
  }

  void _previewGroup(BuildContext context, AppState s) {
    final text = s.reminderText(widget.fundId);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pratinjau pesan grup'),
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
    final p = context.pal;
    final b = bill;
    if (b == null) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Container(
            width: size - 8,
            height: size - 8,
            decoration: BoxDecoration(border: Border.all(color: p.line), borderRadius: BorderRadius.circular(8)),
          ),
        ),
      );
    }
    final st = s.statusOf(b);
    final future = dateOnly(b.due).isAfter(dateOnly(DateTime.now()));
    final color = billColor(st);
    final hollow = future && st == BillStatus.unpaid;
    return Tooltip(
      message: '${s.memberName(b.membershipId)} · ${b.period} · ${st.label}',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _onTap(context, s, b, st),
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Container(
              width: size - 8,
              height: size - 8,
              decoration: BoxDecoration(
                color: hollow ? Colors.transparent : fade(color, st == BillStatus.unpaid ? 0.3 : 0.95),
                border: hollow ? Border.all(color: color, width: 1.5) : null,
                borderRadius: BorderRadius.circular(8),
              ),
              child: st == BillStatus.paid
                  ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                  : (st == BillStatus.overdue ? const Icon(Icons.priority_high_rounded, size: 15, color: Colors.white) : null),
            ),
          ),
        ),
      ),
    );
  }

  void _onTap(BuildContext context, AppState s, Bill b, BillStatus st) {
    if (st == BillStatus.pending) {
      Navigator.push(context, pageRoute((_) => VerifyScreen(fundId: fundId)));
      return;
    }
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: context.pal.surface,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('${s.memberName(b.membershipId)} · ${b.period}', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${rp(b.amount)} · jatuh tempo ${fmtDate(b.due)}${b.waiveReason != null ? '\nDibebaskan: ${b.waiveReason}' : ''}'),
            trailing: BillPill(st),
          ),
          if (s.isOpen(b)) ...[
            ListTile(
              leading: const IconTile(Icons.chat_rounded, color: Color(0xFF16A34A), size: 38),
              title: const Text('Ingatkan lewat WhatsApp', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                Navigator.pop(ctx);
                showReminderSheet(context, b.membershipId);
              },
            ),
            ListTile(
              leading: const IconTile(Icons.payments_rounded, color: kGood, size: 38),
              title: const Text('Catat lunas (tunai)', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                final r = s.recordCash(fundId: fundId, membershipId: b.membershipId, billIds: [b.id]);
                showResult(ctx, r);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const IconTile(Icons.volunteer_activism_rounded, color: Color(0xFF8B7A86), size: 38),
              title: const Text('Bebaskan tagihan (dispensasi)', style: TextStyle(fontWeight: FontWeight.w700)),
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
