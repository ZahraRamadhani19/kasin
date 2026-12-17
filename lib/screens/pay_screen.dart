import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/badges.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/pay_accounts.dart';

// ================================================================ bayar cepat

Future<void> showQuickPay(BuildContext context, String fundId) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.pal.surface,
    builder: (ctx) => _QuickPaySheet(fundId: fundId, nav: Navigator.of(context)),
  );
}

/// Kirim pembayaran, lalu buka layar perayaan. Dipakai bayar cepat dan layar bayar.
OpResult _submitAndCelebrate({
  required AppState s,
  required NavigatorState nav,
  required String fundId,
  required List<String> billIds,
  int extra = 0,
  int advance = 0,
  required PayMethod method,
  String? proof,
  String note = '',
  bool replace = false,
}) {
  final me = s.myMembership(fundId)!;
  final before = s.statsOf(me.id);
  final auto = s.canManage(fundId) && method == PayMethod.tunai;
  final open = s.openBillsOfMember(me.id).where((b) => billIds.contains(b.id)).fold(0, (a, b) => a + b.amount);
  final amount = open + extra + advance * (s.recurringPlan(fundId)?.amount ?? 0);
  final r = s.submitPayment(
    fundId: fundId,
    billIds: billIds,
    extraAmount: extra,
    advance: advance,
    method: method,
    proofPath: proof,
    note: note,
  );
  if (!r.ok) return r;
  final after = s.statsOf(me.id);
  final route = pageRoute((_) => PaySuccessScreen(
      fundId: fundId,
      amount: amount,
      pending: !auto,
      streak: after.streak,
      badges: newlyEarned(before, after),
    ),
  );
  if (replace) {
    nav.pushReplacement(route);
  } else {
    nav.push(route);
  }
  return r;
}

class _QuickPaySheet extends StatefulWidget {
  final String fundId;
  final NavigatorState nav;
  const _QuickPaySheet({required this.fundId, required this.nav});

  @override
  State<_QuickPaySheet> createState() => _QuickPaySheetState();
}

class _QuickPaySheetState extends State<_QuickPaySheet> {
  bool _busy = false;
  int? _count; // jumlah periode yang dibayar

  /// Tagihan terbuka + periode di muka sesuai jumlah yang dipilih.
  (List<Bill>, int) _pick(List<Bill> open, int n) {
    final take = n < open.length ? n : open.length;
    return (open.take(take).toList(), n - take);
  }

  void _send(AppState s, List<Bill> bills, int advance, PayMethod method, {String? proof}) {
    setState(() => _busy = true);
    Navigator.pop(context);
    final r = _submitAndCelebrate(
      s: s,
      nav: widget.nav,
      fundId: widget.fundId,
      billIds: bills.map((b) => b.id).toList(),
      advance: advance,
      method: method,
      proof: proof,
    );
    if (!r.ok && widget.nav.context.mounted) showResult(widget.nav.context, r);
  }

