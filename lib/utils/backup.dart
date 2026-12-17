import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Membagikan / mengunduh file cadangan CSV.
/// Web: langsung terunduh (atau dialog bagikan). HP: muncul pilihan simpan ke
/// Drive, kirim ke WhatsApp, email, dll.
Future<void> shareCsvBackup(String fileName, String csv) async {
  // BOM supaya Excel membaca huruf & simbol (Rp, ·, —) dengan benar.
  final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'text/csv')],
    fileNameOverrides: [fileName],
    subject: 'Cadangan KASIN',
  ));
}
