# SiMikro Cloud Functions

Berisi dua fungsi terjadwal (`Asia/Jakarta`):
1. `autoCancelExpiredApproved` (setiap pukul 01:00 WIB) — membatalkan transaksi `approved` yang melewati `tanggal_kembali` tanpa serah terima dan membebaskan `active_schedules` pada item.
2. `sendOverdueReminders` (setiap pukul 08:00 WIB) — mengirim notifikasi FCM ke mahasiswa yang terlambat mengembalikan barang dan ringkasan ke admin.

> **Catatan Paket Firebase:** Deploy Cloud Functions (`firebase deploy --only functions`) memerlukan upgrade project Firebase ke paket **Blaze (Pay-as-you-go)**. Jika masih menggunakan paket **Spark**, admin tetap dapat membersihkan jadwal kedaluwarsa secara manual melalui tombol **Bersihkan** di Dashboard Admin / Profil Admin.

## Cara Deploy
```bash
cd functions
npm install
cd ..
firebase deploy --only functions,firestore:rules,firestore:indexes
```