  Future<void> _sendWithProof(AppState s, List<Bill> bills, int advance, PayMethod method) async {
    final proof = await pickProof(context);
    if (proof == null || !mounted) return;
    _send(s, bills, advance, method, proof: proof);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(widget.fundId)!;
    final me = s.myMembership(widget.fundId)!;
    final open = s.openBillsOfMember(me.id);
    final plan = s.recurringPlan(widget.fundId);
    final unit = switch (plan?.freq) {
      Freq.monthly => 'bulan',
      Freq.biweekly => 'periode',
      _ => 'minggu',
    };
    final today = dateOnly(DateTime.now());
    final dueNow = open.where((b) => !dateOnly(b.due).isAfter(today)).length;
    final maxCount = open.length + (plan == null ? 0 : 12);
    final lo = open.isEmpty && plan == null ? 0 : 1;
    final hi = maxCount < lo ? lo : maxCount;
    final want = _count ?? (dueNow > 0 ? dueNow : 1);
    final n = want < lo ? lo : (want > hi ? hi : want);
    final (bills, advance) = _pick(open, n);
    final ahead = advance > 0 ? s.advancePreview(me.id, advance) : const <Period>[];
    final total = bills.fold(0, (a, b) => a + b.amount) + advance * (plan?.amount ?? 0);
    final labels = [...bills.map((b) => b.period), ...ahead.map((x) => x.label)];
    final hasQr = proofExists(fund.qrisPath);
    final manager = s.canManage(widget.fundId);
    final canPay = labels.isNotEmpty;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Bayar · ${fund.name}', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          AnimatedMoney(total, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
          const SizedBox(height: 10),
          // pilih berapa minggu/bulan yang dibayar
          if (plan != null || open.length > 1)
            Panel(
              color: p.soft,
              border: false,
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Bayar untuk', style: TextStyle(color: p.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    Text('$n $unit', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  ]),
                ),
                IconButton.filledTonal(
                  onPressed: n > 1 ? () => setState(() => _count = n - 1) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  onPressed: n < maxCount ? () => setState(() => _count = n + 1) : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ]),
            ),
          const SizedBox(height: 8),
          if (labels.isEmpty)
            Text('Tidak ada tagihan yang perlu dibayar.', style: TextStyle(color: p.muted))
          else
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final b in bills) Pill(b.period, color: s.statusOf(b) == BillStatus.overdue ? kBad : p.primaryText),
              for (final x in ahead) Pill('${x.label} · di muka', color: const Color(0xFF6D28D9)),
            ]),
          const SizedBox(height: 16),
          if (hasQr)
            Center(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.line)),
                child: SizedBox(width: 190, height: 190, child: proofImage(fund.qrisPath!, fit: BoxFit.contain)),
              ),
            ),
          if (hasQr) const SizedBox(height: 12),
          PayAccountsView(fund: fund),
          const SizedBox(height: 12),
          Text(
            hasQr ? '1. Scan QRIS dan bayar  2. Ketuk tombol di bawah  3. Pilih screenshot bukti' : '1. Transfer ke rekening di atas  2. Ketuk tombol di bawah  3. Pilih screenshot bukti',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: _busy || !canPay ? null : () => _sendWithProof(s, bills, advance, hasQr ? PayMethod.qris : PayMethod.transfer),
            icon: const Icon(Icons.upload_rounded),
            label: const Text('Unggah bukti & kirim', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            onPressed: _busy || !canPay ? null : () => _send(s, bills, advance, PayMethod.tunai),
            icon: const Icon(Icons.payments_rounded),
            label: Text(manager ? 'Saya bayar tunai (langsung lunas)' : 'Bayar tunai ke bendahara'),
          ),
          if (!manager)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Tunai: statusnya "menunggu" sampai bendahara menerima uangnya.',
                  textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 11.5)),
            ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              widget.nav.push(pageRoute((_) => PayScreen(fundId: widget.fundId)));
            },
            child: const Text('Opsi lain: pilih tagihan satu per satu, setoran bebas'),
          ),
        ]),
      ),
    );
  }
}

