/// Client ID OAuth Google (jenis "Web application") dari Google Cloud Console.
///
/// Cara mengisi ada di README bagian "Login dengan Google". Selama masih kosong,
/// tombol "Masuk dengan Google" hanya menampilkan petunjuk dan aplikasi tetap
/// bisa dipakai dengan email + kata sandi.
///
/// Bisa juga diisi saat menjalankan:
///   flutter run -d chrome --web-port 5000 --dart-define=GOOGLE_CLIENT_ID=xxxx.apps.googleusercontent.com
const kGoogleClientId =
    String.fromEnvironment('GOOGLE_CLIENT_ID', defaultValue: '');

/// Database online (Firebase). Isi dari Firebase console → Project settings →
/// General → Your apps → aplikasi Web (</>) → "SDK setup and configuration" → Config.
/// Selama kosong, KASIN memakai penyimpanan lokal (data hanya di perangkat ini).
const kFirebaseApiKey = String.fromEnvironment('FB_API_KEY',
    defaultValue: 'AIzaSyCVyVkM1d0li43WGwER-XndDOwdqx2HdYE');
const kFirebaseAuthDomain = String.fromEnvironment('FB_AUTH_DOMAIN',
    defaultValue: 'kasin-31e22.firebaseapp.com');
const kFirebaseProjectId =
    String.fromEnvironment('FB_PROJECT_ID', defaultValue: 'kasin-31e22');
const kFirebaseMessagingSenderId =
    String.fromEnvironment('FB_SENDER_ID', defaultValue: '565938468995');
const kFirebaseWebAppId = String.fromEnvironment('FB_WEB_APP_ID',
    defaultValue: '1:565938468995:web:103e816dd628633cbd43b6');

/// Untuk APK Android: daftarkan juga aplikasi Android di Firebase (package com.example.kasin),
/// lalu isi App ID Android-nya (formatnya 1:xxxx:android:xxxx). Boleh dikosongkan dulu.
const kFirebaseAndroidAppId = String.fromEnvironment('FB_ANDROID_APP_ID',
    defaultValue: '1:565938468995:android:e77987dae2d564fabd43b6');
