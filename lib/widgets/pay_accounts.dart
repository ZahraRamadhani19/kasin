import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../theme.dart';
import 'common.dart';
import 'motion.dart';

const _banks = ['BCA', 'BRI', 'BNI', 'Mandiri', 'BSI', 'SeaBank', 'Jago', 'CIMB Niaga', 'Permata', 'BTN'];
const _wallets = ['DANA', 'OVO', 'GoPay', 'ShopeePay', 'LinkAja'];

Color providerColor(String p) => switch (p.toLowerCase()) {
      'bca' => const Color(0xFF0060AF),
      'bri' => const Color(0xFF00529C),
      'bni' => const Color(0xFFF15A23),
      'mandiri' => const Color(0xFF003D79),
      'bsi' => const Color(0xFF00A39D),
      'seabank' => const Color(0xFFEE4D2D),
      'jago' => const Color(0xFFF5A623),
      'cimb niaga' => const Color(0xFF7A0019),
      'permata' => const Color(0xFF1B8A3C),
      'btn' => const Color(0xFF0F4C9A),
      'dana' => const Color(0xFF118EEA),
      'ovo' => const Color(0xFF4C3494),
      'gopay' => const Color(0xFF00AA13),
      'shopeepay' => const Color(0xFFEE4D2D),
      'linkaja' => const Color(0xFFE82529),
      _ => const Color(0xFF6D28D9),
    };

bool isWallet(String p) => _wallets.any((w) => w.toLowerCase() == p.toLowerCase());

/// Lingkaran berwarna dengan singkatan bank/e-wallet.
class ProviderBadge extends StatelessWidget {
  final String provider;
  final double size;
  const ProviderBadge(this.provider, {super.key, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final c = providerColor(provider);
    final label = provider.length <= 4 ? provider.toUpperCase() : provider.substring(0, 3).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.32),
        gradient: LinearGradient(colors: [c, shiftHue(c, 20, lighten: 0.08)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: FittedBox(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.3)),
        ),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  final PayAccount account;
  final Widget trailing;
  const _AccountTile({required this.account, required this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      child: Row(children: [
        ProviderBadge(account.provider),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${account.provider} · ${isWallet(account.provider) ? 'e-wallet' : 'rekening'}',
                style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
            Text(account.number, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 0.5)),
            if (account.holder.isNotEmpty)
              Text('a.n. ${account.holder}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12.5)),
          ]),
        ),
        trailing,
      ]),
    );
  }
}

/// Daftar rekening/e-wallet yang bisa ditambah dan dihapus (untuk pengurus).
class PayAccountsEditor extends StatelessWidget {
  final List<PayAccount> accounts;
  final ValueChanged<List<PayAccount>> onChanged;
  const PayAccountsEditor({super.key, required this.accounts, required this.onChanged});

  Future<void> _add(BuildContext context) async {
    final a = await showModalBottomSheet<List<PayAccount>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.pal.surface,
      builder: (_) => const _AccountForm(),
    );
    if (a != null && a.isNotEmpty) onChanged([...accounts, ...a]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(Icons.account_balance_wallet_rounded, color: p.primaryText, size: 20),
        const SizedBox(width: 8),
        const Expanded(child: Text('Rekening & e-wallet tujuan bayar', style: TextStyle(fontWeight: FontWeight.w800))),
      ]),
      const SizedBox(height: 4),
      Text('Bisa lebih dari satu, misalnya BCA, DANA, dan GoPay. Anggota tinggal pilih dan salin nomornya. '
          'Kas tunai/cash saja? Lewati bagian ini, pembayaran tunai selalu tersedia.',
          style: TextStyle(color: p.muted, fontSize: 12.5)),
      const SizedBox(height: 10),
      for (final (i, a) in accounts.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FadeSlideIn(
            child: _AccountTile(
              account: a,
              trailing: IconButton(
                tooltip: 'Hapus',
                icon: const Icon(Icons.delete_outline_rounded, color: kBad),
                onPressed: () => onChanged([...accounts]..removeAt(i)),
              ),
            ),
          ),
        ),
      PressScale(
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: () => _add(context),
          icon: const Icon(Icons.add_rounded),
          label: Text(accounts.isEmpty ? 'Tambah rekening / e-wallet' : 'Tambah lagi', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ),
    ]);
  }
}

