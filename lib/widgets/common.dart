import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/badges.dart';
import '../models/models.dart';
import '../services/cloud.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'motion.dart';

// ================================================================ feedback

void showResult(BuildContext context, OpResult r) =>
    _overlayToast(context, r.message, r.ok ? const Color(0xFF2A0A1E) : kBad, r.ok ? Icons.check_circle_rounded : Icons.error_rounded);

void toast(BuildContext context, String message) => _overlayToast(context, message, const Color(0xFF2A0A1E), Icons.info_rounded);

OverlayEntry? _toastEntry;

/// Pesan melayang di lapisan paling atas, jadi tidak pernah tertutup lembar bawah / dialog.
void _overlayToast(BuildContext context, String message, Color bg, IconData icon) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _toastEntry?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => Positioned(
      left: 16,
      right: 16,
      bottom: 24 + MediaQuery.viewInsetsOf(ctx).bottom,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Opacity(
                opacity: v.clamp(0.0, 1.0),
                child: Transform.translate(offset: Offset(0, 30 * (1 - v)), child: child),
              ),
              child: Material(
                color: bg,
                elevation: 10,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (_toastEntry == entry) {
                      entry.remove();
                      _toastEntry = null;
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(children: [
                      Icon(icon, color: Colors.white, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(message, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  _toastEntry = entry;
  overlay.insert(entry);
  Future.delayed(const Duration(milliseconds: 3200), () {
    if (_toastEntry == entry) {
      entry.remove();
      _toastEntry = null;
    }
  });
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
          style: danger ? FilledButton.styleFrom(backgroundColor: kBad, foregroundColor: Colors.white) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return res ?? false;
}

Future<String?> askText(BuildContext context,
    {required String title, String hint = '', String ok = 'Kirim', String initial = '', bool mustFill = true, TextInputType? keyboard}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: keyboard,
        maxLines: keyboard == null ? 3 : 1,
        minLines: 1,
        decoration: fieldDeco(ctx, '', hint: hint),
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

// ================================================================ external

Future<String?> pickProof(BuildContext context, {bool camera = false}) async {
  try {
    final file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: Cloud.enabled ? 1100 : 1600,
      imageQuality: Cloud.enabled ? 60 : 75,
    );
    if (file == null) return null;
    if (Cloud.enabled && Cloud.instance.uid != null) {
      // database online: unggah foto supaya bisa dilihat dari HP lain
      if (context.mounted) toast(context, 'Mengunggah foto...');
      final bytes = await file.readAsBytes();
      final ext = file.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
      final url = await Cloud.instance.uploadProof(bytes, ext);
      if (url == null && context.mounted) toast(context, 'Foto gagal diunggah.');
      return url;
    }
    return file.path;
  } catch (e) {
    if (context.mounted) toast(context, 'Foto gagal diproses: $e');
    return null;
  }
}

/// Buka WhatsApp. Dengan [phone] (format 62xxx) langsung ke chat orang itu.
Future<void> openWhatsApp(BuildContext context, String text, {String? phone}) async {
  final uri = Uri.parse('https://wa.me/${phone ?? ''}?text=${Uri.encodeComponent(text)}');
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) toast(context, 'WhatsApp tidak terbuka. Pesan disalin ke clipboard.');
  }
}

Future<void> copyText(BuildContext context, String text, String message) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) toast(context, message);
}

// ================================================================ inputs

InputDecoration fieldDeco(BuildContext context, String label,
    {String? hint, String? helper, Widget? prefixIcon, String? prefixText, Widget? suffixIcon}) {
  final p = context.pal;
  OutlineInputBorder border(Color c, [double w = 1.5]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    labelText: label.isEmpty ? null : label,
    hintText: hint,
    helperText: helper,
    helperMaxLines: 2,
    prefixIcon: prefixIcon,
    prefixText: prefixText,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: p.surface,
    labelStyle: TextStyle(color: p.muted),
    hintStyle: TextStyle(color: p.muted),
    helperStyle: TextStyle(color: p.muted),
    border: border(p.line),
    enabledBorder: border(p.line),
    focusedBorder: border(p.primary, 2),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
  );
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
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
      decoration: fieldDeco(context, label, helper: helper, prefixText: 'Rp '),
    );
  }
}

// ================================================================ atoms

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, {super.key, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: context.pal.tint(color), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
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
    final c = color ?? context.pal.primary;
    return CircleAvatar(
      radius: radius,
      backgroundColor: context.pal.tint(c),
      child: Text(initials(name), style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: radius * 0.72)),
    );
  }
}

/// Kotak ikon berwarna lembut, dipakai di banyak tempat.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconTile(this.icon, {super.key, required this.color, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: context.pal.tint(color), borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, color: color, size: size * 0.5),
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
      padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
      child: Row(children: [
        Expanded(child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

class PageTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const PageTitle(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: TextStyle(color: context.pal.muted, fontSize: 13.5)),
          ],
        ]),
      ),
      if (trailing != null) trailing!,
    ]);
  }
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final bool border;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color, this.border = true});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final panel = Material(
      color: color ?? p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: border ? BorderSide(color: p.line) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
    return onTap == null ? panel : PressScale(child: panel);
  }
}

