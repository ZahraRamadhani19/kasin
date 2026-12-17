# KASIN — Aplikasi Mobile (Flutter)

Sistem Manajemen Keuangan Kolektif: satu akun untuk banyak kas (kelas, organisasi, keluarga, liburan, pribadi), dengan tagihan otomatis, verifikasi bukti bayar, persetujuan pengeluaran, papan kepatuhan, prediksi target, dan log audit.

Versi ini menyimpan data **di perangkat** (shared_preferences) dan sudah berisi data demo, jadi bisa langsung dipresentasikan tanpa server. Semua logika ada di `lib/state/app_state.dart`, sehingga nanti mudah dipindahkan ke API Laravel.

## Fitur unggulan

- **Tampilan baru**: tema Rose (pink + ungu tua) dengan font Plus Jakarta Sans, kartu kas berwarna, dan **mode gelap** (Profil → Mode gelap).
- **Streak, level, dan lencana**: setiap pembayaran tepat waktu menambah streak. Level naik dari Pemula sampai Legenda Kas. Ada 7 lencana (Anti Telat, Bebas Tunggakan, Bayar di Muka, Sultan Kas, dan lainnya) di menu Profil.
- **Bayar cepat**: tombol Bayar di beranda membuka lembar bayar satu langkah. Scan QRIS, unggah bukti, selesai. Setelahnya muncul layar perayaan berisi konfeti, streak, dan lencana baru.
- **QRIS kas**: pemilik bisa mengunggah gambar QRIS di Pengaturan kas.
- **Bayar di muka**: bayar beberapa periode ke depan sekaligus.
- **Pengingat WhatsApp personal**: nada Lucu, Santai, atau Formal, langsung ke nomor anggota.
- **Rapor kas bulanan**: nilai A–D, anggota paling rajin, pengeluaran terbesar, siap dibagikan ke grup.

Data demo otomatis dibuat ulang saat pertama kali membuka versi ini.

## Animasi dan layar pembuka

- Layar pembuka animasi: logo memantul, ikon mengorbit, huruf KASIN muncul satu per satu, bilah loading.
- Di web, layar loading HTML tampil selama Flutter dimuat, lalu otomatis diganti layar pembuka.
- Kartu dan daftar muncul bergantian (fade + slide), saldo berjalan naik, kartu saldo bergradasi bergerak pelan, banner promo bergeser otomatis, ikon api streak berdenyut, kartu mengecil saat ditekan.

## Tampilan di semua ukuran layar

- **HP** (lebar di bawah 720 px, termasuk HP kecil 320 px): menu di bawah, satu kolom.
- **Tablet** (720–1099 px): menu di samping, isi di tengah.
- **Web/laptop** (1100 px ke atas): menu samping dengan kartu profil, beranda berbentuk grid (saldo, aksi cepat, tagihan, streak, banner, kas, tindakan, jadwal), halaman masuk dua panel.
- Ukuran huruf mengikuti pengaturan HP, tapi dibatasi agar tata letak tidak rusak.

## Versi web (online)

Setiap kali kamu `git push` ke branch `main`, GitHub otomatis membangun versi web dan menerbitkannya di:

`https://zahraramadhani19.github.io/kasin/`

Aktifkan sekali saja: buka repo di GitHub → **Settings → Pages → Source: GitHub Actions**. Repo harus **Public** (GitHub Pages gratis hanya untuk repo publik).

## Versi HP (APK Android)

Setiap kali kamu `git push`, GitHub juga membangun **kasin.apk**. Unduh dari halaman **Releases** di repo (kanan halaman repo, atau `https://github.com/ZahraRamadhani19/kasin/releases/latest`), lalu buka file itu di HP Android untuk memasangnya.

Mau membangun sendiri di laptop? Pasang Android Studio, lalu jalankan:

```bash
flutter build apk --release
```

Hasilnya ada di `build/app/outputs/flutter-apk/app-release.apk`.

## Pengaturan sekali jalan (setelah `flutter create .`)

