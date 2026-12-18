import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/motion.dart';

/// Daftar orang yang minta bergabung lewat kode undangan. Pemilik menerima / menolak.
class JoinRequestsScreen extends StatelessWidget {
  final String fundId;
  const JoinRequestsScreen({super.key, required this.fundId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.pal;
    final fund = s.fundById(fundId);
    final list = fund == null ? const <Membership>[] : s.pendingJoins(fundId);
    final owner = s.isOwner(fundId);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('Permintaan bergabung', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Backdrop(
        child: fund == null
            ? const EmptyState(icon: Icons.lock_outline_rounded, text: 'Kas ini tidak tersedia.')
            : list.isEmpty
                ? const EmptyState(icon: Icons.how_to_reg_rounded, text: 'Tidak ada permintaan bergabung. Semua sudah diproses 👍')
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    children: [
                      Text(
                        owner
                            ? 'Orang-orang ini memasukkan kode undangan ${fund.name}. Terima kalau kamu kenal, tolak kalau tidak.'
                            : 'Hanya pemilik kas yang bisa menerima atau menolak anggota baru.',
                        style: TextStyle(color: p.muted, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      for (final (i, m) in list.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: FadeSlideIn(
                            index: i,
                            child: Panel(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Row(children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: p.tint(p.primary),
                                    child: Text(m.displayName.isEmpty ? '?' : m.displayName[0].toUpperCase(),
                                        style: TextStyle(color: p.primaryText, fontWeight: FontWeight.w900)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(m.displayName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                                      Text(
                                        '${m.userId == null ? '' : '${s.userById(m.userId!)?.email ?? ''} · '}minta ${fmtDateTime(m.joinedAt)}',
                                        style: TextStyle(color: p.muted, fontSize: 12),
                                      ),
                                    ]),
                                  ),
                                ]),
                                if (owner) ...[
                                  const SizedBox(height: 12),
                                  Row(children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(foregroundColor: kBad),
                                        icon: const Icon(Icons.close_rounded),
                                        label: const Text('Tolak'),
                                        onPressed: () async {
                                          final ok = await confirm(context,
                                              title: 'Tolak ${m.displayName}?',
                                              message: 'Dia tidak bisa membuka kas ini. Kalau salah tolak, dia bisa memasukkan kode lagi.',
                                              ok: 'Tolak',
                                              danger: true);
                                          if (ok && context.mounted) showResult(context, s.decideJoin(m.id, false));
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(backgroundColor: kGood),
                                        icon: const Icon(Icons.check_rounded),
                                        label: const Text('Terima'),
                                        onPressed: () => showResult(context, s.decideJoin(m.id, true)),
                                      ),
                                    ),
                                  ]),
                                ],
                              ]),
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }
}
