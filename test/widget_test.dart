import 'package:flutter_test/flutter_test.dart';
import 'package:simikro/models/item_model.dart';
import 'package:simikro/services/item_service.dart';
import 'package:simikro/utils/borrow_rules.dart';
import 'package:simikro/utils/date_formatter.dart';

/// Unit test aturan bisnis SiMikro (tanpa koneksi Firebase).
/// Jalankan: flutter test
void main() {
  final base = DateTime(2026, 12, 1);
  DateTime day(int offset) => base.add(Duration(days: offset));

  group('rangesOverlap', () {
    test('rentang beririsan terdeteksi (inklusif per hari)', () {
      expect(rangesOverlap(day(0), day(2), day(2), day(4)), isTrue);
      expect(rangesOverlap(day(1), day(1), day(0), day(3)), isTrue);
    });

    test('rentang tidak beririsan', () {
      expect(rangesOverlap(day(0), day(1), day(2), day(3)), isFalse);
    });
  });

  group('evaluateBorrowRequest', () {
    test('valid bila stok cukup dan tidak ada bentrok', () {
      final result = evaluateBorrowRequest(
        stokTotal: 3,
        stokTersedia: 3,
        jumlah: 2,
        tanggalPinjam: day(0),
        tanggalKembali: day(1),
        existing: const [],
        now: day(0),
      );
      expect(result.isValid, isTrue);
      expect(result.maxAvailableForRange, 3);
    });

    test('ditolak bila tanggal kembali lebih awal dari tanggal pinjam', () {
      final result = evaluateBorrowRequest(
        stokTotal: 3,
        stokTersedia: 3,
        jumlah: 1,
        tanggalPinjam: day(3),
        tanggalKembali: day(1),
        existing: const [],
        now: day(0),
      );
      expect(result.isValid, isFalse);
      expect(result.message, contains('Tanggal kembali'));
    });

    test('ditolak bila jumlah melebihi stok tersedia', () {
      final result = evaluateBorrowRequest(
        stokTotal: 2,
        stokTersedia: 1,
        jumlah: 2,
        tanggalPinjam: day(0),
        tanggalKembali: day(1),
        existing: const [],
        now: day(0),
      );
      expect(result.isValid, isFalse);
      expect(result.message, contains('stok tersedia'));
    });

    test('ditolak bila bentrok jadwal (double-booking)', () {
      // Sound System: stok total 2, 1 unit sudah disetujui 1-3 Des.
      final result = evaluateBorrowRequest(
        stokTotal: 2,
        stokTersedia: 2,
        jumlah: 2,
        tanggalPinjam: day(2),
        tanggalKembali: day(4),
        existing: [ReservedRange(start: day(0), end: day(2), jumlah: 1)],
        now: day(0),
      );
      expect(result.isValid, isFalse);
      expect(result.reservedOnRange, 1);
      expect(result.maxAvailableForRange, 1);
      expect(result.message, contains('bentrok'));
    });

    test('peminjaman di luar rentang terpakai tetap valid', () {
      final result = evaluateBorrowRequest(
        stokTotal: 2,
        stokTersedia: 2,
        jumlah: 2,
        tanggalPinjam: day(5),
        tanggalKembali: day(6),
        existing: [ReservedRange(start: day(0), end: day(2), jumlah: 1)],
        now: day(0),
      );
      expect(result.isValid, isTrue);
    });

    test('beban puncak tidak menjumlahkan jadwal terpisah yang tidak bentrok', () {
      // Stok 2: 1 unit dipesan 1-2 Des, 1 unit lain dipesan 4-5 Des.
      // Pengajuan 1 unit untuk 1-5 Des tetap valid karena tiap hari hanya 1 unit terpakai.
      final result = evaluateBorrowRequest(
        stokTotal: 2,
        stokTersedia: 2,
        jumlah: 1,
        tanggalPinjam: day(0),
        tanggalKembali: day(4),
        existing: [
          ReservedRange(start: day(0), end: day(1), jumlah: 1),
          ReservedRange(start: day(3), end: day(4), jumlah: 1),
        ],
        now: day(0),
      );
      expect(result.isValid, isTrue);
      expect(result.reservedOnRange, 1);
      expect(result.maxAvailableForRange, 1);
    });

    test('reservasi tanggal depan tetap valid walau stok hari ini sedang dipinjam tepat waktu', () {
      // Stok total 2, 2 unit sedang dipinjam 1-2 Des (stokTersedia = 0 pada hari ke-1).
      // Mahasiswa memesan 2 unit untuk 4-5 Des -> valid.
      final result = evaluateBorrowRequest(
        stokTotal: 2,
        stokTersedia: 0,
        jumlah: 2,
        tanggalPinjam: day(3),
        tanggalKembali: day(4),
        existing: [
          ReservedRange(start: day(0), end: day(1), jumlah: 2, isBorrowed: true),
        ],
        now: day(1),
      );
      expect(result.isValid, isTrue);
      expect(result.maxAvailableForRange, 2);
    });

    test('peminjaman borrowed yang overdue membatasi kapasitas pengajuan baru', () {
      // Stok total 2, 1 unit dipinjam 1-2 Des namun pada 5 Des belum dikembalikan.
      final result = evaluateBorrowRequest(
        stokTotal: 2,
        stokTersedia: 1,
        jumlah: 2,
        tanggalPinjam: day(5),
        tanggalKembali: day(6),
        existing: [
          ReservedRange(start: day(0), end: day(1), jumlah: 1, isBorrowed: true),
        ],
        now: day(4),
      );
      expect(result.isValid, isFalse);
      expect(result.maxAvailableForRange, 1);
    });

    test('unit rusak mengurangi kapasitas layak pakai dan menolak saat habis', () {
      final blocked = evaluateBorrowRequest(
        stokTotal: 2,
        stokTersedia: 0,
        stokRusak: 2,
        kondisi: 'Rusak',
        jumlah: 1,
        tanggalPinjam: day(3),
        tanggalKembali: day(4),
        existing: const [],
        now: day(0),
      );
      expect(blocked.isValid, isFalse);
      expect(blocked.message, contains('rusak'));

      final partial = evaluateBorrowRequest(
        stokTotal: 3,
        stokTersedia: 2,
        stokRusak: 1,
        kondisi: 'Rusak Ringan',
        jumlah: 2,
        tanggalPinjam: day(1),
        tanggalKembali: day(2),
        existing: const [],
        now: day(0),
      );
      expect(partial.isValid, isTrue);
      expect(partial.maxAvailableForRange, 2);
    });
  });

  group('stok', () {
    test('penyesuaian stok tersedia saat stok total & unit rusak diubah', () {
      // 5 total, 3 tersedia (2 dipinjam) -> total baru 8 => tersedia 6.
      expect(
        adjustAvailableStock(oldTotal: 5, oldAvailable: 3, newTotal: 8),
        6,
      );
      // Total diturunkan ke 2 padahal 2 dipinjam => tersedia 0 (tidak minus).
      expect(
        adjustAvailableStock(oldTotal: 5, oldAvailable: 3, newTotal: 2),
        0,
      );
      // 5 total, 1 rusak, 3 tersedia (1 dipinjam) -> diperbaiki (0 rusak) => tersedia 4.
      expect(
        adjustAvailableStock(
          oldTotal: 5,
          oldAvailable: 3,
          newTotal: 5,
          oldDamaged: 1,
          newDamaged: 0,
        ),
        4,
      );
    });

    test('pengembalian tidak membuat stok melebihi stok layak pakai', () {
      expect(restoreStock(stokTersedia: 2, jumlah: 1, stokTotal: 4), 3);
      expect(restoreStock(stokTersedia: 4, jumlah: 2, stokTotal: 4), 4);
      expect(
        restoreStock(stokTersedia: 2, jumlah: 2, stokTotal: 4, stokRusak: 1),
        3,
      );
    });
  });

  group('keterlambatan & kondisi & tanggal', () {
    test('hitung hari terlambat', () {
      expect(daysOverdue(day(0), day(3)), 3);
      expect(daysOverdue(day(3), day(0)), 0);
      expect(daysOverdue(day(0), day(0)), 0);
    });

    test('kondisi terburuk dipakai setelah pengembalian', () {
      expect(worseCondition('Baik', 'Rusak Ringan'), 'Rusak Ringan');
      expect(worseCondition('Rusak', 'Baik'), 'Rusak');
    });

    test('dateToUtcNoonTimestamp menjaga tanggal kalender tetap UTC siang', () {
      final ts = dateToUtcNoonTimestamp(DateTime(2026, 12, 10));
      final utc = ts.toDate().toUtc();
      expect(utc.year, 2026);
      expect(utc.month, 12);
      expect(utc.day, 10);
      expect(utc.hour, 12);
    });

    test('evaluatePendingQuota membatasi pengajuan menunggu maksimal 3', () {
      final ok = evaluatePendingQuota(2);
      expect(ok.isAllowed, isTrue);
      expect(ok.currentPending, 2);
      expect(ok.maxPending, kMaxPendingBorrowingsPerUser);

      final blocked = evaluatePendingQuota(3);
      expect(blocked.isAllowed, isFalse);
      expect(blocked.message, contains('Batas maksimal 3'));
    });

    test('isApprovedExpired mendeteksi jadwal disetujui yang lewat tanggal kembali', () {
      expect(isApprovedExpired(day(0), day(1)), isTrue);
      expect(isApprovedExpired(day(1), day(1)), isFalse);
      expect(isApprovedExpired(day(2), day(1)), isFalse);
    });
  });

  group('aset foto katalog', () {
    test('fallback foto aset bawaan resolvedImageUrl untuk 6 alat awal', () {
      final camera = InventoryItem.fromMap('cam1', {
        'nama_alat': 'Kamera Canon EOS M50',
        'kategori': 'Dokumentasi',
        'deskripsi': 'Kamera',
        'stok_total': 2,
        'stok_tersedia': 2,
        'kondisi': 'Baik',
        'image_url': null,
      });
      expect(camera.resolvedImageUrl, 'assets/images/kamera_canon_m50.jpg');
      expect(camera.hasImage, isTrue);

      final custom = InventoryItem.fromMap('cam2', {
        'nama_alat': 'Kamera Canon EOS M50',
        'kategori': 'Dokumentasi',
        'deskripsi': 'Kamera',
        'stok_total': 2,
        'stok_tersedia': 2,
        'kondisi': 'Baik',
        'image_url': 'https://example.com/custom.jpg',
      });
      expect(custom.resolvedImageUrl, 'https://example.com/custom.jpg');
    });

    test('validasi imageUrl menerima https, aset lokal, dan menolak skema aneh', () {
      expect(ItemService.isValidImageUrl(''), isTrue);
      expect(ItemService.isValidImageUrl('assets/images/kabel_rol_15m.jpg'), isTrue);
      expect(ItemService.isValidImageUrl('https://example.com/a.jpg'), isTrue);
      expect(ItemService.isValidImageUrl('ftp://example.com/a.jpg'), isFalse);
    });
  });
}
