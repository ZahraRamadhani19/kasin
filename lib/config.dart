/// Client ID OAuth Google (jenis "Web application") dari Google Cloud Console.
///
/// Cara mengisi ada di README bagian "Login dengan Google". Selama masih kosong,
/// tombol "Masuk dengan Google" hanya menampilkan petunjuk dan aplikasi tetap
/// bisa dipakai dengan email + kata sandi.
///
/// Bisa juga diisi saat menjalankan:
///   flutter run -d chrome --web-port 5000 --dart-define=GOOGLE_CLIENT_ID=xxxx.apps.googleusercontent.com
const kGoogleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID', defaultValue: '');
