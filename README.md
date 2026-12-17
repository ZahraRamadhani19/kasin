<div align="center">

<img src="assets/icon/icon.png" width="110" alt="Logo KASIN">

# KASIN

### Kas bareng, catatan terang 💸

**Sistem Manajemen Keuangan Kolektif** — satu akun untuk mengelola banyak kas sekaligus:<br>
kas kelas, organisasi, keluarga, liburan, arisan, kos, RT/RW, sampai kas pribadi.

<br>

[![Buka KASIN](https://img.shields.io/badge/🌐_Buka_KASIN-di_browser-D61F69?style=for-the-badge)](https://zahraramadhani19.github.io/kasin/)
&nbsp;
[![Download APK](https://img.shields.io/badge/📱_Download-APK_Android-6D28D9?style=for-the-badge)](https://github.com/ZahraRamadhani19/kasin/releases/latest/download/kasin.apk)

![Flutter](https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-FFCA28?style=flat-square&logo=firebase&logoColor=black)
![Web](https://img.shields.io/badge/Web-✓-16A34A?style=flat-square)
![Android](https://img.shields.io/badge/Android-✓-16A34A?style=flat-square)

</div>

<p align="center"><img src="docs/hero.jpg" alt="KASIN di laptop dan HP"></p>

---

## 📲 Coba sekarang & bagikan ke teman

| 🌐 Buka di browser (HP / laptop) | 📱 Pasang di HP Android |
|:---:|:---:|
| <img src="docs/qr-web.png" width="170" alt="QR web KASIN"> | <img src="docs/qr-apk.png" width="170" alt="QR APK KASIN"> |
| **[zahraramadhani19.github.io/kasin](https://zahraramadhani19.github.io/kasin/)** | **[Download kasin.apk](https://github.com/ZahraRamadhani19/kasin/releases/latest/download/kasin.apk)** |
| Scan QR atau buka link-nya. Di Chrome HP pilih ⋮ → **Add to Home screen** supaya jadi ikon seperti aplikasi. | Scan QR, unduh, lalu buka file-nya. Kalau diminta, izinkan **Install unknown apps**. |

**Cara pakai bareng teman:**

1. Daftar akun, lalu **buat kas** (misal Kas Kelas).
2. Buka kas → **Undang** → bagikan **kode 6 huruf** lewat WhatsApp.
3. Teman daftar akun, tekan **Gabung**, dan masukkan kodenya. Selesai, semua melihat kas yang sama secara realtime ✨

---

## 📸 Tampilan

<p align="center"><img src="docs/fitur.jpg" alt="Fitur KASIN di HP"></p>

<p align="center"><img src="docs/web.jpg" alt="KASIN di laptop"></p>

---

## ✨ Fitur

### 🗂️ Kas & anggota
- **17 jenis kas** + **Lainnya** (nama dan ikon sendiri): Kelas, Organisasi, Keluarga, Liburan, Komunitas, Patungan, Pribadi, Arisan, Kos, RT/RW, Kantor, Acara, Ibadah/Sosial, Olahraga, Tabungan Bersama, Usaha Bersama.
- **Mode kas**: iuran rutin (mingguan/2 mingguan/bulanan), target tabungan dengan prediksi, patungan sekali bayar, atau bebas tanpa iuran.
- **Saldo awal**: untuk kas yang sudah berjalan sebelum memakai KASIN (misal sudah terkumpul sejak Oktober).
- **Undang anggota** dengan kode 6 huruf, bagikan ke WhatsApp, buat kode baru kapan saja, atau tambah anggota tanpa akun.
- **Peran**: Pemilik, Bendahara, Penyetuju, Anggota.
- **Banyak rekening & e-wallet** per kas (BCA, BRI, BNI, Mandiri, DANA, OVO, GoPay, ShopeePay, dll.) + **QRIS**.

### 💳 Bayar iuran
- Tagihan dibuat otomatis per minggu/bulan dengan label tanggal, misalnya *Minggu 1 (17–23 Des)*.
- **Bayar cepat**: pilih bayar untuk 1 minggu atau beberapa minggu ke depan sekaligus.
- Bayar via **transfer/QRIS** (unggah bukti) atau **tunai** (menunggu konfirmasi bendahara).
- **Absen bayar**: bendahara mencentang anggota yang sudah menyerahkan uang tunai, lalu simpan sekaligus.
- **Verifikasi**: setujui pembayaran satu per satu, yang dipilih, atau semua sekaligus.
- **Kuitansi digital** yang bisa dibagikan ke WhatsApp.
- **Papan kepatuhan** dan **pengingat** (lucu/santai/formal) lewat WhatsApp.

### 🧾 Pengeluaran
- Catat pemasukan dan pengeluaran dengan kategori dan foto nota.
- **Persetujuan**: pengeluaran di atas batas tertentu wajib disetujui penyetuju (1 orang atau mayoritas), kedaluwarsa setelah 3 hari.
- **Reimburse**: anggota yang sudah belanja pakai uang sendiri minta ganti.
- **Minta dana dulu**: anggota minta uang sebelum belanja, lalu melaporkan nota dan mengembalikan sisa.

### 📊 Laporan & motivasi
- Laporan bulanan, grafik saldo, rincian per kategori, **Rapor kas** dengan nilai A–D.
- **Streak, level, dan 7 lencana** untuk anggota yang rajin bayar tepat waktu.
- **Log audit per kas**: setiap tindakan tercatat siapa dan kapan.

### 🎨 Tampilan
- Tema Rose (pink + ungu) dan **mode gelap**, layar pembuka animasi bertema uang, kartu bergradasi, konfeti, dan animasi di seluruh aplikasi.
- Responsif: HP (menu bawah), tablet, dan laptop (menu samping + grid).

---

## 🔒 Aturan yang dijaga

- Saldo = total masuk − total keluar. Tidak ada saldo yang bisa diedit langsung.
- Transaksi tidak pernah dihapus. Kesalahan dibalik dengan transaksi koreksi.
- Pembayaran baru menambah saldo setelah diverifikasi.
- Pengeluaran tidak boleh melebihi saldo.
- Pengaju tidak bisa menyetujui pengajuannya sendiri.
- Hanya anggota yang bisa melihat isi kasnya. Orang luar hanya bisa masuk lewat kode undangan.

---

## 💻 Menjalankan di laptop

Butuh Flutter terbaru (`flutter --version`).

```bash
flutter pub get
flutter run -d chrome
```

Pertama kali setelah `flutter create .`:

```bash
dart run tool/setup_platform.dart     # nama aplikasi, izin, layar loading web
dart run flutter_launcher_icons       # ikon aplikasi
dart run flutter_native_splash:create # layar pembuka Android/iOS
```

## ☁️ Database online (Firebase)

Isi kunci Firebase di `lib/config.dart`. Kalau dikosongkan, KASIN berjalan **lokal** (data hanya di perangkat itu, dengan data demo).

Setup sekali di https://console.firebase.google.com (paket **Spark**, gratis, tanpa kartu kredit):

1. Buat project → matikan Google Analytics.
2. **Authentication** → Sign-in method → aktifkan **Email/Password**.
3. **Firestore Database** → Create database → lokasi `asia-southeast2 (Jakarta)` → production mode.
4. Firestore → **Rules** → tempel isi `firebase/firestore.rules` → **Publish**.
5. **Project settings → General → Your apps → Web `</>`** → salin `apiKey`, `authDomain`, `projectId`, `messagingSenderId`, `appId` ke `lib/config.dart`.
6. (APK) tambah aplikasi **Android** dengan package `com.example.kasin`, salin App ID-nya ke `kFirebaseAndroidAppId`.

Cara kerja singkat: satu kas = satu dokumen `funds/{id}`. Setiap simpan memakai nomor versi lewat transaksi, dan kalau dua orang menyimpan bersamaan, perubahannya digabung per item. Perubahan langsung muncul di HP lain (realtime). Foto bukti disimpan di Firestore (maks ±700 KB), jadi tidak perlu Firebase Storage berbayar.

## 🚀 Versi web & APK otomatis

Setiap `git push` ke `main`, GitHub Actions:
- membangun **versi web** dan menerbitkannya di GitHub Pages (aktifkan sekali: **Settings → Pages → Source: GitHub Actions**),
- membangun **kasin.apk** di halaman **Releases**.

Membangun APK sendiri: `flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`.

---

## 📁 Struktur

```
lib/
  main.dart                 # tema, layar pembuka, login/beranda
  config.dart               # kunci Firebase (dan Google)
  theme.dart
  models/models.dart        # entitas + JSON
  data/                     # jenis kas, lencana
  state/app_state.dart      # semua logika + sinkron online
  services/cloud.dart       # Firebase: login, simpan, realtime, merge
  screens/                  # layar aplikasi
  widgets/                  # komponen, animasi, ilustrasi uang
firebase/firestore.rules    # aturan keamanan Firestore
```

---

<div align="center">

Dibuat dengan 💖 oleh **Zahra Ramadhani**

</div>
