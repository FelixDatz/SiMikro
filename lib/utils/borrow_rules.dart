/// Aturan bisnis murni (tanpa Firebase) agar mudah diuji dengan unit test.
library;

import 'date_formatter.dart';

/// Data minimum sebuah peminjaman yang sudah terjadwal.
class ReservedRange {
  const ReservedRange({
    required this.start,
    required this.end,
    required this.jumlah,
    this.isBorrowed = false,
  });

  final DateTime start;
  final DateTime end;
  final int jumlah;
  final bool isBorrowed;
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

int _dayIndex(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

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

/// Menghitung beban puncak (jumlah unit maksimal yang dipakai bersamaan pada
/// satu hari yang sama) dalam rentang [start]..[end] menggunakan sweep-line.
int peakConcurrentReserved({
  required DateTime start,
  required DateTime end,
  required Iterable<ReservedRange> existing,
  DateTime? today,
}) {
  final startIdx = _dayIndex(start);
  final endIdx = _dayIndex(end);
  if (endIdx < startIdx) return 0;

  final todayIdx = today != null ? _dayIndex(today) : null;
  var overdueBorrowed = 0;
  final events = <({int day, int delta})>[];

  for (final r in existing) {
    if (r.jumlah <= 0) continue;
    final rStartIdx = _dayIndex(r.start);
    final rEndIdx = _dayIndex(r.end);

    // Peminjaman yang masih berstatus `borrowed` tetapi sudah lewat tanggal
    // kembali belum diketahui kapan dikembalikan sehingga menahan stok riil.
    if (r.isBorrowed && todayIdx != null && rEndIdx < todayIdx) {
      overdueBorrowed += r.jumlah;
      continue;
    }

    if (rEndIdx < startIdx || rStartIdx > endIdx) continue;
    final clampedStart = rStartIdx < startIdx ? startIdx : rStartIdx;
    final clampedEnd = rEndIdx > endIdx ? endIdx : rEndIdx;
    events.add((day: clampedStart, delta: r.jumlah));
    events.add((day: clampedEnd + 1, delta: -r.jumlah));
  }

  events.sort((a, b) {
    final byDay = a.day.compareTo(b.day);
    if (byDay != 0) return byDay;
    // Proses pelepasan (-delta) sebelum peminjaman baru (+delta) di hari berikutnya.
    return a.delta.compareTo(b.delta);
  });

  var current = 0;
  var peak = 0;
  for (final event in events) {
    current += event.delta;
    if (current > peak) peak = current;
  }

  return peak + overdueBorrowed;
}

/// Validasi lengkap pengajuan peminjaman:
/// 1. alat memiliki unit layak pakai (tidak rusak total),
/// 2. jumlah minimal 1,
/// 3. tanggal kembali tidak sebelum tanggal pinjam,
/// 4. memperhitungkan stok fisik saat ini (untuk peminjaman mulai hari ini
///    atau defisit unit yang tidak dijelaskan oleh `borrowed` terjadwal),
/// 5. beban puncak unit yang sudah dipesan (approved/borrowed) pada hari yang
///    beririsan ditambah jumlah baru tidak melebihi kapasitas layak pakai.
ScheduleCheckResult evaluateBorrowRequest({
  required int stokTotal,
  required int stokTersedia,
  int stokRusak = 0,
  String kondisi = 'Baik',
  required int jumlah,
  required DateTime tanggalPinjam,
  required DateTime tanggalKembali,
  required Iterable<ReservedRange> existing,
  DateTime? now,
}) {
  final start = dateOnly(tanggalPinjam);
  final end = dateOnly(tanggalKembali);
  final today = dateOnly(now ?? DateTime.now());

  final safeTotal = stokTotal < 0 ? 0 : stokTotal;
  final safeDamaged = stokRusak.clamp(0, safeTotal);
  final allDamaged = kondisi == 'Rusak' && safeDamaged == 0;
  final usableTotal = allDamaged ? 0 : (safeTotal - safeDamaged);
  final safeAvailable = stokTersedia.clamp(0, usableTotal);

  var borrowedOut = 0;
  for (final r in existing) {
    if (r.isBorrowed && r.jumlah > 0) {
      borrowedOut += r.jumlah;
    }
  }

  // Defisit fisik yang tidak dijelaskan oleh peminjaman `borrowed` aktif.
  final unaccountedDeficit =
      (usableTotal - safeAvailable - borrowedOut).clamp(0, usableTotal);
  final effectiveCapacity = usableTotal - unaccountedDeficit;

  final reserved = peakConcurrentReserved(
    start: start,
    end: end,
    existing: existing,
    today: today,
  );

  final freeForSchedule = (effectiveCapacity - reserved).clamp(0, effectiveCapacity);
  final startsTodayOrEarlier = !start.isAfter(today);
  final maxAvailable = startsTodayOrEarlier && safeAvailable < freeForSchedule
      ? safeAvailable
      : freeForSchedule;

  if (usableTotal <= 0) {
    return ScheduleCheckResult(
      isValid: false,
      message: 'Alat sedang rusak / tidak ada unit layak pakai untuk dipinjam.',
      reservedOnRange: reserved,
      maxAvailableForRange: 0,
    );
  }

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

  if (startsTodayOrEarlier && jumlah > safeAvailable) {
    return ScheduleCheckResult(
      isValid: false,
      message:
          'Jumlah melebihi stok tersedia saat ini ($safeAvailable unit).',
      reservedOnRange: reserved,
      maxAvailableForRange: maxAvailable,
    );
  }

  if (jumlah > effectiveCapacity) {
    return ScheduleCheckResult(
      isValid: false,
      message:
          'Jumlah melebihi stok tersedia saat ini ($effectiveCapacity unit).',
      reservedOnRange: reserved,
      maxAvailableForRange: maxAvailable,
    );
  }

  if (reserved + jumlah > effectiveCapacity) {
    return ScheduleCheckResult(
      isValid: false,
      message:
          'Jadwal bentrok: hingga $reserved dari $effectiveCapacity unit sudah '
          'dipesan pada rentang tanggal tersebut. Maksimal $maxAvailable unit '
          'dapat diajukan.',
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

/// Menyesuaikan stok tersedia ketika stok total atau unit rusak diubah admin.
/// Unit yang sedang dipinjam dipertahankan, lalu hasilnya dibatasi pada
/// rentang 0..stokLayakBaru.
int adjustAvailableStock({
  required int oldTotal,
  required int oldAvailable,
  required int newTotal,
  int oldDamaged = 0,
  int newDamaged = 0,
}) {
  final oldUsable = (oldTotal - oldDamaged.clamp(0, oldTotal)).clamp(0, oldTotal);
  final outOnLoan = (oldUsable - oldAvailable).clamp(0, oldUsable);
  final newUsable = (newTotal - newDamaged.clamp(0, newTotal)).clamp(0, newTotal);
  return (newUsable - outOnLoan).clamp(0, newUsable);
}

/// Stok setelah pengembalian, tidak pernah melebihi stok layak pakai.
int restoreStock({
  required int stokTersedia,
  required int jumlah,
  required int stokTotal,
  int stokRusak = 0,
}) {
  final usable = (stokTotal - stokRusak.clamp(0, stokTotal)).clamp(0, stokTotal);
  final restored = stokTersedia + jumlah;
  return restored > usable ? usable : restored;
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

/// Batas maksimal pengajuan peminjaman berstatus `pending` per mahasiswa.
const int kMaxPendingBorrowingsPerUser = 3;

/// Hasil pengecekan kuota pengajuan `pending` mahasiswa.
class PendingQuotaResult {
  const PendingQuotaResult({
    required this.isAllowed,
    required this.currentPending,
    required this.maxPending,
    required this.message,
  });

  final bool isAllowed;
  final int currentPending;
  final int maxPending;
  final String message;
}

/// Mengevaluasi apakah mahasiswa masih boleh mengajukan peminjaman baru.
PendingQuotaResult evaluatePendingQuota(
  int currentPending, {
  int maxPending = kMaxPendingBorrowingsPerUser,
}) {
  final safeCurrent = currentPending < 0 ? 0 : currentPending;
  if (safeCurrent >= maxPending) {
    return PendingQuotaResult(
      isAllowed: false,
      currentPending: safeCurrent,
      maxPending: maxPending,
      message:
          'Batas maksimal $maxPending pengajuan berstatus Menunggu tercapai. '
          'Tunggu verifikasi admin atau batalkan pengajuan lama.',
    );
  }
  return PendingQuotaResult(
    isAllowed: true,
    currentPending: safeCurrent,
    maxPending: maxPending,
    message: 'Kuota pengajuan menunggu: $safeCurrent/$maxPending.',
  );
}

/// Benar jika pengajuan `approved` sudah melewati tanggal kembali tanpa serah terima.
bool isApprovedExpired(DateTime tanggalKembali, DateTime now) =>
    dateOnly(now).isAfter(dateOnly(tanggalKembali));

/// Tarif denda standar keterlambatan per hari per unit.
const int kLateFinePerDayPerUnit = 5000;

/// Tarif denda standar kerusakan ringan per unit.
const int kMinorDamageFinePerUnit = 25000;

/// Tarif denda standar kerusakan berat per unit.
const int kMajorDamageFinePerUnit = 100000;

/// Memformat angka rupiah dengan pemisah ribuan titik (contoh: `Rp25.000`).
String formatRupiah(int amount) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return negative ? '-Rp$buffer' : 'Rp$buffer';
}

/// Denda kerusakan bawaan berdasarkan kondisi kembali & jumlah unit.
int defaultDamageFine(String kondisiKembali, int jumlah) {
  final qty = jumlah < 1 ? 1 : jumlah;
  if (kondisiKembali == 'Rusak Ringan') {
    return kMinorDamageFinePerUnit * qty;
  }
  if (kondisiKembali == 'Rusak') {
    return kMajorDamageFinePerUnit * qty;
  }
  return 0;
}

/// Rincian hasil kalkulasi denda pengembalian alat.
class FineCalculation {
  const FineCalculation({
    required this.overdueDays,
    required this.lateFine,
    required this.damageFine,
  });

  final int overdueDays;
  final int lateFine;
  final int damageFine;

  int get totalFine => lateFine + damageFine;
  bool get hasFine => totalFine > 0;

  String get summaryReason {
    if (lateFine > 0 && damageFine > 0) {
      return 'Terlambat $overdueDays hari & kerusakan alat';
    }
    if (lateFine > 0) {
      return 'Terlambat $overdueDays hari';
    }
    if (damageFine > 0) {
      return 'Kerusakan alat';
    }
    return 'Tanpa denda';
  }
}

/// Menghitung denda keterlambatan dan kerusakan saat alat dikembalikan.
FineCalculation calculateReturnFine({
  required DateTime tanggalKembali,
  required int jumlah,
  required String kondisiKembali,
  DateTime? returnedAt,
  int? customDamageFine,
}) {
  final qty = jumlah < 1 ? 1 : jumlah;
  final overdueDays = daysOverdue(tanggalKembali, returnedAt ?? DateTime.now());
  final lateFine = overdueDays * qty * kLateFinePerDayPerUnit;
  final damageFine = customDamageFine != null
      ? (customDamageFine < 0 ? 0 : customDamageFine)
      : defaultDamageFine(kondisiKembali, qty);
  return FineCalculation(
    overdueDays: overdueDays,
    lateFine: lateFine,
    damageFine: damageFine,
  );
}
