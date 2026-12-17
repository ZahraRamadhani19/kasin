// Menyiapkan pengaturan Android, iOS, dan web untuk KASIN.
// Jalankan sekali setelah `flutter create .`:
//   dart run tool/setup_platform.dart
// Aman dijalankan berulang kali.
import 'dart:convert';
import 'dart:io';

const appName = 'KASIN';
const description = 'Kas bersama, catatan terang. Kelola kas kelas, organisasi, keluarga, dan liburan dalam satu aplikasi.';

void main() {
  _patch('android/app/src/main/AndroidManifest.xml', (s) {
    s = s.replaceAll(RegExp(r'android:label="[^"]*"'), 'android:label="$appName"');
    if (!s.contains('android.permission.INTERNET')) {
      s = s.replaceFirstMapped(
        RegExp(r'<manifest[^>]*>'),
        (m) => '${m[0]}\n    <uses-permission android:name="android.permission.INTERNET"/>',
      );
    }
    return s;
  });

  _patch('ios/Runner/Info.plist', (s) {
    s = s.replaceFirstMapped(
      RegExp(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)'),
      (m) => '${m[1]}$appName${m[2]}',
    );
    final extra = StringBuffer();
    if (!s.contains('NSPhotoLibraryUsageDescription')) {
      extra.write('\t<key>NSPhotoLibraryUsageDescription</key>\n\t<string>Untuk melampirkan foto bukti pembayaran dan nota.</string>\n');
    }
    if (!s.contains('NSCameraUsageDescription')) {
      extra.write('\t<key>NSCameraUsageDescription</key>\n\t<string>Untuk memotret bukti pembayaran dan nota.</string>\n');
    }
    if (extra.isNotEmpty) {
      final i = s.lastIndexOf('</dict>');
      if (i >= 0) s = s.substring(0, i) + extra.toString() + s.substring(i);
    }
    return s;
  });

  _patch('web/index.html', (s) {
    s = s.replaceAll(RegExp(r'<title>[^<]*</title>'), '<title>$appName</title>');
    s = s.replaceAllMapped(
      RegExp(r'(<meta name="apple-mobile-web-app-title" content=")[^"]*(")'),
      (m) => '${m[1]}$appName${m[2]}',
    );
    s = s.replaceAllMapped(
      RegExp(r'(<meta name="description" content=")[^"]*(")'),
      (m) => '${m[1]}$description${m[2]}',
    );
    // Layar loading web bertema uang: tampil selama Flutter dimuat, lalu dihapus
    // oleh aplikasi. Versi lama dibuang dulu supaya selalu yang terbaru.
    s = s.replaceAll(RegExp(r'[ \t]*<style>\s*html, body \{ background: #D61F69; \}[\s\S]*?</style>\n?'), '');
    s = s.replaceAll(RegExp(r'\n?[ \t]*<div id="kasin-splash">[\s\S]*?<div class="bar"><i></i></div>\s*</div>\n?'), '\n');
    s = s.replaceAll(RegExp(r'[ \t]*<!-- kasin-splash-css:start -->[\s\S]*?<!-- kasin-splash-css:end -->\n'), '');
    s = s.replaceAll(RegExp(r'\n[ \t]*<!-- kasin-splash-html:start -->[\s\S]*?<!-- kasin-splash-html:end -->'), '');
    // Pratinjau saat link dibagikan (WhatsApp, Instagram, Telegram, dll.)
    s = s.replaceAll(RegExp(r'[ \t]*<!-- kasin-og:start -->[\s\S]*?<!-- kasin-og:end -->\n'), '');
    s = s.replaceFirstMapped(RegExp(r'<head[^>]*>\n?'), (m) => '${m[0]}$_ogMeta');
    s = s.replaceFirst('</head>', '$_webSplashStyle</head>');
    s = s.replaceFirstMapped(RegExp(r'<body[^>]*>'), (m) => '${m[0]}\n$_webSplashHtml');
    return s;
  });

  _patch('web/manifest.json', (s) {
    final json = jsonDecode(s) as Map<String, dynamic>;
    json['name'] = '$appName — Kas Bersama';
    json['short_name'] = appName;
    json['description'] = description;
    json['background_color'] = '#FFF4F7';
    json['theme_color'] = '#D61F69';
    return '${const JsonEncoder.withIndent('    ').convert(json)}\n';
  });
}

void _patch(String path, String Function(String) change) {
  final file = File(path);
  if (!file.existsSync()) {
    stdout.writeln('- lewati $path (belum ada, jalankan `flutter create .` dulu)');
    return;
  }
  final before = file.readAsStringSync();
  final after = change(before);
  if (after == before) {
    stdout.writeln('- $path sudah sesuai');
  } else {
    file.writeAsStringSync(after);
    stdout.writeln('✓ $path diperbarui');
  }
}

const _siteUrl = 'https://zahraramadhani19.github.io/kasin/';