```bash
dart run tool/setup_platform.dart     # nama aplikasi KASIN, izin internet, izin kamera/galeri iOS, judul web
dart run flutter_launcher_icons       # ikon aplikasi KASIN untuk Android, iOS, dan web
dart run flutter_native_splash:create # layar pembuka bawaan Android/iOS (pink + logo)
```

## Cara menjalankan

Butuh Flutter 3.22 atau lebih baru (`flutter --version`).

```bash
cd kasin
# Membuat folder android/ dan ios/ (file yang sudah ada tidak ditimpa)
flutter create . --project-name kasin --platforms android,ios
flutter pub get
flutter run
```

Izin kamera/galeri iOS dan izin internet Android sudah diatur oleh `dart run tool/setup_platform.dart`.

## Akun demo

Kata sandi semua akun: `123456`. Di layar masuk juga ada tombol satu ketukan.

| Akun | Peran |
| --- | --- |
| rina@kasin.id | Pemilik/bendahara **Kas Kelas SI-3**, anggota Cybernetix, penyetuju kas liburan, punya **Kas Pribadi** |
| dimas@kasin.id | **Penyetuju** Kas Kelas SI-3 (ada 1 pengajuan menunggu), pemilik **Kas Cybernetix** |
| andi@kasin.id | Anggota Kas Kelas SI-3 (pembayarannya menunggu verifikasi), pemilik **Liburan Bali 2027** (mode target) |

Skenario demo yang disarankan:

1. Masuk sebagai **Rina** → Kas Kelas SI-3 → *Verifikasi* pembayaran Andi → buka *Kepatuhan* untuk melihat siapa yang menunggak → *Kirim pengingat ke grup WhatsApp*.
2. Rina catat pengeluaran Rp150.000 → otomatis masuk antrean persetujuan karena di atas ambang Rp100.000.
3. Keluar, masuk sebagai **Dimas** → Beranda menampilkan pengajuan yang menunggu → *Setujui* → saldo berkurang dan tercatat di log audit.
4. Masuk sebagai **Andi** → Liburan Bali 2027 → tab *Target* menampilkan progres dan prediksi tanggal tercapai.
5. Profil → *Reset data demo* untuk mengulang dari awal.

## Fitur

| Fitur | Lokasi |
| --- | --- |
| Registrasi, login, profil | `screens/auth_screens.dart`, `screens/profile_screen.dart` |
| Multi-kas dan peran berbeda per kas (Pemilik, Bendahara, Penyetuju, Anggota) | `screens/home_shell.dart`, `widgets/fund_card.dart` |
| Wizard buat kas: 7 template, 4 mode (Iuran Rutin, Target Bersama, Patungan Sekali, Kas Bebas) | `screens/create_fund_screen.dart` |
| Undang lewat kode 6 karakter + bagikan ke WhatsApp, anggota tanpa akun | `screens/fund_detail_screen.dart` |
| Tagihan otomatis per periode, status Belum Bayar / Menunggu / Lunas / Terlambat / Dibebaskan | `AppState._generateBills`, `AppState.statusOf` |
| Bayar beberapa tagihan sekaligus, unggah bukti (kamera/galeri), tunai | `screens/pay_screen.dart` |
| Verifikasi atau tolak bukti dengan alasan | `screens/verify_screen.dart` |
| Pemasukan, pengeluaran dengan foto nota, reimburse anggota | `screens/txn_form_screen.dart` |
| Persetujuan berbasis ambang batas, kuorum satu/mayoritas, kedaluwarsa 3 hari, pengaju tidak bisa menyetujui sendiri | `screens/approvals_screen.dart`, `AppState.decide` |
| Papan Kepatuhan (grid anggota × periode), catat tunai, dispensasi | `screens/compliance_screen.dart` |
| Pengingat otomatis (H-1 dan terlambat) + pengingat manual + pesan WhatsApp siap kirim | `AppState._autoReminders`, `AppState.reminderText` |
| Laporan per periode, grafik saldo 8 minggu, per kategori, kepatuhan, bagikan ringkasan | `screens/report_screen.dart` |
| Target dan prediksi tanggal tercapai, kekurangan per anggota per minggu | `TargetTab`, `AppState.targetInfo` |
| Transaksi koreksi (tidak ada hapus), log audit semua aksi | `AppState.correctTxn`, tab *Log audit* |
| Pengaturan kas: ambang, kuorum, transparansi, masa tenggang, kategori, pos tagihan tambahan, arsip | `screens/fund_settings_screen.dart` |

