import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/templates.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/money_art.dart';
import '../widgets/motion.dart';
import '../widgets/pay_accounts.dart';
import 'fund_detail_screen.dart';

class CreateFundScreen extends StatefulWidget {
  const CreateFundScreen({super.key});

  @override
  State<CreateFundScreen> createState() => _CreateFundScreenState();
}

class _CreateFundScreenState extends State<CreateFundScreen> {
  int _step = 0;
  FundTemplate _tpl = fundTemplates.first;
  FundMode _mode = fundTemplates.first.mode;
  Freq _freq = fundTemplates.first.freq;
  int _color = fundTemplates.first.color;
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _amount = TextEditingController(text: '${fundTemplates.first.amount}');
  final _target = TextEditingController(text: '3000000');
  final _members = TextEditingController(text: '5');
  final _payInfo = TextEditingController();
  List<PayAccount> _accounts = [];
  final _threshold = TextEditingController(text: '100000');
  DateTime _start = DateTime.now();
  DateTime _targetDate = DateTime.now().add(const Duration(days: 120));
  Quorum _quorum = Quorum.single;
  bool _transparent = true;
  int _grace = 2;
  final _typeName = TextEditingController();
  bool _hasOpening = false;
  final _opening = TextEditingController();
  DateTime _openingDate = DateTime(DateTime.now().year, DateTime.now().month - 2, 1);
  int _iconIndex = 0;

  void _applyTemplate(FundTemplate t) {
    setState(() {
      _tpl = t;
      _mode = t.mode;
      _freq = t.freq;
      _color = t.color;
      _amount.text = '${t.amount}';
      if (t.mode == FundMode.patungan) _start = DateTime.now().add(const Duration(days: 7));
      if (t.key == 'pribadi') _transparent = false;
    });
  }

  int get _suggested {
    final target = parseRp(_target.text);
    final members = int.tryParse(_members.text) ?? 1;
    final days = dateOnly(_targetDate).difference(dateOnly(DateTime.now())).inDays;
    final periods = _freq == Freq.monthly ? (days / 30).ceil() : (days / 7).ceil();
    if (target <= 0 || members <= 0 || periods <= 0) return 0;
    final raw = target / members / periods;
    return ((raw / 1000).ceil() * 1000);
  }

  String? _validate(int step) {
    if (step == 0 && _tpl.key == 'lainnya' && _typeName.text.trim().length < 3) {
      return 'Tulis nama jenis kasmu (minimal 3 huruf).';
    }
    if (step == 1) {
      if (_name.text.trim().length < 3) return 'Nama kas minimal 3 karakter.';
      if (_mode == FundMode.rutin || _mode == FundMode.patungan) {
        if (parseRp(_amount.text) <= 0) return 'Isi nominal iuran.';
      }
      if (_mode == FundMode.target) {
        if (parseRp(_target.text) <= 0) return 'Isi nominal target.';
        if (!_targetDate.isAfter(DateTime.now())) return 'Tenggat target harus di masa depan.';
        if (parseRp(_amount.text) <= 0) return 'Isi setoran per periode.';
      }
      if (_hasOpening && parseRp(_opening.text) <= 0) return 'Isi jumlah uang kas yang sudah terkumpul.';
      if (_hasOpening && _openingDate.isAfter(DateTime.now())) return 'Tanggal terkumpul tidak boleh di masa depan.';
    }
    return null;
  }