// ================================================================ layar bayar lengkap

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
  int _advance = 0;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final me = s.myMembership(widget.fundId);
    if (me != null) _selected.addAll(s.openBillsOfMember(me.id).map((b) => b.id));
    if (proofExists(s.fundById(widget.fundId)?.qrisPath)) _method = PayMethod.qris;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(widget.fundId)!;
    final me = s.myMembership(widget.fundId)!;
    final open = s.openBillsOfMember(me.id);
    final plan = s.recurringPlan(widget.fundId);
    final allowAdvance = plan != null && fund.mode != FundMode.patungan;
    final preview = allowAdvance ? s.advancePreview(me.id, _advance) : const <Period>[];
    final allowExtra = fund.mode == FundMode.target || fund.mode == FundMode.bebas;
    final billTotal = open.where((b) => _selected.contains(b.id)).fold(0, (a, b) => a + b.amount);
    final advTotal = preview.length * (plan?.amount ?? 0);
    final total = billTotal + advTotal + (allowExtra ? parseRp(_extra.text) : 0);
    final autoApproved = s.canManage(widget.fundId) && _method == PayMethod.tunai;
    final color = Color(fund.color);

    return Scaffold(
      appBar: AppBar(title: Text(fund.mode == FundMode.bebas ? 'Setor ke kas' : 'Bayar iuran', style: const TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 130),
        children: [
          HeroCard(
            color: color,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(fund.name, style: TextStyle(color: Colors.white.withAlpha(230), fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(rp(total), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
              ),
              Text(
                '${_selected.length} tagihan${preview.isNotEmpty ? ' + ${preview.length} periode di muka' : ''}',
                style: TextStyle(color: Colors.white.withAlpha(220), fontSize: 12.5),
              ),
            ]),
          ),
          if (open.isNotEmpty) ...[
            const SectionTitle('Pilih tagihan'),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final b in open)
                  CheckboxListTile(
                    value: _selected.contains(b.id),
                    activeColor: p.primary,
                    onChanged: (v) => setState(() => v == true ? _selected.add(b.id) : _selected.remove(b.id)),
                    title: Text('${b.period} · ${rp(b.amount)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: Text('Jatuh tempo ${fmtDate(b.due)}', style: TextStyle(color: p.muted, fontSize: 12)),
                    secondary: BillPill(s.statusOf(b)),
                  ),
              ]),
            ),
          ],
          if (plan != null && allowAdvance) ...[
            SectionTitle('Bayar di muka', trailing: Pill('Lencana menanti', color: const Color(0xFF6D28D9), icon: Icons.fast_forward_rounded)),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_advance == 0 ? 'Tidak ada' : '$_advance periode ke depan',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Text('${rp(plan.amount)} ${plan.freq.per}', style: TextStyle(color: p.muted, fontSize: 12)),
                    ]),
                  ),
                  IconButton.outlined(
                    onPressed: _advance == 0 ? null : () => setState(() => _advance--),
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: p.primary, foregroundColor: p.onPrimary),
                    onPressed: _advance >= 12 ? null : () => setState(() => _advance++),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ]),
                if (preview.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final pr in preview) Pill('${pr.label} · ${fmtDate(pr.due)}', color: const Color(0xFF6D28D9)),
                  ]),
                ] else ...[
                  const SizedBox(height: 6),
                  Text('Bayar beberapa periode sekaligus supaya tidak perlu ingat lagi.', style: TextStyle(color: p.muted, fontSize: 12.5)),
                ],
              ]),
            ),
          ],
          if (allowExtra) ...[
            SectionTitle(fund.mode == FundMode.target ? 'Setoran tambahan' : 'Nominal setoran'),
            MoneyField(
              controller: _extra,
              label: 'Nominal',
              helper: fund.mode == FundMode.target ? 'Opsional. Setoran lebih membantu target tercapai lebih cepat.' : null,
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SectionTitle('Tujuan pembayaran'),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (proofExists(fund.qrisPath)) ...[
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                    child: SizedBox(width: 180, height: 180, child: proofImage(fund.qrisPath!, fit: BoxFit.contain)),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              PayAccountsView(fund: fund),
            ]),
          ),
          const SectionTitle('Metode'),
          Row(children: [
            for (final m in PayMethod.values) ...[
              Expanded(
                child: _MethodTile(
                  method: m,
                  selected: _method == m,
                  onTap: () => setState(() => _method = m),
                ),
              ),
              if (m != PayMethod.values.last) const SizedBox(width: 8),
            ],
          ]),
          const SizedBox(height: 12),
          if (_method != PayMethod.tunai)
            ProofPicker(path: _proof, label: 'Bukti transfer / QRIS (wajib)', onChanged: (r) => setState(() => _proof = r))
          else
            Panel(
              color: p.tint(kWarn),
              border: false,
              child: Text(autoApproved
                  ? 'Kamu pengelola kas ini, jadi pembayaran tunai langsung tercatat lunas.'
                  : 'Serahkan uang tunai ke bendahara. Status lunas setelah bendahara memverifikasi.'),
            ),
          const SizedBox(height: 12),
          TextField(controller: _note, decoration: fieldDeco(context, 'Catatan (opsional)')),
        ],
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.line))),
        child: SafeArea(
          top: false,
          child: Row(children: [
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Total', style: TextStyle(color: p.muted, fontSize: 12.5)),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(rp(total), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
              ]),
            ),
            const SizedBox(width: 12),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(140, 54)),
              onPressed: _sending || total <= 0
                  ? null
                  : () {
                      setState(() => _sending = true);
                      final r = _submitAndCelebrate(
                        s: s,
                        nav: Navigator.of(context),
                        fundId: widget.fundId,
                        billIds: _selected.toList(),
                        extra: allowExtra ? parseRp(_extra.text) : 0,
                        advance: preview.length,
                        method: _method,
                        proof: _proof,
                        note: _note.text,
                        replace: true,
                      );
                      if (!r.ok) {
                        showResult(context, r);
                        setState(() => _sending = false);
                      }
                    },
              child: const Text('Kirim pembayaran', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  final PayMethod method;
  final bool selected;
  final VoidCallback onTap;
  const _MethodTile({required this.method, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final icon = switch (method) {
      PayMethod.transfer => Icons.account_balance_rounded,
      PayMethod.qris => Icons.qr_code_2_rounded,
      PayMethod.tunai => Icons.payments_rounded,
    };
    return Material(
      color: selected ? p.soft : p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? p.primary : p.line, width: selected ? 2 : 1),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(children: [
            Icon(icon, color: selected ? p.primaryText : p.muted),
            const SizedBox(height: 4),
            Text(method.label, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? p.primaryText : p.ink)),
          ]),
        ),
      ),
    );
  }
}