/// Tampilan untuk anggota saat membayar: semua tujuan transfer + tombol salin.
class PayAccountsView extends StatelessWidget {
  final Fund fund;
  const PayAccountsView({super.key, required this.fund});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (fund.accounts.isEmpty && fund.paymentInfo.trim().isEmpty) {
      return Text('Bendahara belum mengisi info rekening.', style: TextStyle(color: p.muted));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final a in fund.accounts)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _AccountTile(
            account: a,
            trailing: IconButton(
              tooltip: 'Salin nomor',
              icon: Icon(Icons.copy_rounded, color: p.primaryText),
              onPressed: () => copyText(context, a.number, '${a.provider} ${a.number} disalin.'),
            ),
          ),
        ),
      if (fund.paymentInfo.trim().isNotEmpty)
        Panel(
          color: p.soft,
          border: false,
          child: Row(children: [
            Icon(Icons.account_balance_rounded, color: p.primaryText),
            const SizedBox(width: 12),
            Expanded(child: Text(fund.paymentInfo, style: const TextStyle(fontWeight: FontWeight.w600))),
            IconButton(
              icon: Icon(Icons.copy_rounded, color: p.primaryText),
              onPressed: () => copyText(context, fund.paymentInfo, 'Info pembayaran disalin.'),
            ),
          ]),
        ),
    ]);
  }
}

class _AccountForm extends StatefulWidget {
  const _AccountForm();

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

/// Pilih BANYAK bank / e-wallet sekaligus, isi nomornya masing-masing, simpan sekali.
class _AccountFormState extends State<_AccountForm> {
  final List<String> _picked = [];
  final Map<String, TextEditingController> _num = {};
  final _otherName = TextEditingController();
  final _holder = TextEditingController();
  final _sharedPhone = TextEditingController();
  bool _other = false;
  bool _cash = false;
  bool _samePhone = true;
  String? _error; // pesan salah tampil di dalam form (bukan di belakang lembar ini)

  static const _otherKey = '__lainnya__';

  @override
  void dispose() {
    for (final c in _num.values) {
      c.dispose();
    }
    _otherName.dispose();
    _holder.dispose();
    _sharedPhone.dispose();
    super.dispose();
  }

  TextEditingController _ctl(String key) => _num.putIfAbsent(key, TextEditingController.new);

  List<String> get _keys => [..._picked, if (_other) _otherKey];
  List<String> get _pickedWallets => _picked.where(isWallet).toList();
  bool get _useShared => _samePhone && _pickedWallets.length > 1;

  void _toggle(String it) => setState(() {
        _cash = false;
        _error = null;
        _picked.contains(it) ? _picked.remove(it) : _picked.add(it);
      });

  void _save() {
    if (_keys.isEmpty) return setState(() => _error = 'Pilih minimal satu bank atau e-wallet.');
    final out = <PayAccount>[];
    for (final k in _keys) {
      final name = k == _otherKey ? _otherName.text.trim() : k;
      if (name.isEmpty) return setState(() => _error = 'Tulis nama bank / e-wallet untuk pilihan "Lainnya".');
      if (RegExp(r'cash|tunai', caseSensitive: false).hasMatch(name)) return setState(() => _cash = true);
      final number = (_useShared && isWallet(k) ? _sharedPhone.text : _ctl(k).text).trim();
      if (number.replaceAll(RegExp(r'[^0-9]'), '').length < 5) {
        return setState(() => _error = 'Nomor untuk $name terlalu pendek (minimal 5 angka).');
      }
      out.add(PayAccount(provider: name, number: number, holder: _holder.text.trim()));
    }
    Navigator.pop(context, out);
  }