  Future<void> _create() async {
    final s = context.read<AppState>();
    final f = s.createFund(
      name: _name.text,
      template: _tpl.key,
      mode: _mode,
      color: _color,
      description: _desc.text,
      approvalThreshold: parseRp(_threshold.text),
      quorum: _quorum,
      transparent: _transparent,
      graceDays: _grace,
      targetAmount: _mode == FundMode.target ? parseRp(_target.text) : null,
      targetDate: _mode == FundMode.target ? _targetDate : null,
      paymentInfo: _payInfo.text,
      accounts: _accounts,
      typeLabel: _tpl.key == 'lainnya' ? _typeName.text : '',
      iconIndex: _tpl.key == 'lainnya' ? _iconIndex : -1,
      categories: _tpl.categories,
      planName: switch (_mode) {
        FundMode.rutin => 'Iuran ${_freq.label.toLowerCase()}',
        FundMode.target => 'Setoran ${_freq.label.toLowerCase()}',
        FundMode.patungan => _name.text.trim(),
        FundMode.bebas => null,
      },
      planAmount: _mode == FundMode.bebas ? 0 : parseRp(_amount.text),
      planFreq: _freq,
      planStart: _start,
      openingBalance: _hasOpening ? parseRp(_opening.text) : 0,
      openingDate: _openingDate,
    );
    await showCelebration(
      context,
      color: Color(f.color),
      icon: Icons.celebration_rounded,
      title: '${f.name} siap! 🎉',
      subtitle: 'Bagikan kode ini supaya teman-temanmu bisa gabung.',
      extra: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(color: fade(Color(f.color), 0.12), borderRadius: BorderRadius.circular(18)),
        child: SelectableText(f.inviteCode,
            style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 6, color: Color(f.color))),
      ),
      button: 'Buka kas',
    );
    if (!mounted) return;
    Navigator.pushReplacement(context, pageRoute((_) => FundDetailScreen(fundId: f.id)));
  }

  Widget _dateTile(String label, DateTime value, ValueChanged<DateTime> onPick, {DateTime? first}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.event_outlined),
      title: Text(label),
      subtitle: Text(fmtDateLong(value)),
      trailing: const Icon(Icons.edit_calendar_outlined),
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: value,
          firstDate: first ?? DateTime.now().subtract(const Duration(days: 365 * 3)),
          lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
        );
        if (d != null) onPick(d);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final steps = <Step>[
      Step(
        title: const Text('Pilih jenis kas'),
        isActive: _step >= 0,
        state: _step > 0 ? StepState.complete : StepState.indexed,
        content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LayoutBuilder(builder: (context, c) {
            final cols = (c.maxWidth / 175).floor().clamp(2, 6);
            final w = (c.maxWidth - (cols - 1) * 10) / cols;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final (i, t) in fundTemplates.indexed)
                SizedBox(
                  width: w,
                  child: FadeSlideIn(index: i, child: _TypeCard(t: t, selected: _tpl.key == t.key, onTap: () => _applyTemplate(t))),
                ),
            ]);
          }),
          AnimatedSize(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            child: _tpl.key != 'lainnya'
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Panel(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        TextField(
                          controller: _typeName,
                          onChanged: (_) => setState(() {}),
                          decoration: fieldDeco(context, 'Nama jenis kas', hint: 'Contoh: Kas Band, Kas Geng Motor, Kas Alumni'),
                        ),
                        const SizedBox(height: 12),
                        const Text('Pilih ikon', style: TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final (i, ic) in customFundIcons.indexed)
                            PressScale(
                              child: GestureDetector(
                                onTap: () => setState(() => _iconIndex = i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: _iconIndex == i ? Color(_color) : fade(Color(_color), 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(ic, color: _iconIndex == i ? Colors.white : Color(_color), size: 22),
                                ),
                              ),
                            ),
                        ]),
                      ]),
                    ),
                  ),
          ),
        ]),
      ),
      Step(
        title: const Text('Detail dan jadwal'),
        isActive: _step >= 1,
        state: _step > 1 ? StepState.complete : StepState.indexed,
        content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: _name, onChanged: (_) => setState(() {}), decoration: fieldDeco(context, 'Nama kas', hint: 'Contoh: Kas Kelas SI-3')),
          gap,
          TextField(controller: _desc, maxLines: 2, decoration: fieldDeco(context, 'Deskripsi (opsional)')),
          gap,
          const Text('Mode kas', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          chipsWrap([
            for (final m in FundMode.values)
              ChoiceChip(
                label: Text(m.label),
                selected: _mode == m,
                onSelected: (_) => setState(() {
                  _mode = m;
                  if (m == FundMode.patungan) _freq = Freq.once;
                  if (m != FundMode.patungan && _freq == Freq.once) _freq = Freq.weekly;
                  if (m == FundMode.target && _freq == Freq.biweekly) _freq = Freq.weekly;
                }),
              ),
          ]),
          const SizedBox(height: 4),
          Text(_mode.hint, style: TextStyle(color: context.pal.muted, fontSize: 12)),
          gap,
          if (_mode == FundMode.rutin) ...[
            chipsWrap([
              for (final f in [Freq.weekly, Freq.biweekly, Freq.monthly])
                ChoiceChip(label: Text(f.label), selected: _freq == f, onSelected: (_) => setState(() => _freq = f)),
            ]),
            gap,
            MoneyField(controller: _amount, label: 'Iuran per orang ${_freq.per}', onChanged: (_) => setState(() {})),
            _dateTile('Mulai tagihan pertama', _start, (d) => setState(() => _start = d)),
          ],
          if (_mode == FundMode.target) ...[
            MoneyField(controller: _target, label: 'Target total', onChanged: (_) => setState(() {})),
            _dateTile('Tenggat target', _targetDate, (d) => setState(() => _targetDate = d), first: DateTime.now()),
            TextField(
              controller: _members,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: fieldDeco(context, 'Perkiraan jumlah anggota'),
            ),
            gap,
            chipsWrap([
              for (final f in [Freq.weekly, Freq.monthly])
                ChoiceChip(label: Text('Setor ${f.label.toLowerCase()}'), selected: _freq == f, onSelected: (_) => setState(() => _freq = f)),
            ]),
            gap,
            MoneyField(controller: _amount, label: 'Setoran per orang ${_freq.per}'),
            if (_suggested > 0)
              TextButton.icon(
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: Text('Pakai saran ${rp(_suggested)} ${_freq.per}'),
                onPressed: () => setState(() => _amount.text = '$_suggested'),
              ),
          ],
          if (_mode == FundMode.patungan) ...[
            MoneyField(controller: _amount, label: 'Nominal per orang'),
            _dateTile('Batas bayar', _start, (d) => setState(() => _start = d)),
          ],
          if (_mode == FundMode.bebas)
            Text('Tidak ada tagihan otomatis. Cocok untuk kas pribadi, dana sosial, atau kas kepanitiaan.',
                style: TextStyle(color: context.pal.muted)),
          gap,
          // uang kas yang sudah terkumpul sebelum pakai KASIN
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            decoration: BoxDecoration(
              color: _hasOpening ? fade(Color(_color), 0.08) : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _hasOpening ? fade(Color(_color), 0.4) : context.pal.line),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(Icons.savings_rounded, color: Color(_color)),
                title: const Text('Sudah ada uang kas sebelumnya?', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Misal sudah ngumpulin dari bulan Oktober. Saldonya langsung dimasukkan.'),
                value: _hasOpening,
                onChanged: (v) => setState(() => _hasOpening = v),
              ),
              if (_hasOpening) ...[
                MoneyField(controller: _opening, label: 'Uang yang sudah terkumpul', onChanged: (_) => setState(() {})),
                _dateTile('Terkumpul sejak', _openingDate, (d) => setState(() => _openingDate = d),
                    first: DateTime.now().subtract(const Duration(days: 365 * 5))),
                Text('Dicatat sebagai "Saldo awal" di riwayat transaksi, jadi tetap transparan.',
                    style: TextStyle(color: context.pal.muted, fontSize: 12)),
                if (_mode == FundMode.rutin) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: fade(kGood, .1), borderRadius: BorderRadius.circular(14), border: Border.all(color: fade(kGood, .35))),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.auto_awesome_rounded, color: kGood, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Otomatis: rekap iuran dimulai ${fmtDate(_openingDate)}, dan semua minggu sebelum tagihan pertama (${fmtDate(_start)}) '
                          'dianggap LUNAS lewat saldo awal. Jadi atur "Mulai tagihan pertama" ke minggu pertama yang belum dibayar.',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.35),
                        ),
                      ),
                    ]),
                  ),
                ],
              ],
            ]),
          ),
          gap,
          PayAccountsEditor(accounts: _accounts, onChanged: (v) => setState(() => _accounts = v)),
        ]),
      ),
      Step(
        title: const Text('Aturan kas'),
        isActive: _step >= 2,
        state: _step > 2 ? StepState.complete : StepState.indexed,
        content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          MoneyField(controller: _threshold, label: 'Ambang persetujuan', helper: 'Pengeluaran di atas nominal ini wajib disetujui penyetuju.'),
          gap,
          const Text('Aturan persetujuan', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          chipsWrap([
            for (final q in Quorum.values)
              ChoiceChip(label: Text(q.label), selected: _quorum == q, onSelected: (_) => setState(() => _quorum = q)),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Transparan untuk semua anggota'),
            subtitle: const Text('Anggota bisa melihat rincian transaksi dan bukti.'),
            value: _transparent,
            onChanged: (v) => setState(() => _transparent = v),
          ),
          const Text('Masa tenggang sebelum dianggap terlambat', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          chipsWrap([
            for (final g in [0, 1, 2, 3, 7])
              ChoiceChip(label: Text(g == 0 ? 'Tanpa' : '$g hari'), selected: _grace == g, onSelected: (_) => setState(() => _grace = g)),
          ]),
          gap,
          const Text('Warna kas', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final c in fundPalette)
              GestureDetector(
                onTap: () => setState(() => _color = c),
                child: AnimatedScale(
                  scale: _color == c ? 1.18 : 1,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutBack,
                  child: CircleAvatar(
                    radius: 17,
                    backgroundColor: Color(c),
                    child: _color == c ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                  ),
                ),
              ),
          ]),
        ]),
      ),
      Step(
        title: const Text('Periksa dan buat'),
        isActive: _step >= 3,
        content: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_name.text.isEmpty ? '(tanpa nama)' : _name.text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('Jenis: ${_tpl.key == 'lainnya' && _typeName.text.trim().isNotEmpty ? _typeName.text.trim() : _tpl.label} · ${_mode.label}'),
            if (_mode == FundMode.rutin) Text('Iuran: ${rp(parseRp(_amount.text))} ${_freq.per}, mulai ${fmtDate(_start)}'),
            if (_mode == FundMode.target) ...[
              Text('Target: ${rp(parseRp(_target.text))} sebelum ${fmtDate(_targetDate)}'),
              Text('Setoran: ${rp(parseRp(_amount.text))} ${_freq.per}'),
            ],
            if (_mode == FundMode.patungan) Text('Patungan: ${rp(parseRp(_amount.text))} per orang, batas ${fmtDate(_start)}'),
            Text('Persetujuan: di atas ${rp(parseRp(_threshold.text))} · ${_quorum.label.toLowerCase()}'),
            Text('Transparansi: ${_transparent ? 'terbuka untuk anggota' : 'hanya pengurus'}'),
            Text('Masa tenggang: $_grace hari'),
            if (_accounts.isNotEmpty) Text('Tujuan bayar: ${_accounts.map((a) => a.provider).join(', ')}'),
            if (_hasOpening && parseRp(_opening.text) > 0)
              Text('Saldo awal: ${rp(parseRp(_opening.text))} (terkumpul sejak ${fmtDate(_openingDate)})',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('Kamu akan menjadi Pemilik kas ini.', style: TextStyle(color: context.pal.muted)),
          ]),
        ),
      ),
    ];

    const titles = ['Jenis', 'Detail', 'Aturan', 'Periksa'];
    final color = Color(_color);
    final typeName = _tpl.key == 'lainnya' && _typeName.text.trim().isNotEmpty ? _typeName.text.trim() : _tpl.label;
    final icon = _tpl.key == 'lainnya' ? customFundIcons[_iconIndex] : _tpl.icon;

    void next() {
      final err = _validate(_step);
      if (err != null) return toast(context, err);
      if (_step == steps.length - 1) {
        _create();
      } else {
        setState(() => _step++);
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Buat kas baru', style: TextStyle(fontWeight: FontWeight.w800))),
      body: Backdrop(
        child: MaxWidth(
          maxWidth: 980,
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 120), children: [
            // pratinjau kas yang sedang dibuat
            FadeSlideIn(
              child: HeroCard(
                color: color,
                child: Row(children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    transitionBuilder: (c, a) => RotationTransition(turns: Tween(begin: -0.25, end: 0.0).animate(a), child: ScaleTransition(scale: a, child: c)),
                    child: Container(
                      key: ValueKey(icon),
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: Colors.white.withAlpha(60), borderRadius: BorderRadius.circular(18)),
                      child: Icon(icon, color: Colors.white, size: 30),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(typeName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                      const SizedBox(height: 2),
                      Text(_name.text.trim().isEmpty ? 'Kas barumu' : _name.text.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 2),
                      Text(
                        _mode == FundMode.bebas ? 'Tanpa iuran wajib' : '${rp(parseRp(_amount.text))} ${_freq.per} · ${_mode.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white.withAlpha(225), fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  const Coin(size: 40),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            // indikator langkah
            Row(children: [
              for (var i = 0; i < titles.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      if (i > _step) {
                        final err = _validate(_step);
                        if (err != null) return toast(context, err);
                        if (i > _step + 1) return;
                      }
                      setState(() => _step = i);
                    },
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: i <= _step ? 1.0 : 0.0),
                          duration: const Duration(milliseconds: 450),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, __) => LinearProgressIndicator(
                            value: v,
                            minHeight: 6,
                            color: color,
                            backgroundColor: fade(color, 0.15),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('${i + 1}. ${titles[i]}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: i == _step ? FontWeight.w800 : FontWeight.w600,
                            color: i == _step ? color : context.pal.muted,
                          )),
                    ]),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(a), child: child),
              ),
              layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, if (current != null) current]),
              child: KeyedSubtree(
                key: ValueKey(_step),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_stepTitle(steps[_step]), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 12),
                  _step == 0 ? steps[0].content : Panel(child: steps[_step].content),
                ]),
              ),
            ),
          ]),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 940),
              child: Row(children: [
              if (_step > 0) ...[
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                    onPressed: () => setState(() => _step--),
                    child: const Text('Kembali', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 3,
                child: PressScale(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: color, foregroundColor: Colors.white),
                    onPressed: next,
                    icon: Icon(_step == steps.length - 1 ? Icons.rocket_launch_rounded : Icons.arrow_forward_rounded),
                    label: Text(_step == steps.length - 1 ? 'Buat kas sekarang' : 'Lanjut',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                  ),
                ),
              ),
            ]),
            ),
          ),
        ),
      ),
    );
  }

  String _stepTitle(Step s) {
    final t = s.title;
    return t is Text ? (t.data ?? '') : '';
  }
}

