const _months = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
];
const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

/// Format angka menjadi rupiah: 1500000 -> "Rp1.500.000".
String rp(int value) {
  final neg = value < 0;
  final digits = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return '${neg ? '-' : ''}Rp$buf';
}

/// Parse input "15.000" / "15000" menjadi int.
int parseRp(String text) {
  final clean = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (clean.isEmpty) return 0;
  return int.tryParse(clean) ?? 0;
}

String monthName(int month) => _months[month - 1];

String monthShort(int month) => _monthsShort[month - 1];

/// "17–23 Des" atau "29 Des–4 Jan".
String dayRange(DateTime a, DateTime b) =>
    a.month == b.month ? '${a.day}–${b.day} ${monthShort(b.month)}' : '${a.day} ${monthShort(a.month)}–${b.day} ${monthShort(b.month)}';

String fmtDate(DateTime d) => '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';

String fmtDateLong(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String fmtDateTime(DateTime d) {
  final h = d.hour.toString().padLeft(2, '0');
  final m = d.minute.toString().padLeft(2, '0');
  return '${fmtDate(d)}, $h:$m';
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String relativeDay(DateTime d) {
  final today = dateOnly(DateTime.now());
  final diff = dateOnly(d).difference(today).inDays;
  if (diff == 0) return 'Hari ini';
  if (diff == 1) return 'Besok';
  if (diff == -1) return 'Kemarin';
  if (diff > 1 && diff < 7) return '$diff hari lagi';
  if (diff < -1 && diff > -30) return '${-diff} hari lalu';
  return fmtDate(d);
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}
