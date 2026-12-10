import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/fund_card.dart';
import 'activity_screen.dart';
import 'approvals_screen.dart';
import 'compliance_screen.dart';
import 'create_fund_screen.dart';
import 'pay_screen.dart';
import 'profile_screen.dart';
import 'verify_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final pages = [
      DashboardPage(onOpenTab: (i) => setState(() => _index = i)),
      const FundsPage(),
      const MyBillsPage(),
      const ActivityPage(),
      const ProfilePage(),
    ];
    final openBills = s.myOpenBills().length;
    final unread = s.unreadCount;
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _index, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
          const NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'Kas'),
          NavigationDestination(
            icon: Badge(isLabelVisible: openBills > 0, label: Text('$openBills'), child: const Icon(Icons.receipt_long_outlined)),
            selectedIcon: const Icon(Icons.receipt_long),
            label: 'Tagihan',
          ),
          NavigationDestination(
            icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_outlined)),
            selectedIcon: const Icon(Icons.notifications),
            label: 'Aktivitas',
          ),
          const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}

Future<void> showNewFundSheet(BuildContext context) async {
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.add)),
          title: const Text('Buat kas baru'),
          subtitle: const Text('Kamu otomatis menjadi pemilik kas'),
          onTap: () {
            Navigator.pop(ctx);
            Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateFundScreen()));
          },
        ),
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.qr_code_2)),
          title: const Text('Gabung dengan kode'),
          subtitle: const Text('Masukkan 6 karakter kode dari bendahara'),
          onTap: () async {
            Navigator.pop(ctx);
            final code = await askText(context, title: 'Kode kas', hint: 'Contoh: K7MX2P', ok: 'Gabung');
            if (code == null || !context.mounted) return;
            showResult(context, context.read<AppState>().joinByCode(code));
          },
        ),
        const SizedBox(height: 12),
      ]),
    ),
  );
}

// ================================================================ Beranda

class DashboardPage extends StatelessWidget {
  final ValueChanged<int> onOpenTab;
  const DashboardPage({super.key, required this.onOpenTab});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final user = s.currentUser!;
    final funds = s.myFunds;
    final managed = funds.where((f) => s.canManage(f.id)).toList();
    final open = s.myOpenBills();
    final openTotal = open.fold(0, (a, b) => a + b.amount);
    final lateCount = open.where((b) => s.statusOf(b) == BillStatus.overdue).length;
    final upcoming = s.myBills().where((b) => s.statusOf(b) == BillStatus.unpaid).take(3).toList();

    final actions = <Widget>[];
    for (final f in funds) {
      final pv = s.canManage(f.id) ? s.pendingPayments(f.id).length : 0;
      if (pv > 0) {
        actions.add(_ActionTile(
          icon: Icons.fact_check_outlined,
          color: kWarn,
          title: '$pv pembayaran perlu diverifikasi',
          subtitle: f.name,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VerifyScreen(fundId: f.id))),
        ));
      }
      final dc = s.decisionCount(f.id);
      if (dc > 0) {
        actions.add(_ActionTile(
          icon: Icons.how_to_vote_outlined,
          color: const Color(0xFF2563EB),
          title: '$dc pengajuan menunggu keputusanmu',
          subtitle: f.name,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ApprovalsScreen(fundId: f.id))),
        ));
      }
      if (s.canManage(f.id) && f.mode != FundMode.bebas) {
        final plan = s.plansOf(f.id, activeOnly: true).firstOrNull;
        if (plan != null) {
          final c = s.compliance(f.id, plan.id);
          if (c.lateMembers > 0) {
            actions.add(_ActionTile(
              icon: Icons.grid_view_rounded,
              color: kBad,
              title: '${c.lateMembers} anggota menunggak ${rp(c.arrearsTotal)}',
              subtitle: f.name,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ComplianceScreen(fundId: f.id))),
            ));
          }
        }
      }
    }

    return RefreshIndicator(
      onRefresh: () async => s.refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Halo,', style: TextStyle(color: kMuted)),
                Text(user.name.split(' ').first, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              ]),
            ),
            IconButton.filledTonal(onPressed: () => showNewFundSheet(context), icon: const Icon(Icons.add)),
          ]),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [kPrimary, Color(0xFF115E59)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(managed.isEmpty ? 'Total tagihanmu' : 'Saldo kas yang kamu kelola', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 6),
              Text(rp(managed.isEmpty ? openTotal : s.managedTotal),
                  style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                managed.isEmpty
                    ? '${open.length} tagihan dari ${funds.length} kas yang kamu ikuti'
                    : 'Dari ${managed.length} kas. Saldo setiap kas tetap terpisah.',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Panel(
            onTap: () => onOpenTab(2),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: fade(open.isEmpty ? kGood : (lateCount > 0 ? kBad : kWarn), 0.12),
                child: Icon(open.isEmpty ? Icons.check_circle_outline : Icons.receipt_long_outlined,
                    color: open.isEmpty ? kGood : (lateCount > 0 ? kBad : kWarn)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(open.isEmpty ? 'Semua tagihanmu lunas' : 'Tagihanmu: ${rp(openTotal)}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    open.isEmpty
                        ? 'Terima kasih sudah tertib membayar.'
                        : '${open.length} tagihan${lateCount > 0 ? ', $lateCount terlambat' : ''} · jatuh tempo terdekat ${relativeDay(open.first.due).toLowerCase()}',
                    style: const TextStyle(color: kMuted, fontSize: 12),
                  ),
                ]),
              ),
              if (open.isNotEmpty)
                FilledButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PayScreen(fundId: open.first.fundId))),
                  child: const Text('Bayar'),
                ),
            ]),
          ),
          if (actions.isNotEmpty) ...[
            const SectionTitle('Perlu tindakan'),
            Panel(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: actions)),
          ],
          SectionTitle('Kas kamu', trailing: TextButton(onPressed: () => onOpenTab(1), child: const Text('Semua'))),
          if (funds.isEmpty)
            EmptyState(
              icon: Icons.account_balance_wallet_outlined,
              text: 'Kamu belum punya kas. Buat kas baru atau gabung dengan kode dari bendahara.',
              action: FilledButton.icon(onPressed: () => showNewFundSheet(context), icon: const Icon(Icons.add), label: const Text('Mulai')),
            )
          else
            for (final f in funds) Padding(padding: const EdgeInsets.only(bottom: 10), child: FundCard(fund: f)),
          if (upcoming.isNotEmpty) ...[
            const SectionTitle('Jadwal terdekat'),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final b in upcoming)
                  ListTile(
                    leading: const Icon(Icons.event_outlined),
                    title: Text('${s.fundById(b.fundId)!.name} · ${b.period}'),
                    subtitle: Text('${rp(b.amount)} · ${fmtDate(b.due)}'),
                    trailing: Text(relativeDay(b.due), style: const TextStyle(color: kMuted, fontSize: 12)),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ActionTile({required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(backgroundColor: fade(color, 0.12), child: Icon(icon, color: color, size: 20)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

// ================================================================ Kas

class FundsPage extends StatelessWidget {
  const FundsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final funds = context.watch<AppState>().myFunds;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showNewFundSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Kas baru'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          const Text('Kas saya', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('${funds.length} kas aktif · peranmu bisa berbeda di setiap kas', style: const TextStyle(color: kMuted)),
          const SizedBox(height: 16),
          if (funds.isEmpty)
            const EmptyState(icon: Icons.account_balance_wallet_outlined, text: 'Belum ada kas.')
          else
            for (final f in funds) Padding(padding: const EdgeInsets.only(bottom: 10), child: FundCard(fund: f)),
        ],
      ),
    );
  }
}