const _ogMeta = """
  <!-- kasin-og:start -->
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
  <meta property="og:type" content="website">
  <meta property="og:site_name" content="KASIN">
  <meta property="og:title" content="KASIN · Sistem Manajemen Keuangan Kolektif">
  <meta property="og:description" content="Kas bersama yang transparan: tagihan iuran otomatis, verifikasi pembayaran, serta laporan untuk kelas dan komunitas.">
  <meta property="og:url" content="$_siteUrl">
  <meta property="og:image" content="${_siteUrl}og-kasin.jpg">
  <meta property="og:image:secure_url" content="${_siteUrl}og-kasin.jpg">
  <meta property="og:image:alt" content="Logo KASIN">
  <meta property="og:image:width" content="1200">
  <meta property="og:image:height" content="1200">
  <meta property="og:image:type" content="image/jpeg">
  <meta property="og:locale" content="id_ID">
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="KASIN · Sistem Manajemen Keuangan Kolektif">
  <meta name="twitter:image" content="${_siteUrl}og-kasin.jpg">
  <meta name="theme-color" content="#D61F69">
  <!-- kasin-og:end -->
""";

const _webSplashStyle = r"""
  <!-- kasin-splash-css:start -->
  <style>
    html, body { margin: 0; background: #D61F69; }
    #kasin-splash { position: fixed; inset: 0; z-index: 0; overflow: hidden; display: flex; flex-direction: column;
      align-items: center; justify-content: center; gap: 14px; color: #fff; font-family: system-ui, -apple-system, sans-serif;
      background: radial-gradient(circle at 30% 15%, #F0559A, #D61F69 45%, #3B0A2A); }
    #kasin-splash .rain { position: absolute; inset: 0; opacity: .6; pointer-events: none; }
    #kasin-splash .rain i, #kasin-splash .rain b { position: absolute; top: -90px; animation: kasin-fall linear infinite; }
    #kasin-splash .rain i { border-radius: 50%; display: flex; align-items: center; justify-content: center;
      font: 900 11px system-ui, sans-serif; color: #8A5A00;
      background: radial-gradient(circle at 35% 30%, #FFE89A, #F5B301 62%, #C98A00);
      box-shadow: inset 0 0 0 3px rgba(255,255,255,.4); }
    #kasin-splash .rain b { width: 70px; height: 35px; border-radius: 6px;
      background: linear-gradient(135deg, #4ADE80, #059669); box-shadow: inset 0 0 0 3px rgba(255,255,255,.35); }
    #kasin-splash .rain b::after { content: ''; position: absolute; left: 50%; top: 50%; width: 16px; height: 16px;
      margin: -8px; border-radius: 50%; background: rgba(255,255,255,.35); }
    #kasin-splash .stage { position: relative; width: 220px; height: 190px; display: flex; align-items: flex-end; justify-content: center; }
    #kasin-splash .glow { position: absolute; left: 10px; bottom: -40px; width: 200px; height: 200px; border-radius: 50%;
      background: radial-gradient(circle, rgba(255,255,255,.3), rgba(255,255,255,0) 70%); animation: kasin-pulse 2s ease-in-out infinite; }
    #kasin-splash .wallet { position: relative; z-index: 2; width: 112px; height: 112px; border-radius: 34px; background: #fff;
      display: flex; align-items: center; justify-content: center; box-shadow: 0 18px 36px rgba(0,0,0,.35);
      animation: kasin-catch 1.6s ease-in-out infinite; }
    #kasin-splash .drop { position: absolute; z-index: 1; top: 0; left: 50%; width: 40px; height: 40px; margin-left: -20px;
      border-radius: 50%; display: flex; align-items: center; justify-content: center; font: 900 12px system-ui, sans-serif; color: #8A5A00;
      background: radial-gradient(circle at 35% 30%, #FFE89A, #F5B301 62%, #C98A00); box-shadow: inset 0 0 0 3px rgba(255,255,255,.4);
      animation: kasin-drop 1.6s ease-in infinite; }
    #kasin-splash .drop.d2 { animation-delay: .53s; left: 38%; }
    #kasin-splash .drop.d3 { animation-delay: 1.06s; left: 62%; }
    #kasin-splash .name { position: relative; font-size: 42px; font-weight: 900; letter-spacing: 8px; margin-top: 8px; }
    #kasin-splash .tag { position: relative; font-size: 15px; font-weight: 600; opacity: .9; }
    #kasin-splash .track { position: relative; width: 220px; height: 10px; margin-top: 26px; border-radius: 10px; background: rgba(255,255,255,.22); }
    #kasin-splash .track::before { content: ''; position: absolute; left: 0; top: 0; bottom: 0; border-radius: 10px;
      background: linear-gradient(90deg, #FFE89A, #F5B301); animation: kasin-fill 2.4s ease-in-out infinite; }
    #kasin-splash .track span { position: absolute; top: -9px; width: 28px; height: 28px; margin-left: -14px; border-radius: 50%;
      display: flex; align-items: center; justify-content: center; font: 900 9px system-ui, sans-serif; color: #8A5A00;
      background: radial-gradient(circle at 35% 30%, #FFE89A, #F5B301 62%, #C98A00); box-shadow: 0 4px 10px rgba(0,0,0,.3), inset 0 0 0 2px rgba(255,255,255,.4);
      animation: kasin-roll 2.4s ease-in-out infinite; }
    #kasin-splash .msg { position: relative; font-size: 13px; font-weight: 600; opacity: .85; }
    @keyframes kasin-fall { from { transform: translateY(0) rotate(0); } to { transform: translateY(calc(100vh + 180px)) rotate(360deg); } }
    @keyframes kasin-drop { 0% { transform: translateY(-120px) rotate(0); opacity: 0; } 15% { opacity: 1; }
      70% { transform: translateY(70px) rotate(300deg); opacity: 1; } 80%, 100% { transform: translateY(80px) rotate(360deg); opacity: 0; } }
    @keyframes kasin-catch { 0%, 60%, 100% { transform: scale(1); } 70% { transform: scale(1.1, .94); } 80% { transform: scale(.97, 1.04); } }
    @keyframes kasin-pulse { 0%, 100% { transform: scale(.92); } 50% { transform: scale(1.08); } }
    @keyframes kasin-fill { 0% { width: 0; } 85%, 100% { width: 100%; } }
    @keyframes kasin-roll { 0% { left: 0; transform: rotate(0); } 85%, 100% { left: 100%; transform: rotate(720deg); } }
  </style>
  <!-- kasin-splash-css:end -->
""";

