# SiMikro

**Sistem Informasi Peminjaman Inventaris Mikroptik**

SiMikro merupakan aplikasi mobile untuk mendigitalisasi pengelolaan inventaris dan proses peminjaman alat di lingkungan HMP Mikroptik. Aplikasi ini dikembangkan sebagai proyek Ujian Akhir Semester (UAS) mata kuliah Pemrograman Perangkat Bergerak.

## Latar Belakang

Proses peminjaman inventaris yang masih dilakukan secara manual melalui pencatatan buku atau komunikasi pribadi berpotensi menimbulkan beberapa permasalahan, seperti:

- Kesulitan mengetahui ketersediaan alat secara aktual.
- Risiko benturan jadwal dan peminjaman ganda.
- Kesulitan memantau keterlambatan pengembalian.
- Tidak tersedianya riwayat peminjaman dan kondisi alat yang terdokumentasi dengan baik.

SiMikro dikembangkan untuk membantu mengatasi permasalahan tersebut melalui sistem inventaris dan peminjaman yang terintegrasi.

## Fitur Utama

### 1. Autentikasi dan Manajemen Pengguna
- Login dan registrasi menggunakan email.
- Pengelolaan akun mahasiswa.
- Hak akses berdasarkan peran pengguna (Admin dan Mahasiswa).

### 2. Katalog dan Ketersediaan Inventaris
- Menampilkan daftar inventaris beserta informasi alat.
- Menampilkan jumlah stok dan ketersediaan alat.
- Menampilkan kondisi inventaris.

### 3. Peminjaman dan Penjadwalan
- Mengajukan peminjaman dengan memilih alat, jumlah, tanggal, dan alasan.
- Memvalidasi jumlah peminjaman berdasarkan stok tersedia.
- Memeriksa benturan jadwal peminjaman.

### 4. Dashboard Admin dan Riwayat
- Mengelola permintaan peminjaman.
- Menyetujui atau menolak pengajuan.
- Mencatat proses serah terima dan pengembalian.
- Mengelola data inventaris dan stok.
- Melihat riwayat peminjaman beserta kondisi alat saat dikembalikan.

## Alur Penggunaan

### Mahasiswa
1. Splash Screen
2. Login / Register
3. Home
4. Katalog Inventaris
5. Detail Alat
6. Form Peminjaman
7. Riwayat Peminjaman

Navigasi utama mahasiswa: Home, Katalog, Riwayat, dan Profil.

### Admin
1. Splash Screen
2. Login
3. Admin Dashboard
4. Permintaan Peminjaman
5. Serah Terima / Pengembalian
6. Manajemen Inventaris

Navigasi utama admin: Dashboard, Permintaan, Inventaris, dan Profil.

## Teknologi

| Teknologi | Kegunaan |
|---|---|
| Flutter | Framework pengembangan aplikasi mobile |
| Dart | Bahasa pemrograman |
| Firebase Authentication | Login & registrasi Email/Password |
| Cloud Firestore | Database NoSQL real-time (`users`, `items`, `borrowings`) |

## Struktur Kode (Minggu ke-3)

```
lib/
├── main.dart                     # Firebase.initializeApp + SplashScreen
├── models/                       # user_model, item_model, borrow_model
├── services/                     # auth_service, item_service, borrow_service
├── screens/                      # splash, login, register, student_main,
│                                 # admin_main, borrowing_main, borrowing_form,
│                                 # item_detail
├── widgets/                      # status_badge, inventory_catalog_view, state_views
└── utils/                        # borrow_rules (aturan bisnis murni), parsers, tanggal
firestore.rules                   # Security Rules siap deploy
```

Seluruh data dummy telah diganti dengan `StreamBuilder` ke Cloud Firestore.

## Setup Akun Admin & Data Awal

1. Deploy rules & indexes: `firebase deploy --only firestore:rules,firestore:indexes` (atau salin `firestore.rules` ke Firebase Console > Firestore > Rules).
2. Daftar akun melalui halaman **Daftar** di aplikasi (otomatis `role: student`).
3. Di Firebase Console > Firestore > `users/{uid}`, ubah field `role` menjadi `admin` untuk akun pengurus.
4. Login sebagai admin, lalu tekan **Isi Data Awal** (Dashboard/Inventaris kosong) atau **Profil > Seeder Data Awal Inventaris** untuk mengisi 6 alat awal.

Jika Firestore meminta index saat query dijalankan, klik tautan pada log `flutter run` untuk membuat index secara otomatis.

## Rancangan Database

Database menggunakan Cloud Firestore dengan struktur koleksi berikut.

### `users`

Menyimpan informasi pengguna.

| Field | Keterangan |
|---|---|
| `nama` | Nama pengguna |
| `nim` | Nomor Induk Mahasiswa |
| `email` | Alamat email |
| `role` | Peran pengguna (`admin` / `student`) |
| `created_at` | Waktu pembuatan akun |

### `items`

Menyimpan data inventaris.

