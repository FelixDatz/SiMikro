/// Aturan bisnis murni (tanpa Firebase) agar mudah diuji dengan unit test.
library;

import 'date_formatter.dart';

/// Data minimum sebuah peminjaman yang sudah terjadwal.
class ReservedRange {
  const ReservedRange({
    required this.start,
    required this.end,
    required this.jumlah,
  });

  final DateTime start;
  final DateTime end;
  final int jumlah;
}

/// Hasil pengecekan jadwal & stok untuk form peminjaman.
class ScheduleCheckResult {
  const ScheduleCheckResult({
    required this.isValid,
    required this.message,
    required this.reservedOnRange,
    required this.maxAvailableForRange,
  });

  final bool isValid;
  final String message;
  final int reservedOnRange;
  final int maxAvailableForRange;
}

/// Dua rentang tanggal beririsan jika
/// `a.start <= b.end` dan `a.end >= b.start` (inklusif, per hari).
bool rangesOverlap(
  DateTime aStart,
  DateTime aEnd,
  DateTime bStart,
  DateTime bEnd,
) {
  final startA = dateOnly(aStart);
  final endA = dateOnly(aEnd);
  final startB = dateOnly(bStart);
  final endB = dateOnly(bEnd);
  return !startA.isAfter(endB) && !endA.isBefore(startB);
}

/// Validasi lengkap pengajuan peminjaman:
/// 1. jumlah minimal 1,
/// 2. tanggal kembali tidak sebelum tanggal pinjam,
/// 3. jumlah <= stok tersedia,
/// 4. unit yang sudah dipesan (approved/borrowed) pada rentang beririsan
///    ditambah jumlah baru tidak melebihi stok total.
ScheduleCheckResult evaluateBorrowRequest({
  required int stokTotal,
  required int stokTersedia,
  required int jumlah,
  required DateTime tanggalPinjam,
  required DateTime tanggalKembali,
  required Iterable<ReservedRange> existing,
}) {
  final start = dateOnly(tanggalPinjam);
  final end = dateOnly(tanggalKembali);

  var reserved = 0;
  for (final r in existing) {
    if (rangesOverlap(r.start, r.end, start, end)) {
      reserved += r.jumlah;
    }
  }

  final freeForSchedule = (stokTotal - reserved).clamp(0, stokTotal);
  final maxAvailable =
      freeForSchedule < stokTersedia ? freeForSchedule : stokTersedia;

  if (jumlah <= 0) {
    return ScheduleCheckResult(
      isValid: false,
      message: 'Jumlah peminjaman minimal 1 unit.',
      reservedOnRange: reserved,
      maxAvailableForRange: maxAvailable,
    );
  }

  if (end.isBefore(start)) {
    return ScheduleCheckResult(
      isValid: false,
      message: 'Tanggal kembali tidak boleh lebih awal dari tanggal pinjam.',
      reservedOnRange: reserved,
      maxAvailableForRange: maxAvailable,
    );
  }

  if (jumlah > stokTersedia) {
    return ScheduleCheckResult(
      isValid: false,
      message:
          'Jumlah melebihi stok tersedia saat ini ($stokTersedia unit).',
      reservedOnRange: reserved,
      maxAvailableForRange: maxAvailable,
    );
  }

  if (reserved + jumlah > stokTotal) {
    return ScheduleCheckResult(
      isValid: false,
      message:
          'Jadwal bentrok: $reserved dari $stokTotal unit sudah dipesan pada '
          'rentang tanggal tersebut. Maksimal $maxAvailable unit dapat diajukan.',
      reservedOnRange: reserved,
      maxAvailableForRange: maxAvailable,
    );
  }

  return ScheduleCheckResult(
    isValid: true,
    message:
        'Jadwal tersedia: $maxAvailable unit dapat dipinjam pada rentang ini.',
    reservedOnRange: reserved,
    maxAvailableForRange: maxAvailable,
  );
}

/// Menyesuaikan stok tersedia ketika stok total diubah admin.
/// Unit yang sedang dipinjam (total lama - tersedia lama) dipertahankan,
/// lalu hasilnya dibatasi pada rentang 0..stokTotalBaru.
int adjustAvailableStock({
  required int oldTotal,
  required int oldAvailable,
  required int newTotal,
}) {
  final outOnLoan = (oldTotal - oldAvailable).clamp(0, oldTotal);
  return (newTotal - outOnLoan).clamp(0, newTotal);
}

/// Stok setelah pengembalian, tidak pernah melebihi stok total.
int restoreStock({
  required int stokTersedia,
  required int jumlah,
  required int stokTotal,
}) {
  final restored = stokTersedia + jumlah;
  return restored > stokTotal ? stokTotal : restored;
}

/// Jumlah hari keterlambatan (0 jika belum lewat tanggal kembali).
int daysOverdue(DateTime tanggalKembali, DateTime now) {
  final diff = dateOnly(now).difference(dateOnly(tanggalKembali)).inDays;
  return diff > 0 ? diff : 0;
}

/// Kondisi alat setelah pengembalian: kondisi yang paling buruk dipakai.
String worseCondition(String current, String returned) {
  const rank = {'Baik': 0, 'Rusak Ringan': 1, 'Rusak': 2};
  final a = rank[current] ?? 0;
  final b = rank[returned] ?? 0;
  return b > a ? returned : current;
}
