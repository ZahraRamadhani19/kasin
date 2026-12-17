import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/pay_accounts.dart';

class FundSettingsScreen extends StatefulWidget {
  final String fundId;
  const FundSettingsScreen({super.key, required this.fundId});

  @override
  State<FundSettingsScreen> createState() => _FundSettingsScreenState();
}

class _FundSettingsScreenState extends State<FundSettingsScreen> {
  late final Fund _fund;
  late final TextEditingController _name;
  late final TextEditingController _desc;
  late final TextEditingController _payInfo;
  late final TextEditingController _threshold;
  late Quorum _quorum;
  late bool _transparent;
  late int _grace;
  late int _color;
  late List<String> _categories;
  String? _qris;
  late List<PayAccount> _accounts;

  @override
  void initState() {
    super.initState();
    _fund = context.read<AppState>().fundById(widget.fundId)!;
    _name = TextEditingController(text: _fund.name);
    _desc = TextEditingController(text: _fund.description);
    _payInfo = TextEditingController(text: _fund.paymentInfo);
    _threshold = TextEditingController(text: '${_fund.approvalThreshold}');
    _quorum = _fund.quorum;
    _transparent = _fund.transparent;
    _grace = _fund.graceDays;
    _color = _fund.color;
    _categories = List.of(_fund.categories);
    _qris = _fund.qrisPath;
    _accounts = List.of(_fund.accounts);
  }

  void _save() {
    final changes = <String>[];
    if (_name.text.trim().length < 3) return toast(context, 'Nama kas minimal 3 karakter.');
    if (_fund.name != _name.text.trim()) changes.add('nama → ${_name.text.trim()}');
    final th = parseRp(_threshold.text);
    if (_fund.approvalThreshold != th) changes.add('ambang ${rp(_fund.approvalThreshold)} → ${rp(th)}');
    if (_fund.quorum != _quorum) changes.add('aturan → ${_quorum.label.toLowerCase()}');
    if (_fund.transparent != _transparent) changes.add(_transparent ? 'transparansi dibuka' : 'transparansi ditutup');
    if (_fund.graceDays != _grace) changes.add('tenggang $_grace hari');
    if (_fund.paymentInfo != _payInfo.text.trim()) changes.add('info pembayaran');
    if (_fund.description != _desc.text.trim()) changes.add('deskripsi');
    if (_fund.color != _color) changes.add('warna');
    if (_fund.qrisPath != _qris) changes.add('QRIS');
    if (_fund.accounts.map((a) => a.text).join('|') != _accounts.map((a) => a.text).join('|')) changes.add('rekening/e-wallet');
    if (_fund.categories.join('|') != _categories.join('|')) changes.add('kategori');
    _fund
      ..name = _name.text.trim()
      ..description = _desc.text.trim()
      ..paymentInfo = _payInfo.text.trim()
      ..approvalThreshold = th
      ..quorum = _quorum
      ..transparent = _transparent
      ..graceDays = _grace
      ..color = _color
      ..categories = _categories
      ..qrisPath = _qris
      ..accounts = _accounts;
    context.read<AppState>().saveFundSettings(_fund, changes.isEmpty ? 'Tanpa perubahan' : changes.join(', '));
    toast(context, 'Pengaturan disimpan.');
    Navigator.pop(context);
  }

