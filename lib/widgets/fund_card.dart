import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/templates.dart';
import '../models/models.dart';
import '../screens/fund_detail_screen.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import 'common.dart';
import 'motion.dart';

/// Kartu kas berwarna. [compact] untuk daftar yang bisa digeser di beranda.
class FundCard extends StatelessWidget {
  final Fund fund;
  final bool compact;
  const FundCard({super.key, required this.fund, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final color = Color(fund.color);
    final role = s.myRole(fund.id) ?? Role.member;
    final tplIcon = fundIcon(fund);
    final me = s.myMembership(fund.id);
    final myOpen = me == null ? 0 : s.openBillsOfMember(me.id).length;
    final todo = s.canManage(fund.id) ? s.pendingPayments(fund.id).length : 0;
    final decide = s.decisionCount(fund.id);
    final target = s.targetInfo(fund.id);
    final streak = me == null || fund.mode == FundMode.bebas ? null : s.statsOf(me.id).streak;
    const white = Colors.white;

    Widget tag(String text, IconData icon) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: Colors.white.withAlpha(46), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: white),
            const SizedBox(width: 4),
            Text(text, style: const TextStyle(color: white, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        );

    return PressScale(
      child: GestureDetector(
      onTap: () => Navigator.push(context, pageRoute((_) => FundDetailScreen(fundId: fund.id))),
      child: Container(
        width: compact ? min(210.0, Screen.width(context) * 0.58) : double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color, shiftHue(color, 30, lighten: 0.05)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: fade(color, 0.3), blurRadius: 18, offset: const Offset(0, 10), spreadRadius: -8)],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned(
            right: -30,
            bottom: -46,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withAlpha(36), width: 20)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: Colors.white.withAlpha(51), borderRadius: BorderRadius.circular(12)),
                  child: Icon(tplIcon, color: white, size: 19),
                ),
                const Spacer(),
                if (streak != null && streak > 0) ...[tag('$streak', Icons.local_fire_department_rounded), const SizedBox(width: 6)],
                tag(role.label, Icons.person_rounded),
              ]),
              const SizedBox(height: 14),
              Text(fund.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: white, fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 2),
              Text(rp(s.balance(fund.id)), style: const TextStyle(color: white, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
              if (target != null) ...[
                const SizedBox(height: 10),
                ProgressBar(value: target.progress, color: white, background: Colors.white.withAlpha(64), height: 6),
                const SizedBox(height: 4),
                Text('${(target.progress * 100).round()}% dari ${rp(target.target)}',
                    style: const TextStyle(color: white, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ] else ...[
                const SizedBox(height: 2),
                Text('${fund.mode.label} · ${s.membersOf(fund.id).length} anggota',
                    style: TextStyle(color: Colors.white.withAlpha(220), fontSize: 11.5, fontWeight: FontWeight.w500)),
              ],
              if (!compact && (myOpen > 0 || todo > 0 || decide > 0)) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if (myOpen > 0) tag('$myOpen tagihanmu', Icons.receipt_rounded),
                  if (todo > 0) tag('$todo perlu verifikasi', Icons.fact_check_rounded),
                  if (decide > 0) tag('$decide perlu persetujuan', Icons.how_to_vote_rounded),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    ),
    );
  }
}
