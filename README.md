# KASIN — Aplikasi Mobile (Flutter)

Sistem Manajemen Keuangan Kolektif: satu akun untuk banyak kas (kelas, organisasi, keluarga, liburan, pribadi), dengan tagihan otomatis, verifikasi bukti bayar, persetujuan pengeluaran, papan kepatuhan, prediksi target, dan log audit.

Versi ini menyimpan data **di perangkat** (shared_preferences) dan sudah berisi data demo, jadi bisa langsung dipresentasikan tanpa server. Semua logika ada di `lib/state/app_state.dart`, sehingga nanti mudah dipindahkan ke API Laravel.

## Cara menjalankan

Butuh Flutter 3.22 atau lebih baru (`flutter --version`).

```bash
cd kasin
# Membuat folder android/ dan ios/ (file yang sudah ada tidak ditimpa)
flutter create . --project-name kasin --platforms android,ios
flutter pub get
flutter run
```

**iOS saja:** tambahkan ke `ios/Runner/Info.plist` agar bisa memilih foto bukti:

```xml
<key>NSPhotoLibraryUsageDescription</key>
<string>Untuk melampirkan foto bukti pembayaran dan nota.</string>
<key>NSCameraUsageDescription</key>
<string>Untuk memotret bukti pembayaran dan nota.</string>
```

Android tidak butuh pengaturan tambahan.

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