| Field | Keterangan |
|---|---|
| `nama_alat` | Nama alat |
| `kategori` | Kategori alat |
| `deskripsi` | Deskripsi alat |
| `stok_total` | Jumlah seluruh stok |
| `stok_tersedia` | Jumlah stok layak yang tersedia saat ini |
| `stok_rusak` | Jumlah unit berstatus rusak (tidak dipinjamkan) |
| `kondisi` | Kondisi alat |
| `image_url` | URL gambar alat |
| `is_archived` | Penanda arsip (soft-delete) bila alat memiliki riwayat |
| `active_schedules` | Peta jadwal aktif anonim untuk pengecekan bentrok |
| `created_at` | Waktu pembuatan item |
| `updated_at` | Waktu pembaruan terakhir |

### `borrowings`

Menyimpan data transaksi peminjaman.

| Field | Keterangan |
|---|---|
| `user_id` | ID pengguna yang meminjam |
| `nama_peminjam` | Nama peminjam |
| `nim` | NIM peminjam |
| `item_id` | ID inventaris |
| `nama_alat` | Nama alat yang dipinjam |
| `jumlah` | Jumlah alat yang dipinjam |
| `tanggal_pinjam` | Tanggal mulai peminjaman |
| `tanggal_kembali` | Tanggal rencana pengembalian |
| `tanggal_dikembalikan` | Tanggal aktual pengembalian |
| `alasan` | Tujuan peminjaman |
| `status` | Status transaksi |
| `catatan_admin` | Catatan terbaru dari admin |
| `catatan_persetujuan` | Catatan saat persetujuan / penolakan |
| `catatan_serah_terima` | Catatan saat serah terima barang |
| `catatan_pengembalian` | Catatan saat pengembalian / pembatalan |
| `kondisi_kembali` | Kondisi alat saat dikembalikan |
| `created_at` | Waktu pengajuan |

Status transaksi:

- `pending`
- `approved`
- `borrowed`
- `returned`
- `rejected`
- `cancelled`

### Aturan Bisnis dan Keamanan

- Jumlah peminjaman tidak boleh melebihi stok yang tersedia.
- Pengurangan stok dilakukan ketika alat diserahkan kepada peminjam.
- Stok dikembalikan ketika alat telah diterima kembali.
- Perubahan stok dan status transaksi perlu diproses secara konsisten menggunakan Firestore Transaction.
- Mahasiswa hanya dapat mengakses data peminjaman miliknya.
- Pengelolaan inventaris dan perubahan status transaksi dibatasi untuk admin.

## Tim Pengembang

| Nama | GitHub | Peran dan Tanggung Jawab |
|---|---|---|
| Narendra Lintang Saputra | [Rawlseyyy](https://github.com/Rawlseyyy) | **Lead / Backend Developer** — Integrasi Firebase, autentikasi, database, validasi stok, transaksi, Security Rules, dan state management. |
| Eka Putra Noandheli | [ekaaptrnn](https://github.com/ekaaptrnn) | **Project Manager / Admin Developer** — Pengelolaan backlog, target mingguan, repository, pull request, dan pengembangan fitur admin. |
| Galang Nur Seto | [Galangnurseto](https://github.com/Galangnurseto) | **UI/UX Designer** — Wireframe, mockup, design system, dan aset visual aplikasi. |
| Felix Trinidat | [FelixDatz](https://github.com/FelixDatz) | **Front-End Developer** — Implementasi Splash Screen, Home, Katalog, Detail Alat, bottom navigation, dan shared widgets. |
| Yardan Raditya Laksana | [yardann09](https://github.com/yardann09) | **Front-End Developer / QA** — Implementasi Form Peminjaman dan Riwayat, pengujian skenario, serta dokumentasi. |

## Menjalankan Project

### Prasyarat

Pastikan perangkat pengembangan telah memiliki:

- Flutter SDK
- Dart SDK
- Android Studio atau Android SDK
- Android Emulator atau perangkat Android fisik

### Instalasi

Clone repository:

```bash
git clone https://github.com/FelixDatz/SiMikro.git
cd SiMikro
```

Instal dependencies:

```bash
flutter pub get
```

Periksa konfigurasi project:

```bash
flutter doctor
```

Jalankan aplikasi:

```bash
flutter run
```

### Validasi

Untuk memeriksa kualitas dan konsistensi kode:

```bash
flutter analyze
```

Untuk menjalankan pengujian:

```bash
flutter test
```

## Status Pengembangan

- [x] Membuat repository GitHub.
- [x] Membuat struktur awal project Flutter.
- [x] Menyiapkan konfigurasi dasar Android.
- [x] Memastikan `flutter analyze` berhasil tanpa masalah.
- [x] Memastikan pengujian `flutter test` berhasil.
- [x] Mengintegrasikan Firebase Authentication.
- [x] Mengintegrasikan Cloud Firestore & Security Rules.
- [x] Mengimplementasikan fitur aplikasi (Mahasiswa & Admin).
- [ ] Menyiapkan Android Emulator & release signing build.
- [ ] Melakukan pengujian end-to-end dan validasi fitur di perangkat.

Status di atas menggambarkan kondisi awal pengembangan dan akan diperbarui seiring kemajuan project.

## Repository

GitHub: https://github.com/FelixDatz/SiMikro