/// Kartu besar bergradasi dengan dekorasi yang bergerak pelan.
class HeroCard extends StatefulWidget {
  final Color color;
  final Widget child;
  final EdgeInsetsGeometry padding;
  const HeroCard({super.key, required this.color, required this.child, this.padding = const EdgeInsets.all(20)});

  @override
  State<HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<HeroCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final c2 = shiftHue(c, 32, lighten: 0.04);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [BoxShadow(color: fade(c, 0.38), blurRadius: 26, offset: const Offset(0, 14), spreadRadius: -10)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final t = _c.value * 2 * pi;
            return Stack(children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [c, c2],
                      begin: Alignment(-1 + 0.4 * sin(t), -1),
                      end: Alignment(1, 1 + 0.4 * cos(t)),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -50 + 12 * sin(t),
                top: -60 + 10 * cos(t),
                child: Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withAlpha(34), width: 28)),
                ),
              ),
              Positioned(
                left: -36 + 10 * cos(t),
                bottom: -76 + 8 * sin(t),
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withAlpha(18)),
                ),
              ),
              Positioned(
                right: 70 + 14 * cos(t),
                bottom: 18 + 8 * sin(t * 2),
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withAlpha(70)),
                ),
              ),
              // kilau yang menyapu kartu setiap beberapa detik
              Positioned.fill(
                child: IgnorePointer(
                  child: Builder(builder: (context) {
                    final q = (_c.value * 2 % 1) / 0.35;
                    if (q >= 1) return const SizedBox.shrink();
                    return Align(
                      alignment: Alignment(-1.6 + 3.2 * q, 0),
                      child: Transform(
                        transform: Matrix4.skewX(-0.35),
                        child: Container(
                          width: 70,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [Colors.white.withAlpha(0), Colors.white.withAlpha(46), Colors.white.withAlpha(0)]),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              child!,
            ]);
          },
          child: Padding(padding: widget.padding, child: widget.child),
        ),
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
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Bob(
          distance: 7,
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [p.soft, fade(p.primary, 0.22)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: Icon(icon, size: 38, color: p.primaryText),
          ),
        ),
        const SizedBox(height: 14),
        Text(text, textAlign: TextAlign.center, style: TextStyle(color: p.muted, height: 1.4)),
        if (action != null) ...[const SizedBox(height: 16), action!],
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
    final p = context.pal;
    final c = color ?? p.muted;
    final valueText = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(value, maxLines: 1, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
    );
    return Panel(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(builder: (context, box) {
        // Kotak sempit (3 kolom di HP): ikon di atas, angka, lalu label 2 baris
        // dengan tinggi tetap supaya semua kotak sama tinggi dan kata tidak terpotong.
        if (box.maxWidth < 140) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (icon != null) ...[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: fade(c, 0.14), shape: BoxShape.circle),
                child: Icon(icon, size: 16, color: c),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(width: double.infinity, child: valueText),
            const SizedBox(height: 2),
            SizedBox(
              height: 32,
              child: Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.muted, fontSize: 11.5, height: 1.3, fontWeight: FontWeight.w600)),
            ),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            if (icon != null) ...[Icon(icon, size: 16, color: c), const SizedBox(width: 6)],
            Expanded(
              child: Text(label,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ]),
          const SizedBox(height: 6),
          valueText,
        ]);
      }),
    );
  }
}

class ProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final Color? background;
  final double height;
  const ProgressBar({super.key, required this.value, required this.color, this.background, this.height = 8});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: height,
        color: color,
        backgroundColor: background ?? context.pal.line,
      ),
    );
  }
}

// ================================================================ proof images

