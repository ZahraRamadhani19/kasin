import 'dart:math';

import 'package:flutter/material.dart';

import '../state/app_state.dart';

class BadgeInfo {
  final String id;
  final String title;
  final String desc;
  final IconData icon;
  final Color color;
  final int value;
  final int target;

  const BadgeInfo({
    required this.id,
    required this.title,
    required this.desc,
    required this.icon,
    required this.color,
    required this.value,
    required this.target,
  });

  bool get earned => value >= target;
  double get progress => target == 0 ? 1.0 : min(1.0, value / target);
}

List<BadgeInfo> badgesFor(MemberStats s) => [
      BadgeInfo(
        id: 'first',
        title: 'Langkah Pertama',
        desc: 'Bayar kas untuk pertama kali',
        icon: Icons.flag_rounded,
        color: const Color(0xFF0284C7),
        value: s.paidCount,
        target: 1,
      ),
      BadgeInfo(
        id: 'streak3',
        title: 'Anti Telat',
        desc: '3 kali berturut-turut bayar tepat waktu',
        icon: Icons.local_fire_department_rounded,
        color: const Color(0xFFF97316),
        value: s.best,
        target: 3,
      ),
      BadgeInfo(
        id: 'clean',
        title: 'Bebas Tunggakan',
        desc: 'Minimal 4 kali bayar dan tidak ada tunggakan',
        icon: Icons.verified_user_rounded,
        color: const Color(0xFFD61F69),
        value: s.overdue == 0 ? s.paidCount : 0,
        target: 4,
      ),
      BadgeInfo(
        id: 'prepaid',
        title: 'Bayar di Muka',
        desc: 'Bayar sebelum jatuh tempo (3 hari atau lebih)',
        icon: Icons.fast_forward_rounded,
        color: const Color(0xFF6D28D9),
        value: s.prepaid,
        target: 1,
      ),
      BadgeInfo(
        id: 'sultan',
        title: 'Sultan Kas',
        desc: 'Lunasi 3 periode atau lebih sekaligus',
        icon: Icons.diamond_rounded,
        color: const Color(0xFFD97706),
        value: s.maxBatch,
        target: 3,
      ),
      BadgeInfo(
        id: 'ontime10',
        title: 'Tepat Waktu 10x',
        desc: '10 pembayaran tepat waktu',
        icon: Icons.workspace_premium_rounded,
        color: const Color(0xFF059669),
        value: s.onTime,
        target: 10,
      ),
      BadgeInfo(
        id: 'legend',
        title: 'Legenda Kas',
        desc: '24 pembayaran tepat waktu',
        icon: Icons.emoji_events_rounded,
        color: const Color(0xFFB45309),
        value: s.onTime,
        target: 24,
      ),
    ];

/// Lencana yang baru terbuka di antara dua keadaan.
List<BadgeInfo> newlyEarned(MemberStats before, MemberStats after) {
  final old = {for (final b in badgesFor(before)) if (b.earned) b.id};
  return badgesFor(after).where((b) => b.earned && !old.contains(b.id)).toList();
}