// ================================================================ perayaan

class PaySuccessScreen extends StatefulWidget {
  final String fundId;
  final int amount;
  final bool pending;
  final int streak;
  final List<BadgeInfo> badges;
  const PaySuccessScreen({
    super.key,
    required this.fundId,
    required this.amount,
    required this.pending,
    required this.streak,
    required this.badges,
  });

  @override
  State<PaySuccessScreen> createState() => _PaySuccessScreenState();
}

class _PaySuccessScreenState extends State<PaySuccessScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = context.pal;
    final fund = s.fundById(widget.fundId)!;
    final shareText = 'Aku udah bayar kas ${fund.name} ${rp(widget.amount)}! 🎉'
        '${widget.streak > 1 ? ' Streak tepat waktu: ${widget.streak}x 🔥' : ''}'
        '\nYuk yang lain nyusul, bayarnya gampang lewat KASIN (kode kas: ${fund.inviteCode}) 😆';

    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => CustomPaint(painter: _ConfettiPainter(_c.value, [p.primary, const Color(0xFFF97316), const Color(0xFF6D28D9), kGood, const Color(0xFF0284C7)])),
            ),
          ),
        ),
        SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
            children: [
              Center(
                child: ScaleTransition(
                  scale: CurvedAnimation(parent: _c, curve: const Interval(0, 0.35, curve: Curves.elasticOut)),
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      color: widget.pending ? kWarn : kGood,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: fade(widget.pending ? kWarn : kGood, 0.4), blurRadius: 30, offset: const Offset(0, 12))],
                    ),
                    child: Icon(widget.pending ? Icons.schedule_send_rounded : Icons.check_rounded, color: Colors.white, size: 60),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(widget.pending ? 'Pembayaran terkirim!' : 'Lunas! Makasih ya!',
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
              const SizedBox(height: 6),
              Text(
                widget.pending
                    ? '${rp(widget.amount)} ke ${fund.name}. Bendahara akan memverifikasi buktimu.'
                    : '${rp(widget.amount)} sudah tercatat di ${fund.name}.',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted, fontSize: 15, height: 1.4),
              ),
              const SizedBox(height: 24),
              if (widget.streak > 0)
                HeroCard(
                  color: const Color(0xFFF97316),
                  child: Row(children: [
                    const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 44),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Streak ${widget.streak}x!', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                        Text('Kamu bayar tepat waktu ${widget.streak} kali berturut-turut. Pertahankan!',
                            style: TextStyle(color: Colors.white.withAlpha(230), fontSize: 13)),
                      ]),
                    ),
                  ]),
                ),
              if (widget.badges.isNotEmpty) ...[
                const SectionTitle('Lencana baru terbuka!'),
                for (final b in widget.badges)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      child: Row(children: [
                        IconTile(b.icon, color: b.color, size: 48),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(b.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                            Text(b.desc, style: TextStyle(color: p.muted, fontSize: 12.5)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                onPressed: () => openWhatsApp(context, shareText),
                icon: const Icon(Icons.share_rounded),
                label: const Text('Pamerkan ke grup', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: () => Navigator.pop(context),
                child: const Text('Selesai', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final List<Color> colors;
  _ConfettiPainter(this.t, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final rnd = Random(7);
    final origin = Offset(size.width / 2, size.height * 0.22);
    final fadeOut = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3);
    for (var i = 0; i < 70; i++) {
      final angle = rnd.nextDouble() * pi * 2;
      final speed = 180 + rnd.nextDouble() * 260;
      final spin = rnd.nextDouble() * 10;
      final dx = cos(angle) * speed * t;
      final dy = sin(angle) * speed * t + 420 * t * t;
      final paint = Paint()..color = colors[i % colors.length].withAlpha((255 * fadeOut).round().clamp(0, 255).toInt());
      canvas.save();
      canvas.translate(origin.dx + dx, origin.dy + dy);
      canvas.rotate(spin * t * pi);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -3, 10, 6), const Radius.circular(2)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}
