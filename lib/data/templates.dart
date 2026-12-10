import 'package:flutter/material.dart';

import '../models/models.dart';

class FundTemplate {
  final String key;
  final String label;
  final IconData icon;
  final FundMode mode;
  final Freq freq;
  final int amount;
  final int color;
  final List<String> categories;

  const FundTemplate({
    required this.key,
    required this.label,
    required this.icon,
    required this.mode,
    required this.freq,
    required this.amount,
    required this.color,
    required this.categories,
  });
}

const fundTemplates = <FundTemplate>[
  FundTemplate(
    key: 'kelas',
    label: 'Kelas / Kampus',
    icon: Icons.school_outlined,
    mode: FundMode.rutin,
    freq: Freq.weekly,
    amount: 10000,
    color: 0xFF0F766E,
    categories: ['Konsumsi', 'Perlengkapan', 'Fotokopi', 'Kegiatan', 'Lainnya'],
  ),
  FundTemplate(
    key: 'organisasi',
    label: 'Organisasi',
    icon: Icons.groups_2_outlined,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 20000,
    color: 0xFF2563EB,
    categories: ['Acara', 'Konsumsi', 'Perlengkapan', 'Transportasi', 'Publikasi', 'Lainnya'],
  ),
  FundTemplate(
    key: 'keluarga',
    label: 'Keluarga',
    icon: Icons.family_restroom_outlined,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 100000,
    color: 0xFFDB2777,
    categories: ['Kebutuhan rumah', 'Acara keluarga', 'Kesehatan', 'Sosial', 'Lainnya'],
  ),
  FundTemplate(
    key: 'liburan',
    label: 'Liburan',
    icon: Icons.beach_access_outlined,
    mode: FundMode.target,
    freq: Freq.weekly,
    amount: 50000,
    color: 0xFFEA580C,
    categories: ['Transportasi', 'Penginapan', 'Tiket', 'Konsumsi', 'Lainnya'],
  ),
  FundTemplate(
    key: 'komunitas',
    label: 'Komunitas',
    icon: Icons.diversity_3_outlined,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 25000,
    color: 0xFF7C3AED,
    categories: ['Kegiatan', 'Dana sosial', 'Konsumsi', 'Perlengkapan', 'Lainnya'],
  ),
  FundTemplate(
    key: 'patungan',
    label: 'Patungan',
    icon: Icons.handshake_outlined,
    mode: FundMode.patungan,
    freq: Freq.once,
    amount: 50000,
    color: 0xFF65A30D,
    categories: ['Pembelian', 'Sewa', 'Konsumsi', 'Lainnya'],
  ),
  FundTemplate(
    key: 'pribadi',
    label: 'Pribadi',
    icon: Icons.person_outline,
    mode: FundMode.bebas,
    freq: Freq.monthly,
    amount: 0,
    color: 0xFF475569,
    categories: ['Makan', 'Transportasi', 'Belanja', 'Tagihan', 'Hiburan', 'Gaji / uang saku', 'Lainnya'],
  ),
];

FundTemplate templateOf(String key) =>
    fundTemplates.firstWhere((t) => t.key == key, orElse: () => fundTemplates.first);