// ================================================================ Tagihan

class MyBillsPage extends StatelessWidget {
  const MyBillsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final all = s.myBills();
    final open = all.where(s.isOpen).toList();
    final pending = all.where((b) => b.status == BillStatus.pending).toList();
    final done = all.where((b) => b.status == BillStatus.paid || b.status == BillStatus.waived).toList().reversed.take(15).toList();
    final byFund = <String, List<Bill>>{};
    for (final b in open) {
      byFund.putIfAbsent(b.fundId, () => []).add(b);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Text('Tagihan saya', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(open.isEmpty ? 'Tidak ada tagihan yang harus dibayar.' : 'Total ${rp(open.fold(0, (a, b) => a + b.amount))} dari ${byFund.length} kas',
            style: const TextStyle(color: kMuted)),
        if (byFund.isNotEmpty) const SectionTitle('Perlu dibayar'),
        for (final e in byFund.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(s.fundById(e.key)!.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                  FilledButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PayScreen(fundId: e.key))),
                    child: Text('Bayar ${rp(e.value.fold(0, (a, b) => a + b.amount))}'),
                  ),
                ]),
                const Divider(),
                for (final b in e.value)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.period, style: const TextStyle(fontWeight: FontWeight.w500)),
                          Text('Jatuh tempo ${fmtDate(b.due)}', style: const TextStyle(color: kMuted, fontSize: 12)),
                        ]),
                      ),
                      Text(rp(b.amount)),
                      const SizedBox(width: 8),
                      BillPill(s.statusOf(b)),
                    ]),
                  ),
              ]),
            ),
          ),
        if (pending.isNotEmpty) ...[
          const SectionTitle('Menunggu verifikasi'),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final b in pending)
                ListTile(
                  title: Text('${s.fundById(b.fundId)!.name} · ${b.period}'),
                  subtitle: Text(rp(b.amount)),
                  trailing: const BillPill(BillStatus.pending),
                ),
            ]),
          ),
        ],
        if (done.isNotEmpty) ...[
          const SectionTitle('Riwayat'),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final b in done)
                ListTile(
                  dense: true,
                  title: Text('${s.fundById(b.fundId)!.name} · ${b.period}'),
                  subtitle: Text(b.status == BillStatus.waived ? 'Dibebaskan: ${b.waiveReason ?? '-'}' : rp(b.amount)),
                  trailing: BillPill(b.status),
                ),
            ]),
          ),
        ],
        if (all.isEmpty) const EmptyState(icon: Icons.receipt_long_outlined, text: 'Belum ada tagihan. Tagihan muncul otomatis saat kas punya jadwal iuran.'),
      ],
    );
  }
}
