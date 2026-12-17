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
  final String hint;

  const FundTemplate({
    required this.key,
    required this.label,
    required this.icon,
    required this.mode,
    required this.freq,
    required this.amount,
    required this.color,
    required this.categories,
    this.hint = '',
  });
}

const fundTemplates = <FundTemplate>[
  FundTemplate(
    key: 'kelas',
    hint: 'Iuran mingguan kelas',
    label: 'Kelas / Kampus',
    icon: Icons.school_outlined,
    mode: FundMode.rutin,
    freq: Freq.weekly,
    amount: 10000,
    color: 0xFFD61F69,
    categories: ['Konsumsi', 'Perlengkapan', 'Fotokopi', 'Kegiatan', 'Lainnya'],
  ),
  FundTemplate(
    key: 'organisasi',
    hint: 'Iuran anggota & acara',
    label: 'Organisasi',
    icon: Icons.groups_2_outlined,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 20000,
    color: 0xFF6D28D9,
    categories: ['Acara', 'Konsumsi', 'Perlengkapan', 'Transportasi', 'Publikasi', 'Lainnya'],
  ),
  FundTemplate(
    key: 'keluarga',
    hint: 'Dana bersama keluarga',
    label: 'Keluarga',
    icon: Icons.family_restroom_outlined,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 100000,
    color: 0xFF0284C7,
    categories: ['Kebutuhan rumah', 'Acara keluarga', 'Kesehatan', 'Sosial', 'Lainnya'],
  ),
  FundTemplate(
    key: 'liburan',
    hint: 'Nabung bareng buat trip',
    label: 'Liburan',
    icon: Icons.beach_access_outlined,
    mode: FundMode.target,
    freq: Freq.weekly,
    amount: 50000,
    color: 0xFFF97316,
    categories: ['Transportasi', 'Penginapan', 'Tiket', 'Konsumsi', 'Lainnya'],
  ),
  FundTemplate(
    key: 'komunitas',
    hint: 'Kas kegiatan komunitas',
    label: 'Komunitas',
    icon: Icons.diversity_3_outlined,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 25000,
    color: 0xFF059669,
    categories: ['Kegiatan', 'Dana sosial', 'Konsumsi', 'Perlengkapan', 'Lainnya'],
  ),
  FundTemplate(
    key: 'patungan',
    hint: 'Bayar sekali, bagi rata',
    label: 'Patungan',
    icon: Icons.handshake_outlined,
    mode: FundMode.patungan,
    freq: Freq.once,
    amount: 50000,
    color: 0xFFD97706,
    categories: ['Pembelian', 'Sewa', 'Konsumsi', 'Lainnya'],
  ),
  FundTemplate(
    key: 'pribadi',
    hint: 'Catat uangmu sendiri',
    label: 'Pribadi',
    icon: Icons.person_outline,
    mode: FundMode.bebas,
    freq: Freq.monthly,
    amount: 0,
    color: 0xFF334155,
    categories: ['Makan', 'Transportasi', 'Belanja', 'Tagihan', 'Hiburan', 'Gaji / uang saku', 'Lainnya'],
  ),
  FundTemplate(
    key: 'arisan',
    hint: 'Kocok tiap bulan, adil',
    label: 'Arisan',
    icon: Icons.autorenew_rounded,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 100000,
    color: 0xFFDB2777,
    categories: ['Pemenang arisan', 'Konsumsi', 'Lainnya'],
  ),
  FundTemplate(
    key: 'kos',
    hint: 'Listrik, air, wifi bareng',
    label: 'Kos / Kontrakan',
    icon: Icons.house_outlined,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 50000,
    color: 0xFF4F46E5,
    categories: ['Listrik', 'Air', 'Wifi', 'Kebersihan', 'Perbaikan', 'Lainnya'],
  ),
  FundTemplate(
    key: 'rt',
    hint: 'Kas warga & keamanan',
    label: 'RT / RW',
    icon: Icons.holiday_village_outlined,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 20000,
    color: 0xFF0F766E,
    categories: ['Keamanan', 'Kebersihan', 'Acara warga', 'Sosial', 'Perbaikan', 'Lainnya'],
  ),
  FundTemplate(
    key: 'kantor',
    hint: 'Kas divisi & ulang tahun',
    label: 'Kantor / Tim',
    icon: Icons.work_outline_rounded,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 25000,
    color: 0xFF2563EB,
    categories: ['Ulang tahun', 'Konsumsi', 'Acara tim', 'Sosial', 'Lainnya'],
  ),
  FundTemplate(
    key: 'acara',
    hint: 'Kepanitiaan & event',
    label: 'Acara / Event',
    icon: Icons.celebration_outlined,
    mode: FundMode.target,
    freq: Freq.weekly,
    amount: 25000,
    color: 0xFFE11D48,
    categories: ['Sewa tempat', 'Dekorasi', 'Konsumsi', 'Hadiah', 'Publikasi', 'Lainnya'],
  ),
  FundTemplate(
    key: 'ibadah',
    hint: 'Infaq, sedekah, sosial',
    label: 'Ibadah / Sosial',
    icon: Icons.volunteer_activism_outlined,
    mode: FundMode.bebas,
    freq: Freq.weekly,
    amount: 0,
    color: 0xFF16A34A,
    categories: ['Santunan', 'Kegiatan', 'Perlengkapan', 'Lainnya'],
  ),
  FundTemplate(
    key: 'olahraga',
    hint: 'Sewa lapangan & jersey',
    label: 'Olahraga / Hobi',
    icon: Icons.sports_soccer_outlined,
    mode: FundMode.rutin,
    freq: Freq.weekly,
    amount: 15000,
    color: 0xFF0891B2,
    categories: ['Sewa lapangan', 'Peralatan', 'Jersey', 'Konsumsi', 'Lainnya'],
  ),
  FundTemplate(
    key: 'tabungan',
    hint: 'Nabung buat tujuan bersama',
    label: 'Tabungan Bersama',
    icon: Icons.savings_outlined,
    mode: FundMode.target,
    freq: Freq.monthly,
    amount: 100000,
    color: 0xFFCA8A04,
    categories: ['Pembelian', 'Lainnya'],
  ),
  FundTemplate(
    key: 'usaha',
    hint: 'Modal & untung bareng',
    label: 'Usaha Bersama',
    icon: Icons.storefront_outlined,
    mode: FundMode.bebas,
    freq: Freq.monthly,
    amount: 0,
    color: 0xFF7C3AED,
    categories: ['Modal', 'Bahan baku', 'Operasional', 'Penjualan', 'Bagi hasil', 'Lainnya'],
  ),
  FundTemplate(
    key: 'lainnya',
    hint: 'Bikin jenis kasmu sendiri',
    label: 'Lainnya',
    icon: Icons.add_circle_outline_rounded,
    mode: FundMode.rutin,
    freq: Freq.monthly,
    amount: 10000,
    color: 0xFF8B5CF6,
    categories: ['Operasional', 'Konsumsi', 'Perlengkapan', 'Kegiatan', 'Lainnya'],
  ),
];

/// Pilihan ikon untuk jenis kas "Lainnya".
const customFundIcons = <IconData>[
  Icons.star_rounded,
  Icons.favorite_rounded,
  Icons.music_note_rounded,
  Icons.pets_rounded,
  Icons.restaurant_rounded,
  Icons.directions_car_rounded,
  Icons.menu_book_rounded,
  Icons.sports_esports_rounded,
  Icons.park_rounded,
  Icons.card_giftcard_rounded,
  Icons.local_hospital_rounded,
  Icons.rocket_launch_rounded,
];

IconData fundIcon(Fund f) =>
    f.template == 'lainnya' && f.iconIndex >= 0 && f.iconIndex < customFundIcons.length ? customFundIcons[f.iconIndex] : templateOf(f.template).icon;

String fundTypeLabel(Fund f) => f.template == 'lainnya' && f.typeLabel.isNotEmpty ? f.typeLabel : templateOf(f.template).label;

FundTemplate templateOf(String key) =>
    fundTemplates.firstWhere((t) => t.key == key, orElse: () => fundTemplates.first);