const _webSplashHtml = r"""
  <!-- kasin-splash-html:start -->
  <div id="kasin-splash">
    <div class="rain">
      <i style="left:3.5%;width:26px;height:26px;animation-duration:8.7s;animation-delay:-6.9s">Rp</i>
      <b style="left:10.2%;animation-duration:8.9s;animation-delay:-2.2s"></b>
      <i style="left:12.0%;width:26px;height:26px;animation-duration:6.9s;animation-delay:-6.0s">Rp</i>
      <b style="left:19.9%;animation-duration:5.1s;animation-delay:-1.1s"></b>
      <i style="left:27.3%;width:30px;height:30px;animation-duration:8.8s;animation-delay:-1.4s">Rp</i>
      <i style="left:31.2%;width:26px;height:26px;animation-duration:7.2s;animation-delay:-1.0s">Rp</i>
      <i style="left:34.5%;width:34px;height:34px;animation-duration:6.1s;animation-delay:-6.0s">Rp</i>
      <i style="left:40.6%;width:30px;height:30px;animation-duration:6.0s;animation-delay:-5.3s">Rp</i>
      <i style="left:49.7%;width:34px;height:34px;animation-duration:8.5s;animation-delay:-8.2s">Rp</i>
      <b style="left:50.1%;animation-duration:7.1s;animation-delay:-6.6s"></b>
      <i style="left:57.4%;width:34px;height:34px;animation-duration:9.1s;animation-delay:-5.3s">Rp</i>
      <i style="left:61.5%;width:30px;height:30px;animation-duration:6.8s;animation-delay:-2.1s">Rp</i>
      <i style="left:69.3%;width:26px;height:26px;animation-duration:8.5s;animation-delay:-0.5s">Rp</i>
      <i style="left:77.5%;width:40px;height:40px;animation-duration:6.8s;animation-delay:-2.7s">Rp</i>
      <b style="left:79.8%;animation-duration:7.9s;animation-delay:-0.1s"></b>
      <i style="left:84.3%;width:40px;height:40px;animation-duration:9.8s;animation-delay:-1.9s">Rp</i>
      <i style="left:90.8%;width:26px;height:26px;animation-duration:6.8s;animation-delay:-3.6s">Rp</i>
      <b style="left:97.7%;animation-duration:8.9s;animation-delay:-3.3s"></b>
    </div>
    <div class="stage">
      <div class="glow"></div>
      <div class="drop">Rp</div><div class="drop d2">Rp</div><div class="drop d3">Rp</div>
      <div class="wallet">
        <svg width="64" height="64" viewBox="0 0 24 24" fill="#D61F69" aria-hidden="true">
          <path d="M21 7.28V5c0-1.1-.9-2-2-2H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14c1.1 0 2-.9 2-2v-2.28A2 2 0 0 0 22 15V9a2 2 0 0 0-1-1.72zM20 9v6h-7V9h7zM5 19V5h14v2h-6a2 2 0 0 0-2 2v6a2 2 0 0 0 2 2h6v2H5z"/>
          <circle cx="16" cy="12" r="1.5"/>
        </svg>
      </div>
    </div>
    <div class="name">KASIN</div>
    <div class="tag">Kas bareng, catatan terang.</div>
    <div class="track"><span>Rp</span></div>
    <div class="msg">Menghitung uang kas...</div>
  </div>
  <!-- kasin-splash-html:end -->""";
