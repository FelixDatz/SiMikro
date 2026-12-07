# Materi Presentasi — Proyek SiMikro

**Sistem Informasi Peminjaman Inventaris HMP Mikroptik**  
*(Bahan slide & catatan pembicara — versi visual siap tayang juga tersedia di `docs/Materi_Presentasi_SiMikro.pdf`)*

---

## Slide 1 — Judul & Tim Pengembang
- **Judul:** SiMikro: Sistem Informasi Peminjaman Inventaris HMP Mikroptik
- **Mata Kuliah:** Pemrograman Perangkat Bergerak (UAS)
- **Tim Pengembang:**
  - Narendra Lintang Saputra (`@Rawlseyyy`) — Lead / Backend Developer
  - Eka Putra Noandheli (`@ekaaptrnn`) — Project Manager / Admin Developer
  - Galang Nur Seto (`@Galangnurseto`) — UI/UX Designer
  - Felix Trinidat (`@FelixDatz`) — Front-End Developer
  - Yardan Raditya Laksana (`@yardann09`) — Front-End Developer / QA
- **Catatan Pembicara:** Perkenalkan aplikasi SiMikro sebagai platform mobile berbasis Flutter dan Firebase untuk mengelola peminjaman barang inventaris HMP Mikroptik secara terpusat.

---

## Slide 2 — Latar Belakang & Solusi
- **Permasalahan Manual:**
  1. Sulit mengetahui ketersediaan unit secara aktual.
  2. Risiko bentrok jadwal (*double-booking*).
  3. Sulit memantau keterlambatan pengembalian (*overdue*).
  4. Riwayat peminjaman dan kondisi alat tidak terdokumentasi rapi.
- **Solusi SiMikro:** Katalog real-time, deteksi bentrok jadwal otomatis, alur transaksi tervalidasi, dan rekam kondisi pengembalian.

---

## Slide 3 — Arsitektur & Teknologi
- **Frontend:** Flutter (Dart `^3.13.0`), `StreamBuilder` real-time, Design System *Olive & Honey Editorial*.
- **Backend:** Firebase Authentication (Email/Password) & Cloud Firestore (`users`, `items`, `borrowings`).
- **Arsitektur Kode:** Terpisah bersih menjadi `models/`, `services/`, `utils/` (logika bisnis murni), `widgets/`, `theme/`, dan `screens/`.

---

## Slide 4 — Desain Basis Data Cloud Firestore
- **`users/{uid}`:** `nama`, `nim`, `email`, `role` (`admin` / `student`), `created_at`.
- **`items/{itemId}`:** `nama_alat`, `kategori`, `deskripsi`, `stok_total`, `stok_tersedia`, `stok_rusak`, `kondisi`, `image_url`, `is_archived`, `active_schedules`.
- **`borrowings/{borrowId}`:** `user_id`, `nama_peminjam`, `nim`, `item_id`, `jumlah`, `tanggal_pinjam`, `tanggal_kembali`, `tanggal_dikembalikan`, `alasan`, `status`, catatan per tahap, `kondisi_kembali`.

---

## Slide 5 — Katalog Inventaris Awal (6 Peralatan + Foto)
1. **Proyektor Epson EB-X500** — Audio & Visual (3 unit)
2. **Kamera Canon EOS M50** — Dokumentasi (2 unit)
3. **Tripod Takara Eco-193A** — Dokumentasi (4 unit)
4. **Mikrofon Wireless Shure** — Audio & Visual (4 unit)
5. **Sound System Portabel** — Audio & Visual (2 unit)
6. **Kabel Rol 15M** — Perlengkapan (5 unit)

---

## Slide 6 — Alur Penggunaan Mahasiswa
1. **Login / Registrasi** (otomatis `role: student`).
2. **Beranda:** Ringkasan jenis alat, total unit tersedia, dan peminjaman aktif.
3. **Katalog & Detail Alat:** Cari/filter/urutkan alat, cek foto produk dan jadwal terpakai real-time.
4. **Form Peminjaman:** Pilih jumlah unit & rentang tanggal (cek bentrok seketika).
5. **Riwayat:** Pantau status (`Menunggu`, `Disetujui`, `Dipinjam`, `Selesai`), peringatan keterlambatan, atau batalkan pengajuan `Menunggu`.

---

## Slide 7 — Alur Penggunaan Admin
1. **Dashboard Admin:** Pantau jumlah antrean persetujuan, unit dipinjam, dan pinjaman terlambat.
2. **Kelola Permintaan:** Setujui / Tolak (alasan wajib) / Batalkan `approved` (*no-show*) / Serah Terima / Catat Pengembalian & Kondisi Alat.
3. **Manajemen Inventaris:** Tambah, Edit (termasuk kelola unit rusak), Arsipkan/Hapus, serta Seeder 6 alat awal.

---

## Slide 8 — Keamanan & Reliabilitas Sistem
- **Privasi Data (`firestore.rules`):** Mahasiswa hanya bisa membaca transaksi miliknya sendiri; jadwal ketersediaan dibaca dari `items.active_schedules` secara anonim.
- **Anti Double-Booking:** Pengecekan beban puncak harian (*sweep-line*) & pembaruan atomik melalui `runTransaction`.
- **Integritas Unit Rusak & Timezone:** Unit berkondisi `Rusak` masuk ke `stok_rusak` (tidak bisa dipinjam), dan tanggal disimpan dalam 12:00 UTC.

---

## Slide 9 — Hasil Pengujian & Kualitas Kode
- **`flutter analyze`:** `0 issues found` (lint bersih).
- **`flutter test`:** `18/18` unit test lulus (algoritma jadwal *sweep-line*, reservasi tanggal depan, deteksi *overdue*, stok rusak, penyesuaian stok, timezone, dan resolusi aset foto).

---

## Slide 10 — Kesimpulan & Saran Pengembangan
- **Kesimpulan:** SiMikro memenuhi kebutuhan digitalisasi inventaris HMP Mikroptik secara real-time, aman, dan teruji.
- **Pengembangan Lanjutan:** Notifikasi pengingat keterlambatan (FCM), *auto-expire* jadwal via Cloud Functions, ekspor laporan CSV/PDF, dan integrasi test Firebase Emulator.

---

## Panduan Urutan Demo Langsung (Live Demo Flow)
1. **Registrasi / Login Mahasiswa** &rarr; perlihatkan Beranda & Katalog dengan 6 foto produk.
2. **Buka Detail Alat** &rarr; tunjukkan jadwal terpakai real-time.
3. **Ajukan Peminjaman** &rarr; uji skenario valid vs bentrok jadwal pada banner status.
4. **Login Admin** &rarr; tunjukkan Dashboard, Setujui pengajuan, Serah Terima (stok berkurang otomatis), lalu Pengembalian (stok kembali & kondisi tercatat).
