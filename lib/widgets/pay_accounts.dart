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
    final a = await showModalBottomSheet<PayAccount>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.pal.surface,
      builder: (_) => const _AccountForm(),
    );
    if (a != null) onChanged([...accounts, a]);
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

class _AccountFormState extends State<_AccountForm> {
  String _provider = 'BCA';
  bool _other = false;
  final _otherName = TextEditingController();
  final _number = TextEditingController();
  final _holder = TextEditingController();
  bool _cash = false;
  String? _error; // pesan salah tampil di dalam form (bukan di belakang lembar ini)

  static bool _looksCash(String s) => RegExp(r'cash|tunai|uang', caseSensitive: false).hasMatch(s);

  void _save() {
    final provider = _other ? _otherName.text.trim() : _provider;
    if (_cash || _looksCash(provider)) {
      setState(() => _cash = true);
      return;
    }
    if (provider.isEmpty) return setState(() => _error = 'Tulis nama bank atau e-wallet.');
    if (_number.text.trim().length < 5) return setState(() => _error = 'Nomor rekening / HP terlalu pendek (minimal 5 angka).');
    Navigator.pop(context, PayAccount(provider: provider, number: _number.text.trim(), holder: _holder.text.trim()));
  }

  Widget _chips(String title, List<String> items) {
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: TextStyle(color: p.muted, fontWeight: FontWeight.w700, fontSize: 12.5)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final it in items)
          ChoiceChip(
            avatar: CircleAvatar(backgroundColor: providerColor(it), radius: 7),
            label: Text(it),
            selected: !_other && _provider == it,
            onSelected: (_) => setState(() {
              _provider = it;
              _other = false;
              _cash = false;
              _error = null;
            }),
          ),
      ]),
      const SizedBox(height: 12),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final wallet = !_other && isWallet(_provider);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Tambah tujuan bayar', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          _chips('Bank', _banks),
          _chips('E-wallet', _wallets),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              avatar: const Icon(Icons.payments_rounded, size: 18),
              label: const Text('Tunai / cash saja'),
              selected: _cash,
              onSelected: (_) => setState(() {
                _cash = true;
                _other = false;
                _error = null;
              }),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.more_horiz_rounded, size: 18),
              label: const Text('Lainnya'),
              selected: _other,
              onSelected: (_) => setState(() {
                _other = true;
                _cash = false;
                _error = null;
              }),
            ),
          ]),
          if (_cash) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: fade(kGood, .1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: fade(kGood, .4)),
              ),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.check_circle_rounded, color: kGood),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tunai sudah otomatis tersedia, tidak perlu ditambahkan. '
                    'Kalau kasnya cash saja, biarkan daftar rekening kosong. Anggota tetap bisa memilih "Bayar tunai", lalu kamu tinggal konfirmasi.',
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
            const SizedBox(height: 10),
            TextField(controller: _otherName, decoration: fieldDeco(context, 'Nama bank / e-wallet', hint: 'Contoh: Bank Jatim, Flip')),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _number,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 \-]'))],
            decoration: fieldDeco(context, wallet ? 'Nomor HP $_provider' : 'Nomor rekening',
                prefixIcon: Icon(wallet ? Icons.phone_android_rounded : Icons.numbers_rounded)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _holder,
            textCapitalization: TextCapitalization.words,
            decoration: fieldDeco(context, 'Atas nama', hint: 'Contoh: Rina Lestari', prefixIcon: const Icon(Icons.person_outline_rounded)),
          ),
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
            label: const Text('Simpan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
          ),
          ],
        ]),
      ),
    );
  }
}