/// Di browser, image_picker memberi alamat blob, bukan path file.
Widget proofImage(String path, {BoxFit? fit}) {
  if (path.startsWith(Cloud.proofPrefix)) {
    return FutureBuilder<Uint8List?>(
      future: Cloud.instance.proofBytes(path),
      builder: (context, snap) {
        final bytes = snap.data;
        if (bytes == null) {
          return Center(
            child: snap.connectionState == ConnectionState.done
                ? const Icon(Icons.broken_image_outlined)
                : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        return Image.memory(bytes, fit: fit);
      },
    );
  }
  return kIsWeb || path.startsWith('http') ? Image.network(path, fit: fit) : Image.file(File(path), fit: fit);
}

bool proofExists(String? path) =>
    path != null && (kIsWeb || path.startsWith('http') || path.startsWith(Cloud.proofPrefix) || File(path).existsSync());

/// Foto bukti. Data demo tidak punya file, jadi ditampilkan sebagai placeholder.
class ProofThumb extends StatelessWidget {
  final String? path;
  final double size;
  const ProofThumb(this.path, {super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final p = path;
    final exists = proofExists(p);
    final box = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: context.pal.soft,
        child: exists
            ? proofImage(p!, fit: BoxFit.cover)
            : Icon(p == null ? Icons.receipt_long_rounded : Icons.image_not_supported_outlined, color: context.pal.primaryText),
      ),
    );
    if (!exists) return box;
    return GestureDetector(
      onTap: () => showDialog(
        context: context,
        builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: InteractiveViewer(child: proofImage(p!)),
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
    final p = context.pal;
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        ProofThumb(path, size: 56),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(path == null ? 'Belum ada foto' : 'Foto terlampir',
                style: TextStyle(color: path == null ? p.muted : kGood, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
        IconButton(
          tooltip: 'Kamera',
          icon: Icon(Icons.photo_camera_rounded, color: p.primaryText),
          onPressed: () async {
            final r = await pickProof(context, camera: true);
            if (r != null) onChanged(r);
          },
        ),
        IconButton(
          tooltip: 'Galeri',
          icon: Icon(Icons.photo_library_rounded, color: p.primaryText),
          onPressed: () async {
            final r = await pickProof(context);
            if (r != null) onChanged(r);
          },
        ),
        if (path != null) IconButton(tooltip: 'Hapus', icon: const Icon(Icons.close_rounded), onPressed: () => onChanged(null)),
      ]),
    );
  }
}

// ================================================================ charts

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
      child: CustomPaint(painter: _LinePainter(values, color, context.pal.line)),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<int> values;
  final Color color;
  final Color gridColor;
  _LinePainter(this.values, this.color, this.gridColor);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxV = values.reduce(max);
    final minV = values.reduce(min);
    final lo = minV < 0 ? minV.toDouble() : 0.0;
    final range = (maxV - lo) == 0 ? 1.0 : (maxV - lo).toDouble();
    final dx = values.length == 1 ? 0.0 : size.width / (values.length - 1);
    Offset pt(int i) => Offset(i * dx, size.height - 8 - (values[i] - lo) / range * (size.height - 16));

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var g = 0; g < 3; g++) {
      final y = 8 + g * (size.height - 16) / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = pt(i - 1), b = pt(i);
      final mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(path)
      ..lineTo(pt(values.length - 1).dx, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = fade(color, 0.14));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(pt(values.length - 1), 6, Paint()..color = Colors.white);
    canvas.drawCircle(pt(values.length - 1), 4, Paint()..color = color);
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
    final p = context.pal;
    if (data.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('Belum ada data pada periode ini.', style: TextStyle(color: p.muted)),
      );
    }
    final entries = data.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxV = entries.first.value;
    final total = entries.fold(0, (s, e) => s + e.value);
    return Column(children: [
      for (final e in entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600))),
              Text('${rp(e.value)} · ${(e.value / total * 100).round()}%', style: TextStyle(color: p.muted, fontSize: 12)),
            ]),
            const SizedBox(height: 5),
            ProgressBar(value: maxV == 0 ? 0 : e.value / maxV, color: color),
          ]),
        ),
    ]);
  }
}

// ================================================================ gamification

class StreakChip extends StatelessWidget {
  final int streak;
  final bool compact;
  const StreakChip(this.streak, {super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final on = streak > 0;
    const fire = Color(0xFFF97316);
    final c = on ? fire : context.pal.muted;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 10, vertical: compact ? 3 : 5),
      decoration: BoxDecoration(color: context.pal.tint(c), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.local_fire_department_rounded, size: compact ? 14 : 16, color: c),
        const SizedBox(width: 3),
        Text('$streak', style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: compact ? 12 : 13.5)),
      ]),
    );
  }
}

class BadgeTile extends StatelessWidget {
  final BadgeInfo badge;
  const BadgeTile(this.badge, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final b = badge;
    final c = b.earned ? b.color : p.muted;
    return Panel(
      padding: const EdgeInsets.all(12),
      onTap: () => showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: IconTile(b.icon, color: c, size: 64),
          title: Text(b.title),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(b.desc, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            ProgressBar(value: b.progress, color: c),
            const SizedBox(height: 6),
            Text(b.earned ? 'Sudah didapat!' : '${b.value} dari ${b.target}', style: TextStyle(color: p.muted, fontSize: 12)),
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Oke'))],
        ),
      ),
      child: Column(children: [
        Opacity(opacity: b.earned ? 1 : 0.45, child: IconTile(b.icon, color: c, size: 46)),
        const SizedBox(height: 8),
        Text(b.title,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: b.earned ? p.ink : p.muted)),
        if (!b.earned) ...[
          const SizedBox(height: 6),
          ProgressBar(value: b.progress, color: b.color, height: 4),
        ],
      ]),
    );
  }
}

Widget chipsWrap(List<Widget> children) => Wrap(spacing: 8, runSpacing: 8, children: children);