  Future<void> _addPlan(AppState s) async {
    final name = TextEditingController();
    final amount = TextEditingController();
    var freq = Freq.once;
    var start = DateTime.now().add(const Duration(days: 7));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Pos tagihan baru'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: name, decoration: fieldDeco(ctx, 'Nama', hint: 'Contoh: Patungan jersey')),
              const SizedBox(height: 8),
              MoneyField(controller: amount, label: 'Nominal per orang'),
              const SizedBox(height: 12),
              chipsWrap([
                for (final f in Freq.values)
                  ChoiceChip(label: Text(f.label), selected: freq == f, onSelected: (_) => setD(() => freq = f)),
              ]),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(freq == Freq.once ? 'Batas bayar' : 'Mulai'),
                subtitle: Text(fmtDate(start)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: start,
                    firstDate: DateTime.now().subtract(const Duration(days: 90)),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (d != null) setD(() => start = d);
                },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tambah')),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      showResult(context, s.addPlan(fundId: widget.fundId, name: name.text, amount: parseRp(amount.text), freq: freq, start: start));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final plans = s.plansOf(widget.fundId);
    const gap = SizedBox(height: 12);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan kas'),
        actions: [TextButton(onPressed: _save, child: const Text('Simpan'))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(controller: _name, decoration: fieldDeco(context, 'Nama kas')),
          gap,
          TextField(controller: _desc, maxLines: 2, decoration: fieldDeco(context, 'Deskripsi')),
          gap,
          PayAccountsEditor(accounts: _accounts, onChanged: (v) => setState(() => _accounts = v)),
          if (_payInfo.text.trim().isNotEmpty) ...[
            gap,
            TextField(controller: _payInfo, decoration: fieldDeco(context, 'Catatan pembayaran lama (boleh dikosongkan)')),
          ],
          gap,
          ProofPicker(path: _qris, label: 'Gambar QRIS kas (opsional)', onChanged: (v) => setState(() => _qris = v)),
          const SizedBox(height: 4),
          Text('QRIS tampil di layar bayar, jadi anggota tinggal scan.', style: TextStyle(color: context.pal.muted, fontSize: 12)),
          const SectionTitle('Aturan pengeluaran'),
          MoneyField(controller: _threshold, label: 'Ambang persetujuan'),
          gap,
          chipsWrap([
            for (final q in Quorum.values)
              ChoiceChip(label: Text(q.label), selected: _quorum == q, onSelected: (_) => setState(() => _quorum = q)),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Transparan untuk semua anggota'),
            value: _transparent,
            onChanged: (v) => setState(() => _transparent = v),
          ),
          const Text('Masa tenggang', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          chipsWrap([
            for (final g in [0, 1, 2, 3, 7])
              ChoiceChip(label: Text(g == 0 ? 'Tanpa' : '$g hari'), selected: _grace == g, onSelected: (_) => setState(() => _grace = g)),
          ]),
          const SectionTitle('Warna'),
          Wrap(spacing: 10, children: [
            for (final c in fundPalette)
              GestureDetector(
                onTap: () => setState(() => _color = c),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(c),
                  child: _color == c ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                ),
              ),
          ]),
          SectionTitle(
            'Kategori',
            trailing: TextButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Tambah'),
              onPressed: () async {
                final c = await askText(context, title: 'Kategori baru', ok: 'Tambah');
                if (c != null && !_categories.contains(c)) setState(() => _categories.add(c));
              },
            ),
          ),
          chipsWrap([
            for (final c in _categories) InputChip(label: Text(c), onDeleted: () => setState(() => _categories.remove(c))),
          ]),
          SectionTitle(
            'Pos tagihan',
            trailing: TextButton.icon(icon: const Icon(Icons.add, size: 18), label: const Text('Tambah'), onPressed: () => _addPlan(s)),
          ),
          if (plans.isEmpty) Text('Belum ada pos tagihan.', style: TextStyle(color: context.pal.muted)),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final p in plans)
                SwitchListTile(
                  title: Text(p.name),
                  subtitle: Text('${rp(p.amount)} ${p.freq == Freq.once ? 'sekali, batas ${fmtDate(p.start)}' : '${p.freq.per} · mulai ${fmtDate(p.start)}'}'),
                  value: p.active,
                  onChanged: (v) => s.setPlanActive(p.id, v),
                ),
            ]),
          ),
          const SizedBox(height: 4),
          Text('Menonaktifkan pos tagihan menghentikan tagihan berikutnya. Tagihan lama tetap tercatat.',
              style: TextStyle(color: context.pal.muted, fontSize: 12)),
          const SectionTitle('Zona berbahaya'),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: kBad),
            icon: const Icon(Icons.archive_outlined),
            label: const Text('Arsipkan kas'),
            onPressed: () async {
              final ok = await confirm(context,
                  title: 'Arsipkan kas?',
                  message: 'Kas tidak lagi muncul dan tagihan baru berhenti dibuat. Riwayat tetap tersimpan.',
                  ok: 'Arsipkan',
                  danger: true);
              if (!ok || !context.mounted) return;
              final r = s.archiveFund(widget.fundId);
              showResult(context, r);
              if (r.ok) Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
          if (s.isOwner(widget.fundId)) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kBad),
              icon: const Icon(Icons.delete_forever_rounded),
              label: const Text('Hapus kas permanen'),
              onPressed: () async {
                final f = s.fundById(widget.fundId)!;
                final typed = await askText(context,
                    title: 'Hapus "${f.name}" selamanya?',
                    hint: 'Ketik HAPUS untuk konfirmasi',
                    ok: 'Hapus permanen');
                if (typed == null || !context.mounted) return;
                if (typed.trim().toUpperCase() != 'HAPUS') {
                  toast(context, 'Batal: ketik HAPUS (huruf besar/kecil sama saja) untuk menghapus.');
                  return;
                }
                // Tutup halaman kas dulu supaya layar ini tidak dibangun ulang tanpa data kasnya.
                final messenger = ScaffoldMessenger.of(context);
                Navigator.of(context).popUntil((route) => route.isFirst);
                await Future<void>.delayed(const Duration(milliseconds: 450));
                final r = await s.deleteFund(widget.fundId);
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                    content: Text(r.message),
                    backgroundColor: r.ok ? const Color(0xFF2A0A1E) : kBad,
                    behavior: SnackBarBehavior.floating,
                  ));
              },
            ),
            const SizedBox(height: 6),
            Text('Semua anggota, tagihan, transaksi, dan riwayat kas ini hilang dari semua perangkat dan TIDAK bisa dikembalikan. '
                'Unduh cadangan dulu di menu Laporan kalau masih perlu datanya.',
                style: TextStyle(color: context.pal.muted, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
