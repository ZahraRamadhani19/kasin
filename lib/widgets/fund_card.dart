import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/templates.dart';
import '../models/models.dart';
import '../screens/fund_detail_screen.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'common.dart';

class FundCard extends StatelessWidget {
  final Fund fund;
  final bool compact;
  const FundCard({super.key, required this.fund, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final color = Color(fund.color);
    final role = s.myRole(fund.id) ?? Role.member;
    final tpl = templateOf(fund.template);
    final me = s.myMembership(fund.id);
    final myOpen = me == null ? 0 : s.openBillsOfMember(me.id).length;
    final todo = s.canManage(fund.id) ? s.pendingPayments(fund.id).length : 0;
    final decide = s.decisionCount(fund.id);
    final target = s.targetInfo(fund.id);

    return Panel(
      padding: EdgeInsets.zero,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FundDetailScreen(fundId: fund.id))),
      child: Container(
        width: compact ? 240 : null,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 18, backgroundColor: fade(color, 0.12), child: Icon(tpl.icon, color: color, size: 20)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(fund.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text(fund.mode.label, style: const TextStyle(color: kMuted, fontSize: 12)),
              ]),
            ),
            RolePill(role),
          ]),
          const SizedBox(height: 14),
          const Text('Saldo', style: TextStyle(color: kMuted, fontSize: 12)),
          Text(rp(s.balance(fund.id)), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          if (target != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: target.progress, minHeight: 6, color: color, backgroundColor: Colors.grey.shade200),
            ),
            const SizedBox(height: 4),
            Text('${(target.progress * 100).round()}% dari ${rp(target.target)}', style: const TextStyle(color: kMuted, fontSize: 12)),
          ],
          if (myOpen > 0 || todo > 0 || decide > 0) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (myOpen > 0) Pill('$myOpen tagihanmu', color: kBad, icon: Icons.receipt_outlined),
              if (todo > 0) Pill('$todo perlu verifikasi', color: kWarn, icon: Icons.fact_check_outlined),
              if (decide > 0) Pill('$decide perlu persetujuan', color: const Color(0xFF2563EB), icon: Icons.how_to_vote_outlined),
            ]),
          ],
        ]),
      ),
    );
  }
}
