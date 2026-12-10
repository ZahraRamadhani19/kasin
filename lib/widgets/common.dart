import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';

void showResult(BuildContext context, OpResult r) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(r.message),
      backgroundColor: r.ok ? null : kBad,
      behavior: SnackBarBehavior.floating,
    ));
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}

Future<bool> confirm(BuildContext context, {required String title, required String message, String ok = 'Ya', bool danger = false}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: kBad) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return res ?? false;
}

Future<String?> askText(BuildContext context, {required String title, String hint = '', String ok = 'Kirim', String initial = '', bool mustFill = true}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLines: 3,
        minLines: 1,
        decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        FilledButton(
          onPressed: () {
            if (mustFill && ctrl.text.trim().isEmpty) return;
            Navigator.pop(ctx, ctrl.text.trim());
          },
          child: Text(ok),
        ),
      ],
    ),
  );
}

Future<String?> pickProof(BuildContext context, {bool camera = false}) async {
  try {
    final file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 75,
    );
    return file?.path;
  } catch (e) {
    if (context.mounted) toast(context, 'Tidak bisa membuka galeri: $e');
    return null;
  }
}

Future<void> openWhatsApp(BuildContext context, String text) async {
  final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) toast(context, 'WhatsApp tidak terbuka. Pesan disalin ke clipboard.');
  }
}

Future<void> copyText(BuildContext context, String text, String message) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) toast(context, message);
}

class MoneyField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? helper;
  final ValueChanged<String>? onChanged;
  const MoneyField({super.key, required this.controller, required this.label, this.helper, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        prefixText: 'Rp ',
        border: const OutlineInputBorder(),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, {super.key, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: fade(color, 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class BillPill extends StatelessWidget {
  final BillStatus status;
  const BillPill(this.status, {super.key});
  @override
  Widget build(BuildContext context) => Pill(status.label, color: billColor(status));
}

class RolePill extends StatelessWidget {
  final Role role;
  const RolePill(this.role, {super.key});
  @override
  Widget build(BuildContext context) => Pill(role.label, color: roleColor(role));
}

class Avatar extends StatelessWidget {
  final String name;
  final Color? color;
  final double radius;
  const Avatar(this.name, {super.key, this.color, this.radius = 18});

  @override
  Widget build(BuildContext context) {
    final c = color ?? kPrimary;
    return CircleAvatar(
      radius: radius,
      backgroundColor: fade(c, 0.15),
      child: Text(initials(name), style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: radius * 0.75)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(children: [
        Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 48, color: Colors.grey.shade400),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
        if (action != null) ...[const SizedBox(height: 16), action!],
      ]),
    );
  }
}

/// Foto bukti. Data demo tidak punya file, jadi ditampilkan sebagai placeholder.
class ProofThumb extends StatelessWidget {
  final String? path;
  final double size;
  const ProofThumb(this.path, {super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final p = path;
    final exists = p != null && File(p).existsSync();
    final box = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: size,
        height: size,
        color: Colors.grey.shade200,
        child: exists
            ? Image.file(File(p!), fit: BoxFit.cover)
            : Icon(p == null ? Icons.receipt_long_outlined : Icons.image_not_supported_outlined, color: Colors.grey.shade500),
      ),
    );
    if (!exists) return box;
    return GestureDetector(
      onTap: () => showDialog(
        context: context,
        builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: InteractiveViewer(child: Image.file(File(p!))),
        ),
      ),
      child: box,
    );
  }
}

class ProofPicker extends StatelessWidget {
  final String? path;
  final ValueChanged<String?> onChanged;
  final String label;
  const ProofPicker({super.key, required this.path, required this.onChanged, this.label = 'Bukti'});

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(12),
      color: Colors.grey.shade100,
      child: Row(children: [
        ProofThumb(path, size: 56),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(path == null ? 'Belum ada foto' : 'Foto terlampir', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          ]),
        ),
        IconButton(
          tooltip: 'Kamera',
          icon: const Icon(Icons.photo_camera_outlined),
          onPressed: () async {
            final p = await pickProof(context, camera: true);
            if (p != null) onChanged(p);
          },
        ),
        IconButton(
          tooltip: 'Galeri',
          icon: const Icon(Icons.photo_library_outlined),
          onPressed: () async {
            final p = await pickProof(context);
            if (p != null) onChanged(p);
          },
        ),
        if (path != null)
          IconButton(tooltip: 'Hapus', icon: const Icon(Icons.close), onPressed: () => onChanged(null)),
      ]),
    );
  }
}

class StatBox extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final IconData? icon;
  const StatBox({super.key, required this.label, required this.value, this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) ...[Icon(icon, size: 16, color: color ?? kMuted), const SizedBox(width: 6)],
          Expanded(child: Text(label, style: const TextStyle(color: kMuted, fontSize: 12))),
        ]),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
    );
  }
}

/// Grafik garis sederhana tanpa paket tambahan.
class LineChart extends StatelessWidget {
  final List<int> values;
  final Color color;
  final double height;
  const LineChart({super.key, required this.values, required this.color, this.height = 120});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _LinePainter(values, color)),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<int> values;
  final Color color;
  _LinePainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final minV = values.reduce((a, b) => a < b ? a : b);
    final lo = minV < 0 ? minV.toDouble() : 0.0;
    final range = (maxV - lo) == 0 ? 1.0 : (maxV - lo).toDouble();
    final dx = values.length == 1 ? 0.0 : size.width / (values.length - 1);
    Offset pt(int i) => Offset(i * dx, size.height - 8 - (values[i] - lo) / range * (size.height - 16));

    final grid = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1;
    for (var g = 0; g < 3; g++) {
      final y = 8 + g * (size.height - 16) / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    final fill = Path.from(path)
      ..lineTo(pt(values.length - 1).dx, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = fade(color, 0.12));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = color;
    canvas.drawCircle(pt(values.length - 1), 4, dot);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.values != values || old.color != color;
}

class CategoryBars extends StatelessWidget {
  final Map<String, int> data;
  final Color color;
  const CategoryBars({super.key, required this.data, required this.color});

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('Belum ada data pada periode ini.', style: TextStyle(color: kMuted)),
      );
    }
    final entries = data.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxV = entries.first.value;
    final total = entries.fold(0, (s, e) => s + e.value);
    return Column(
      children: [
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w500))),
                Text('${rp(e.value)} · ${(e.value / total * 100).round()}%', style: const TextStyle(color: kMuted, fontSize: 12)),
              ]),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: maxV == 0 ? 0 : e.value / maxV,
                  minHeight: 8,
                  color: color,
                  backgroundColor: Colors.grey.shade200,
                ),
              ),
            ]),
          ),
      ],
    );
  }
}

Widget chipsWrap(List<Widget> children) => Wrap(spacing: 8, runSpacing: 8, children: children);