  Widget _chips(String title, List<String> items, IconData icon) {
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, size: 16, color: p.muted),
        const SizedBox(width: 6),
        Text(title, style: TextStyle(color: p.muted, fontWeight: FontWeight.w800, fontSize: 12.5)),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final it in items)
          FilterChip(
            avatar: CircleAvatar(backgroundColor: providerColor(it), radius: 7),
            label: Text(it, style: const TextStyle(fontWeight: FontWeight.w700)),
            selected: _picked.contains(it),
            selectedColor: fade(providerColor(it), .18),
            checkmarkColor: providerColor(it),
            side: BorderSide(color: _picked.contains(it) ? providerColor(it) : p.line),
            onSelected: (_) => _toggle(it),
          ),
      ]),
      const SizedBox(height: 14),
    ]);
  }

  Widget _numberField(String key) {
    final name = key == _otherKey ? (_otherName.text.trim().isEmpty ? 'Lainnya' : _otherName.text.trim()) : key;
    final wallet = key != _otherKey && isWallet(key);
    final c = key == _otherKey ? context.pal.primary : providerColor(key);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: _ctl(key),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 \-]'))],
        decoration: fieldDeco(context, wallet ? 'Nomor HP $name' : 'No. rekening $name',
            prefixIcon: Padding(
              padding: const EdgeInsets.all(12),
              child: CircleAvatar(backgroundColor: c, radius: 9, child: Icon(wallet ? Icons.phone_android_rounded : Icons.account_balance_rounded, size: 11, color: Colors.white)),
            )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final keys = _keys;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Tambah tujuan bayar', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Boleh pilih banyak sekaligus, misalnya BCA + DANA + GoPay.', style: TextStyle(color: p.muted, fontSize: 12.5)),
          const SizedBox(height: 14),
          _chips('Bank', _banks, Icons.account_balance_rounded),
          _chips('E-wallet', _wallets, Icons.phone_android_rounded),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilterChip(
              avatar: const Icon(Icons.more_horiz_rounded, size: 18),
              label: const Text('Lainnya', style: TextStyle(fontWeight: FontWeight.w700)),
              selected: _other,
              onSelected: (_) => setState(() {
                _other = !_other;
                _cash = false;
                _error = null;
              }),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.payments_rounded, size: 18),
              label: const Text('Tunai / cash saja', style: TextStyle(fontWeight: FontWeight.w700)),
              selected: _cash,
              onSelected: (_) => setState(() {
                _cash = !_cash;
                _error = null;
              }),
            ),
          ]),
          if (_cash) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: fade(kGood, .1), borderRadius: BorderRadius.circular(16), border: Border.all(color: fade(kGood, .4))),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.check_circle_rounded, color: kGood),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tunai sudah otomatis tersedia, tidak perlu ditambahkan. Kalau kasnya cash saja, biarkan daftar rekening kosong. '
                    'Anggota tetap bisa memilih "Bayar tunai", lalu kamu tinggal konfirmasi.',
                    style: TextStyle(fontWeight: FontWeight.w600, height: 1.35),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: kGood),
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.thumb_up_alt_rounded),
              label: const Text('Oke, mengerti', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
            ),
          ] else ...[
            if (_other) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _otherName,
                onChanged: (_) => setState(() {}),
                decoration: fieldDeco(context, 'Nama bank / e-wallet lainnya', hint: 'Contoh: Bank Jatim, Flip'),
              ),
            ],
            if (keys.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(children: [
                const Icon(Icons.edit_note_rounded, size: 18),
                const SizedBox(width: 6),
                Text('Isi nomornya (${keys.length} dipilih)', style: const TextStyle(fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 10),
              if (_pickedWallets.length > 1)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _samePhone,
                  onChanged: (v) => setState(() => _samePhone = v),
                  title: const Text('Nomor HP sama untuk semua e-wallet', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                ),
              if (_useShared)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: _sharedPhone,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 \-]'))],
                    decoration: fieldDeco(context, 'Nomor HP untuk ${_pickedWallets.join(', ')}', prefixIcon: const Icon(Icons.phone_android_rounded)),
                  ),
                ),
              for (final k in keys)
                if (!(_useShared && k != _otherKey && isWallet(k))) _numberField(k),
              TextField(
                controller: _holder,
                textCapitalization: TextCapitalization.words,
                decoration: fieldDeco(context, 'Atas nama (untuk semua)', prefixIcon: const Icon(Icons.person_outline_rounded)),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Row(children: [
                const Icon(Icons.error_rounded, color: kBad, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(_error!, style: const TextStyle(color: kBad, fontWeight: FontWeight.w700))),
              ]),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(keys.length > 1 ? 'Simpan ${keys.length} tujuan bayar' : 'Simpan',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
            ),
          ],
        ]),
      ),
    );
  }
}