## Aturan bisnis yang dijaga di kode

- Saldo = jumlah transaksi masuk − keluar. Tidak ada kolom saldo yang bisa diedit.
- Transaksi tidak pernah dihapus. Kesalahan dibalik dengan transaksi koreksi.
- Pembayaran baru menambah saldo setelah diverifikasi.
- Pengeluaran tidak boleh melebihi saldo.
- Terlambat = belum bayar setelah jatuh tempo + masa tenggang.
- Bendahara tidak bisa menyetujui pengajuannya sendiri.
- Anggota yang keluar tidak ditagih lagi, tetapi tunggakannya tetap tercatat.

## Menyambungkan ke Laravel nanti

Layar hanya memanggil method di `AppState`. Untuk memakai backend:

1. Buat REST API Laravel dengan tabel sesuai `lib/models/models.dart` (`funds`, `memberships`, `billing_plans`, `bills`, `payments`, `transactions`, `expense_requests`, `approvals`, `audit_logs`).
2. Pindahkan logika `_generateBills`, `statusOf`, `decide`, dan `_autoReminders` ke server (Laravel Scheduler).
3. Ganti isi method `AppState` (misalnya `submitPayment` → `POST /funds/{id}/payments` dengan upload bukti) dan muat data dengan `GET`.

## Struktur

```
lib/
  main.dart
  theme.dart
  models/models.dart        # entitas + JSON
  data/templates.dart       # template jenis kas
  state/app_state.dart      # semua logika + data demo + penyimpanan
  utils/format.dart         # format rupiah dan tanggal
  widgets/                  # komponen bersama
  screens/                  # layar aplikasi
```

## Login dengan Google

Tombol **Masuk dengan Google** sudah ada di halaman masuk. Supaya benar-benar bisa dipakai, buat Client ID gratis dari Google (sekali saja):

1. Buka https://console.cloud.google.com, buat project baru (misal `kasin`).
2. Menu **APIs & Services → OAuth consent screen**: pilih *External*, isi nama aplikasi KASIN dan email kamu, simpan. Di bagian *Test users*, tambahkan email Gmail yang mau dipakai mencoba.
3. Menu **APIs & Services → Credentials → Create credentials → OAuth client ID**:
   - Application type: **Web application**
   - Authorized JavaScript origins: `http://localhost:5000` dan `https://<username-github>.github.io`
   - Simpan, lalu salin **Client ID** (berakhiran `.apps.googleusercontent.com`).
4. Buka `lib/config.dart`, tempel Client ID di `defaultValue: ''`.
5. Jalankan dengan port tetap supaya cocok dengan origin di langkah 3:
   ```
   flutter run -d chrome --web-port 5000
   ```

Untuk Android (APK), buat juga OAuth client ID jenis **Android** dengan package name `com.example.kasin` (atau sesuai `applicationId` di `android/app/build.gradle`) dan SHA-1 dari `cd android && ./gradlew signingReport`. Client ID web di `config.dart` tetap dipakai sebagai *server client ID*.

Akun Google yang baru pertama kali masuk otomatis dibuatkan akun KASIN dengan email yang sama.

## Jenis kas

Kelas/Kampus, Organisasi, Keluarga, Liburan, Komunitas, Patungan, Pribadi, Arisan, Kos/Kontrakan, RT/RW, Kantor/Tim, Acara/Event, Ibadah/Sosial, Olahraga/Hobi, Tabungan Bersama, Usaha Bersama, dan **Lainnya** (tulis nama jenis sendiri dan pilih ikon).

## Undang anggota

Di detail kas: tombol **Undang**, chip kode di kartu saldo, atau kartu undangan di tab Anggota. Pengelola bisa **Buat kode baru** (kode lama langsung tidak berlaku) dan **Tambah tanpa akun**.

## Kas yang sudah berjalan

