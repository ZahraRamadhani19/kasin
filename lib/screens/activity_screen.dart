import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(children: [
            const Expanded(child: Text('Aktivitas', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
            TextButton(onPressed: () => context.read<AppState>().markAllRead(), child: const Text('Tandai dibaca')),
          ]),
        ),
        const TabBar(tabs: [Tab(text: 'Notifikasi'), Tab(text: 'Log audit')]),
        const Expanded(child: TabBarView(children: [_NotifList(), AuditList()])),
      ]),
    );
  }
}

class _NotifList extends StatelessWidget {
  const _NotifList();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = s.myNotifs;
    if (list.isEmpty) return const EmptyState(icon: Icons.notifications_none, text: 'Belum ada notifikasi.');
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (_, i) {
        final n = list[i];
        final fund = n.fundId == null ? null : s.fundById(n.fundId!);
        final color = fund == null ? kPrimary : Color(fund.color);
        return ListTile(
          tileColor: n.read ? null : fade(kPrimary, 0.05),
          leading: CircleAvatar(backgroundColor: fade(color, 0.12), child: Icon(_iconFor(n.title), color: color, size: 20)),
          title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w700)),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n.body),
            const SizedBox(height: 2),
            Text(fmtDateTime(n.at), style: const TextStyle(fontSize: 11, color: kMuted)),
          ]),
          isThreeLine: true,
        );
      },
    );
  }

  IconData _iconFor(String title) {
    final t = title.toLowerCase();
    if (t.contains('terlambat') || t.contains('ditolak')) return Icons.error_outline;
    if (t.contains('jatuh tempo') || t.contains('pengingat')) return Icons.alarm;
    if (t.contains('persetujuan') || t.contains('pengajuan') || t.contains('reimburse')) return Icons.how_to_vote_outlined;
    if (t.contains('verifikasi') || t.contains('pembayaran')) return Icons.payments_outlined;
    return Icons.notifications_outlined;
  }
}

/// Linimasa log audit. Dipakai juga di halaman detail kas dengan [fundId].
class AuditList extends StatelessWidget {
  final String? fundId;
  const AuditList({super.key, this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = s.visibleLogs(fundId: fundId);
    if (list.isEmpty) return const EmptyState(icon: Icons.history, text: 'Belum ada aktivitas.');
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final l = list[i];
        final fund = s.fundById(l.fundId!);
        return ListTile(
          dense: true,
          leading: Avatar(s.userName(l.userId), radius: 16, color: l.userId == AppState.systemUser ? kMuted : null),
          title: Text.rich(TextSpan(children: [
            TextSpan(text: s.userName(l.userId), style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: ' · ${l.action}'),
          ])),
          subtitle: Text('${l.detail}\n${fundId == null && fund != null ? '${fund.name} · ' : ''}${fmtDateTime(l.at)}'),
          isThreeLine: true,
        );
      },
    );
  }
}

String roleSummary(AppState s, Fund f) => s.myRole(f.id)?.label ?? '-';