class _TypeCard extends StatelessWidget {
  final FundTemplate t;
  final bool selected;
  final VoidCallback onTap;
  const _TypeCard({required this.t, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = Color(t.color);
    return PressScale(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: selected ? LinearGradient(colors: [c, shiftHue(c, 30, lighten: 0.05)], begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
            color: selected ? null : p.surface,
            border: Border.all(color: selected ? Colors.transparent : p.line),
            boxShadow: selected ? [BoxShadow(color: fade(c, 0.4), blurRadius: 18, offset: const Offset(0, 10), spreadRadius: -6)] : null,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: selected ? Colors.white.withAlpha(60) : fade(c, 0.13), borderRadius: BorderRadius.circular(13)),
                child: Icon(t.icon, color: selected ? Colors.white : c, size: 22),
              ),
              const Spacer(),
              AnimatedScale(
                scale: selected ? 1 : 0,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                child: const Icon(Icons.check_circle_rounded, color: Colors.white, size: 22),
              ),
            ]),
            const SizedBox(height: 10),
            Text(t.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: selected ? Colors.white : p.ink)),
            const SizedBox(height: 2),
            SizedBox(
              height: 32,
              child: Text(t.hint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, height: 1.3, color: selected ? Colors.white.withAlpha(225) : p.muted)),
            ),
          ]),
        ),
      ),
    );
  }
}