Saat membuat kas, aktifkan **Sudah ada uang kas sebelumnya?** lalu isi jumlah dan tanggal mulai terkumpul (misal sejak Oktober). Jumlah itu dicatat sebagai transaksi **Saldo awal**, sehingga saldo langsung benar dan tetap tercatat di log audit.

## Uang tunai

- **Anggota**: di Tagihan, tekan **Sudah kasih uang tunai ke bendahara**, pilih tagihannya. Status jadi "Menunggu" sampai bendahara mengonfirmasi.
- **Bendahara**: di Verifikasi bisa **Terima semua tunai** sekaligus. Kalau 2 hari belum dikonfirmasi, bendahara dapat pengingat.
- **Absen bayar**: di detail kas, centang anggota yang sudah menyerahkan uang (bisa beberapa tagihan per orang), lalu Simpan. Cocok untuk anggota yang tidak buka aplikasi.
- **Kuitansi digital**: di Riwayat tagihan, tekan ikon kuitansi untuk menyalin atau membagikan ke WhatsApp.

## Pengajuan pengeluaran anggota

- **Reimburse**: sudah belanja pakai uang sendiri, lampirkan nota, penyetuju menyetujui, uang diganti.
- **Minta dana dulu**: belum belanja, minta uang di depan. Setelah disetujui dan uang diberikan, peminta **melaporkan nota** dan nominal terpakai. Kalau ada sisa, bendahara menandai **Sisa sudah diterima** dan sisa itu masuk lagi ke kas. Kalau 3 hari belum lapor, ada pengingat.

## Kenapa akun hilang setiap kali `flutter run`?

`flutter run -d chrome` membuka Chrome **profil sementara** yang dihapus setiap kali ditutup, jadi data (akun, kas) ikut hilang. Supaya data tetap ada:

```
flutter run -d web-server --web-port 5000
```
lalu buka **http://localhost:5000** di Chrome biasa kamu. Data tersimpan di Chrome itu. Setelah mengubah kode, tekan `R` di terminal lalu refresh halaman.

Catatan: data KASIN saat ini tersimpan di perangkat masing-masing (belum ada server). Akun yang dibuat di laptop belum muncul di HP.

## Database online (Firebase) — akun & data tersimpan di semua perangkat

Tanpa pengaturan ini KASIN berjalan **lokal** (data hanya di perangkat itu). Dengan Firebase, akun, kas, tagihan, riwayat, log audit, notifikasi, dan foto bukti tersimpan online, dan perubahan langsung muncul di HP lain. Semuanya muat di paket gratis (Spark), tanpa kartu kredit.

1. Buka https://console.firebase.google.com → **Create a project** → nama `kasin` → Google Analytics boleh dimatikan → **Create project**.
2. **Build → Authentication → Get started → Sign-in method → Email/Password** → aktifkan → **Save**.
3. **Build → Firestore Database → Create database** → lokasi `asia-southeast2 (Jakarta)` → **Start in production mode** → **Create**.
4. Tab **Rules** → hapus isinya, tempel seluruh isi `firebase/firestore.rules` → **Publish**.
5. ⚙️ **Project settings → General → Your apps → ikon Web `</>`** → nickname `KASIN Web` → **Register app**. Salin nilai `apiKey`, `authDomain`, `projectId`, `messagingSenderId`, `appId` ke `lib/config.dart`.
6. (Untuk APK) di halaman yang sama **Add app → Android**, package `com.example.kasin` → Register → salin **App ID** Android ke `kFirebaseAndroidAppId`. File `google-services.json` tidak perlu dipasang.
7. `flutter pub get`, lalu jalankan.

Cara kerja: data satu kas disimpan sebagai satu dokumen `funds/{id}`. Setiap simpan memakai nomor versi lewat transaksi; kalau dua orang menyimpan bersamaan, perubahan digabung per item. Aturan Firestore memastikan hanya anggota kas yang bisa membaca/mengubah kasnya, dan orang luar hanya bisa masuk lewat kode undangan. Foto bukti disimpan sebagai teks di Firestore (maks ±700 KB per foto), jadi tidak perlu Firebase Storage yang berbayar.

Catatan: nilai `apiKey` dkk. memang aman ditaruh di aplikasi; keamanannya dijaga oleh aturan Firestore.
