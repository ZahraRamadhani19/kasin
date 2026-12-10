import 'package:flutter/material.dart';

import 'models/models.dart';

const kPrimary = Color(0xFF0F766E);
const kBackground = Color(0xFFF4F7F6);
const kGood = Color(0xFF16A34A);
const kWarn = Color(0xFFD97706);
const kBad = Color(0xFFDC2626);
const kMuted = Color(0xFF64748B);

const fundPalette = <int>[0xFF0F766E, 0xFF2563EB, 0xFF7C3AED, 0xFFDB2777, 0xFFEA580C, 0xFF65A30D, 0xFF475569];

Color fade(Color c, double opacity) => c.withAlpha((opacity * 255).round());

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kPrimary, primary: kPrimary);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBackground,
  );
}

Color billColor(BillStatus s) => switch (s) {
      BillStatus.paid => kGood,
      BillStatus.pending => kWarn,
      BillStatus.overdue => kBad,
      BillStatus.unpaid => kMuted,
      BillStatus.waived => const Color(0xFF94A3B8),
    };

Color reqColor(ReqStatus s) => switch (s) {
      ReqStatus.pending => kWarn,
      ReqStatus.approved => kGood,
      ReqStatus.rejected => kBad,
      ReqStatus.expired => kMuted,
    };

Color roleColor(Role r) => switch (r) {
      Role.owner => const Color(0xFF7C3AED),
      Role.treasurer => kPrimary,
      Role.approver => const Color(0xFF2563EB),
      Role.member => kMuted,
    };
