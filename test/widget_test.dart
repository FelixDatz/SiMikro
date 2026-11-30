import 'package:flutter_test/flutter_test.dart';
import 'package:simikro/utils/borrow_rules.dart';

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
      );
      expect(result.isValid, isTrue);
    });
  });

  group('stok', () {
    test('penyesuaian stok tersedia saat stok total diubah', () {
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
    });

    test('pengembalian tidak membuat stok melebihi stok total', () {
      expect(restoreStock(stokTersedia: 2, jumlah: 1, stokTotal: 4), 3);
      expect(restoreStock(stokTersedia: 4, jumlah: 2, stokTotal: 4), 4);
    });
  });

  group('keterlambatan & kondisi', () {
    test('hitung hari terlambat', () {
      expect(daysOverdue(day(0), day(3)), 3);
      expect(daysOverdue(day(3), day(0)), 0);
      expect(daysOverdue(day(0), day(0)), 0);
    });

    test('kondisi terburuk dipakai setelah pengembalian', () {
      expect(worseCondition('Baik', 'Rusak Ringan'), 'Rusak Ringan');
      expect(worseCondition('Rusak', 'Baik'), 'Rusak');
    });
  });
}
