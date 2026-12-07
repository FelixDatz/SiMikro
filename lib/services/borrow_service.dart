import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../utils/borrow_rules.dart';
import '../utils/date_formatter.dart';

/// CRUD & siklus hidup koleksi `borrowings` serta sinkronisasi jadwal di `items`.
class BorrowService {
  BorrowService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  static const int defaultStudentPageSize = 20;
  static const int defaultAdminPageSize = 25;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _borrowings =>
      _db.collection('borrowings');

  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection('items');

  bool _isMissingIndexError(Object error) {
    if (error is FirebaseException && error.code == 'failed-precondition') {
      return true;
    }
    final text = error.toString().toLowerCase();
    return text.contains('failed-precondition') ||
        text.contains('requires an index');
  }

  List<BorrowingRecord> _sortNewest(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs.map(BorrowingRecord.fromDoc).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Stream<T> _withIndexFallback<T>({
    required Stream<T> Function() indexedStream,
    required Stream<T> Function() fallbackStream,
  }) {
    late final StreamController<T> controller;
    StreamSubscription<T>? activeSub;
    var switchedToFallback = false;

    void listenFallback() {
      activeSub = fallbackStream().listen(
        (data) {
          if (!controller.isClosed) controller.add(data);
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!controller.isClosed) controller.addError(error, stackTrace);
        },
        onDone: () {
          if (!controller.isClosed) controller.close();
        },
      );
    }

    controller = StreamController<T>(
      onListen: () {
        activeSub = indexedStream().listen(
          (data) {
            if (!controller.isClosed) controller.add(data);
          },
          onError: (Object error, StackTrace stackTrace) async {
            if (!switchedToFallback && _isMissingIndexError(error)) {
              switchedToFallback = true;
              debugPrint(
                'Indeks Firestore belum tersedia, beralih ke fallback klien: $error',
              );
              await activeSub?.cancel();
              if (!controller.isClosed) {
                listenFallback();
              }
              return;
            }
            if (!controller.isClosed) controller.addError(error, stackTrace);
          },
          onDone: () {
            if (!switchedToFallback && !controller.isClosed) {
              controller.close();
            }
          },
        );
      },
      onCancel: () => activeSub?.cancel(),
    );

    return controller.stream;
  }

  /// READ (mahasiswa): peminjaman milik user, terpaginasi terbaru di atas.
  /// Memakai fallback pengurutan klien jika indeks komposit belum di-deploy.
  Stream<List<BorrowingRecord>> userBorrowingsStream(
    String uid, {
    int limit = defaultStudentPageSize,
  }) {
    return _withIndexFallback(
      indexedStream: () => _borrowings
          .where('user_id', isEqualTo: uid)
          .orderBy('created_at', descending: true)
          .limit(limit)
          .snapshots()
          .map((snap) => snap.docs.map(BorrowingRecord.fromDoc).toList()),
      fallbackStream: () => _borrowings
          .where('user_id', isEqualTo: uid)
          .limit(limit)
          .snapshots()
          .map(_sortNewest),
    );
  }

  /// READ (admin): seluruh peminjaman, terpaginasi terbaru di atas.
  Stream<List<BorrowingRecord>> allBorrowingsStream({
    int limit = defaultAdminPageSize,
  }) {
    return _borrowings
        .orderBy('created_at', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(BorrowingRecord.fromDoc).toList());
  }

  /// READ (mahasiswa): jumlah pengajuan berstatus `pending` secara real-time.
  /// Memakai fallback filter klien jika indeks komposit belum di-deploy.
  Stream<int> userPendingCountStream(String uid) {
    return _withIndexFallback(
      indexedStream: () => _borrowings
          .where('user_id', isEqualTo: uid)
          .where('status', isEqualTo: BorrowingStatus.pending.firestoreValue)
          .snapshots()
          .map((snap) => snap.docs.length),
      fallbackStream: () => _borrowings
          .where('user_id', isEqualTo: uid)
          .snapshots()
          .map(
            (snap) => snap.docs
                .where(
                  (d) =>
                      d.data()['status'] ==
                      BorrowingStatus.pending.firestoreValue,
                )
                .length,
          ),
    );
  }

  /// READ: jadwal aktif (approved/borrowed) suatu alat dari `items/{itemId}`
  /// sehingga tidak mengekspos data pribadi peminjam lain.
  Stream<List<ItemScheduleEntry>> activeScheduleStream(String itemId) {
    return _items.doc(itemId).snapshots().map((doc) {
      if (!doc.exists) return const <ItemScheduleEntry>[];
      return InventoryItem.fromDoc(doc).scheduleList;
    });
  }

  Future<List<BorrowingRecord>> _legacyActiveSchedule(String itemId) async {
    final snap = await _borrowings
        .where('item_id', isEqualTo: itemId)
        .where('status', whereIn: ['approved', 'borrowed'])
        .get();
    return snap.docs.map(BorrowingRecord.fromDoc).toList();
  }

  /// Cek stok & bentrok jadwal berdasarkan dokumen item terbaru.
  Future<ScheduleCheckResult> checkSchedule({
    required InventoryItem item,
    required int jumlah,
    required DateTime tanggalPinjam,
    required DateTime tanggalKembali,
    String? excludeBorrowId,
  }) async {
    final itemSnap = await _items.doc(item.id).get();
    final fresh = itemSnap.exists ? InventoryItem.fromDoc(itemSnap) : item;
    return evaluateBorrowRequest(
      stokTotal: fresh.stokTotal,
      stokTersedia: fresh.stokTersedia,
      stokRusak: fresh.stokRusak,
      kondisi: fresh.kondisi,
      jumlah: jumlah,
      tanggalPinjam: tanggalPinjam,
      tanggalKembali: tanggalKembali,
      existing: fresh.activeSchedules.values
          .where((s) => s.id != excludeBorrowId)
          .map((s) => s.toReservedRange()),
    );
  }

  /// CREATE: pengajuan baru berstatus `pending` setelah semua validasi & kuota lolos.
  Future<void> createBorrowing({
    required UserModel user,
    required String itemId,
    required int jumlah,
    required DateTime tanggalPinjam,
    required DateTime tanggalKembali,
    required String alasan,
    int maxPending = kMaxPendingBorrowingsPerUser,
  }) async {
    final reason = alasan.trim();
    if (reason.length < 5) {
      throw const BorrowFailure('Alasan peminjaman minimal 5 karakter.');
    }

    int pendingCount;
    try {
      final pendingSnap = await _borrowings
          .where('user_id', isEqualTo: user.id)
          .where('status', isEqualTo: BorrowingStatus.pending.firestoreValue)
          .get();
      pendingCount = pendingSnap.docs.length;
    } catch (e) {
      if (!_isMissingIndexError(e)) rethrow;
      final userSnap = await _borrowings
          .where('user_id', isEqualTo: user.id)
          .get();
      pendingCount = userSnap.docs
          .where(
            (d) => d.data()['status'] == BorrowingStatus.pending.firestoreValue,
          )
          .length;
    }
    final quota = evaluatePendingQuota(
      pendingCount,
      maxPending: maxPending,
    );
    if (!quota.isAllowed) throw BorrowFailure(quota.message);

    final itemSnap = await _items.doc(itemId).get();
    if (!itemSnap.exists) {
      throw const BorrowFailure('Alat tidak ditemukan.');
    }
    final item = InventoryItem.fromDoc(itemSnap);
    if (item.isArchived) {
      throw const BorrowFailure('Alat ini sudah diarsipkan dari inventaris.');
    }

    final check = evaluateBorrowRequest(
      stokTotal: item.stokTotal,
      stokTersedia: item.stokTersedia,
      stokRusak: item.stokRusak,
      kondisi: item.kondisi,
      jumlah: jumlah,
      tanggalPinjam: tanggalPinjam,
      tanggalKembali: tanggalKembali,
      existing: item.activeSchedules.values.map((s) => s.toReservedRange()),
    );
    if (!check.isValid) throw BorrowFailure(check.message);

    await _borrowings.add({
      'user_id': user.id,
      'nama_peminjam': user.nama,
      'nim': user.nim,
      'item_id': item.id,
      'nama_alat': item.namaAlat,
      'jumlah': jumlah,
      'tanggal_pinjam': dateToUtcNoonTimestamp(tanggalPinjam),
      'tanggal_kembali': dateToUtcNoonTimestamp(tanggalKembali),
      'tanggal_dikembalikan': null,
      'alasan': reason,
      'status': BorrowingStatus.pending.firestoreValue,
      'catatan_admin': null,
      'catatan_persetujuan': null,
      'catatan_serah_terima': null,
      'catatan_pengembalian': null,
      'kondisi_kembali': null,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  /// UPDATE (mahasiswa): batalkan pengajuan yang masih pending secara atomik.
  Future<void> cancelBorrowing(String borrowId, {String? userId}) async {
    final ref = _borrowings.doc(borrowId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        throw const BorrowFailure('Transaksi tidak ditemukan.');
      }
      final data = snap.data() ?? const <String, dynamic>{};
      if (userId != null && data['user_id'] != userId) {
        throw const BorrowFailure(
          'Anda tidak berhak membatalkan pengajuan ini.',
        );
      }
      if (data['status'] != BorrowingStatus.pending.firestoreValue) {
        throw const BorrowFailure(
          'Hanya pengajuan berstatus Menunggu yang dapat dibatalkan.',
        );
      }
      tx.update(ref, {'status': BorrowingStatus.cancelled.firestoreValue});
    });
  }

  /// ADMIN: pending -> approved secara atomik pada dokumen item & borrowing
  /// untuk mencegah double-booking saat persetujuan bersamaan.
  Future<void> approveBorrowing(BorrowingRecord record, {String? note}) async {
    final legacyActive = await _legacyActiveSchedule(record.itemId);
    final itemRef = _items.doc(record.itemId);
    final borrowRef = _borrowings.doc(record.id);
    final cleanedNote = _cleanNote(note);

    await _db.runTransaction((tx) async {
      final borrowSnap = await tx.get(borrowRef);
      if (!borrowSnap.exists) {
        throw const BorrowFailure('Transaksi tidak ditemukan.');
      }
      final currentBorrow = BorrowingRecord.fromDoc(borrowSnap);
      if (currentBorrow.status != BorrowingStatus.pending) {
        throw const BorrowFailure('Pengajuan ini sudah diproses.');
      }

      final itemSnap = await tx.get(itemRef);
      if (!itemSnap.exists) {
        throw const BorrowFailure('Data alat sudah tidak tersedia.');
      }
      final item = InventoryItem.fromDoc(itemSnap);
      if (item.isArchived) {
        throw const BorrowFailure('Alat ini sudah diarsipkan dari inventaris.');
      }

      // Gabungkan `active_schedules` pada item dengan data aktif lama (bila ada).
      final merged = <String, ItemScheduleEntry>{...item.activeSchedules};
      for (final legacy in legacyActive) {
        merged.putIfAbsent(
          legacy.id,
          () => ItemScheduleEntry(
            id: legacy.id,
            jumlah: legacy.jumlah,
            tanggalPinjam: legacy.tanggalPinjam,
            tanggalKembali: legacy.tanggalKembali,
            status: legacy.status,
          ),
        );
      }
      merged.remove(currentBorrow.id);

      final check = evaluateBorrowRequest(
        stokTotal: item.stokTotal,
        stokTersedia: item.stokTersedia,
        stokRusak: item.stokRusak,
        kondisi: item.kondisi,
        jumlah: currentBorrow.jumlah,
        tanggalPinjam: currentBorrow.tanggalPinjam,
        tanggalKembali: currentBorrow.tanggalKembali,
        existing: merged.values.map((s) => s.toReservedRange()),
      );
      if (!check.isValid) throw BorrowFailure(check.message);

      final approvedEntry = ItemScheduleEntry(
        id: currentBorrow.id,
        jumlah: currentBorrow.jumlah,
        tanggalPinjam: currentBorrow.tanggalPinjam,
        tanggalKembali: currentBorrow.tanggalKembali,
        status: BorrowingStatus.approved,
      );

      tx.update(itemRef, {
        'active_schedules.${currentBorrow.id}': approvedEntry.toMap(),
        'updated_at': FieldValue.serverTimestamp(),
      });
      tx.update(borrowRef, {
        'status': BorrowingStatus.approved.firestoreValue,
        'catatan_persetujuan': cleanedNote,
        'catatan_admin': cleanedNote,
      });
    });
  }

  /// ADMIN: pending -> rejected (alasan wajib).
  Future<void> rejectBorrowing(String borrowId, {required String note}) async {
    final reason = note.trim();
    if (reason.isEmpty) {
      throw const BorrowFailure('Alasan penolakan wajib diisi.');
    }
    final ref = _borrowings.doc(borrowId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        throw const BorrowFailure('Transaksi tidak ditemukan.');
      }
      if (snap.data()?['status'] != BorrowingStatus.pending.firestoreValue) {
        throw const BorrowFailure('Pengajuan ini sudah diproses.');
      }
      tx.update(ref, {
        'status': BorrowingStatus.rejected.firestoreValue,
        'catatan_persetujuan': reason,
        'catatan_admin': reason,
      });
    });
  }

  /// ADMIN: approved -> cancelled (untuk peminjam yang tidak mengambil alat / no-show).
  Future<void> cancelApprovedBorrowing(
    String borrowId, {
    required String note,
  }) async {
    final reason = note.trim();
    if (reason.isEmpty) {
      throw const BorrowFailure('Alasan pembatalan wajib diisi.');
    }
    final borrowRef = _borrowings.doc(borrowId);

    await _db.runTransaction((tx) async {
      final borrowSnap = await tx.get(borrowRef);
      if (!borrowSnap.exists) {
        throw const BorrowFailure('Transaksi tidak ditemukan.');
      }
      final record = BorrowingRecord.fromDoc(borrowSnap);
      if (record.status != BorrowingStatus.approved) {
        throw const BorrowFailure(
          'Pembatalan admin hanya untuk pengajuan berstatus Disetujui.',
        );
      }

      final itemRef = _items.doc(record.itemId);
      final itemSnap = await tx.get(itemRef);
      if (itemSnap.exists) {
        tx.update(itemRef, {
          'active_schedules.${record.id}': FieldValue.delete(),
          'updated_at': FieldValue.serverTimestamp(),
        });
      }

      tx.update(borrowRef, {
        'status': BorrowingStatus.cancelled.firestoreValue,
        'catatan_pengembalian': reason,
        'catatan_admin': reason,
      });
    });
  }

  /// ADMIN: membatalkan pengajuan `approved` yang telah melewati tanggal kembali
  /// tanpa serah terima (fallback klien untuk paket Spark selain Cloud Functions).
  Future<int> cancelExpiredApprovedBorrowings({DateTime? now}) async {
    final reference = now ?? DateTime.now();
    final snap = await _borrowings
        .where('status', isEqualTo: BorrowingStatus.approved.firestoreValue)
        .get();

    var cancelledCount = 0;
    for (final doc in snap.docs) {
      final record = BorrowingRecord.fromDoc(doc);
      if (!isApprovedExpired(record.tanggalKembali, reference)) continue;
      await cancelApprovedBorrowing(
        record.id,
        note:
            'Dibatalkan otomatis karena melewati tanggal kembali tanpa serah terima.',
      );
      cancelledCount++;
    }
    return cancelledCount;
  }

  /// ADMIN: approved -> borrowed. Mengurangi stok_tersedia dalam transaksi.
  Future<void> handOver(String borrowId, {String? note}) async {
    final borrowRef = _borrowings.doc(borrowId);
    await _db.runTransaction((tx) async {
      final borrowSnap = await tx.get(borrowRef);
      if (!borrowSnap.exists) {
        throw const BorrowFailure('Transaksi tidak ditemukan.');
      }
      final record = BorrowingRecord.fromDoc(borrowSnap);
      if (record.status != BorrowingStatus.approved) {
        throw const BorrowFailure(
          'Serah terima hanya untuk pengajuan yang sudah disetujui.',
        );
      }
      final itemRef = _items.doc(record.itemId);
      final itemSnap = await tx.get(itemRef);
      if (!itemSnap.exists) {
        throw const BorrowFailure('Data alat tidak ditemukan.');
      }
      final item = InventoryItem.fromDoc(itemSnap);
      if (item.stokTersedia < record.jumlah) {
        throw BorrowFailure(
          'Stok tersedia (${item.stokTersedia} unit) tidak cukup untuk '
          'menyerahkan ${record.jumlah} unit.',
        );
      }

      final borrowedEntry = ItemScheduleEntry(
        id: record.id,
        jumlah: record.jumlah,
        tanggalPinjam: record.tanggalPinjam,
        tanggalKembali: record.tanggalKembali,
        status: BorrowingStatus.borrowed,
      );

      tx.update(itemRef, {
        'stok_tersedia': item.stokTersedia - record.jumlah,
        'active_schedules.${record.id}': borrowedEntry.toMap(),
        'updated_at': FieldValue.serverTimestamp(),
      });
      final update = <String, dynamic>{
        'status': BorrowingStatus.borrowed.firestoreValue,
      };
      final cleaned = _cleanNote(note);
      if (cleaned != null) {
        update['catatan_serah_terima'] = cleaned;
        update['catatan_admin'] = cleaned;
      }
      tx.update(borrowRef, update);
    });
  }

  /// ADMIN: borrowed -> returned. Mengembalikan stok layak pakai, mencatat
  /// unit rusak (jika ada), menghitung denda keterlambatan/kerusakan, dan
  /// menghapus jadwal aktif pada item.
  Future<void> returnItem(
    String borrowId, {
    required String kondisiKembali,
    String? note,
    int? dendaTerlambat,
    int? dendaKerusakan,
    bool dendaLunas = false,
    DateTime? returnedAt,
  }) async {
    final borrowRef = _borrowings.doc(borrowId);
    await _db.runTransaction((tx) async {
      final borrowSnap = await tx.get(borrowRef);
      if (!borrowSnap.exists) {
        throw const BorrowFailure('Transaksi tidak ditemukan.');
      }
      final record = BorrowingRecord.fromDoc(borrowSnap);
      if (record.status != BorrowingStatus.borrowed) {
        throw const BorrowFailure(
          'Pengembalian hanya untuk alat yang sedang dipinjam.',
        );
      }
      final itemRef = _items.doc(record.itemId);
      final itemSnap = await tx.get(itemRef);

      if (itemSnap.exists) {
        final item = InventoryItem.fromDoc(itemSnap);
        final isDamaged = kondisiKembali == 'Rusak';
        final newDamaged = isDamaged
            ? (item.stokRusak + record.jumlah).clamp(0, item.stokTotal)
            : item.stokRusak;
        final newUsable = item.stokTotal - newDamaged;
        final newAvailable = isDamaged
            ? item.stokTersedia.clamp(0, newUsable)
            : restoreStock(
                stokTersedia: item.stokTersedia,
                jumlah: record.jumlah,
                stokTotal: item.stokTotal,
                stokRusak: newDamaged,
              );
        final newCondition = isDamaged
            ? (newDamaged >= item.stokTotal
                  ? 'Rusak'
                  : worseCondition(item.kondisi, 'Rusak Ringan'))
            : worseCondition(item.kondisi, kondisiKembali);

        tx.update(itemRef, {
          'stok_tersedia': newAvailable,
          'stok_rusak': newDamaged,
          'kondisi': newCondition,
          'active_schedules.${record.id}': FieldValue.delete(),
          'updated_at': FieldValue.serverTimestamp(),
        });
      }

      final autoFine = calculateReturnFine(
        tanggalKembali: record.tanggalKembali,
        jumlah: record.jumlah,
        kondisiKembali: kondisiKembali,
        returnedAt: returnedAt,
        customDamageFine: dendaKerusakan,
      );
      final lateFine = (dendaTerlambat ?? autoFine.lateFine).clamp(
        0,
        100000000,
      );
      final damageFine = (dendaKerusakan ?? autoFine.damageFine).clamp(
        0,
        100000000,
      );
      final totalFine = lateFine + damageFine;
      final isPaid = totalFine == 0 ? true : dendaLunas;

      final update = <String, dynamic>{
        'status': BorrowingStatus.returned.firestoreValue,
        'kondisi_kembali': kondisiKembali,
        'tanggal_dikembalikan': FieldValue.serverTimestamp(),
        'hari_terlambat': autoFine.overdueDays,
        'denda_terlambat': lateFine,
        'denda_kerusakan': damageFine,
        'total_denda': totalFine,
        'denda_lunas': isPaid,
        'tanggal_bayar_denda':
            (totalFine > 0 && isPaid) ? FieldValue.serverTimestamp() : null,
      };
      final cleaned = _cleanNote(note);
      if (cleaned != null) {
        update['catatan_pengembalian'] = cleaned;
        update['catatan_admin'] = cleaned;
      }
      tx.update(borrowRef, update);
    });
  }

  /// ADMIN: menandai denda keterlambatan/kerusakan sudah dibayar lunas.
  Future<void> markFinePaid(String borrowId) async {
    final borrowRef = _borrowings.doc(borrowId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(borrowRef);
      if (!snap.exists) {
        throw const BorrowFailure('Transaksi tidak ditemukan.');
      }
      final record = BorrowingRecord.fromDoc(snap);
      if (record.status != BorrowingStatus.returned) {
        throw const BorrowFailure(
          'Pelunasan denda hanya untuk alat yang sudah dikembalikan.',
        );
      }
      if (record.totalDenda <= 0) {
        throw const BorrowFailure('Transaksi ini tidak memiliki denda.');
      }
      if (record.dendaLunas) {
        throw const BorrowFailure('Denda transaksi ini sudah lunas.');
      }
      tx.update(borrowRef, {
        'denda_lunas': true,
        'tanggal_bayar_denda': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Sinkronisasi idempoten `items/{itemId}.active_schedules` dari data
  /// `borrowings` yang berstatus `approved`/`borrowed` (migrasi data lama).
  Future<void> syncActiveSchedules({
    required List<InventoryItem> items,
    required List<BorrowingRecord> borrowings,
  }) async {
    final desiredByItem = <String, Map<String, ItemScheduleEntry>>{};
    for (final b in borrowings) {
      if (!b.status.reservesStock) continue;
      desiredByItem.putIfAbsent(b.itemId, () => {})[b.id] = ItemScheduleEntry(
        id: b.id,
        jumlah: b.jumlah,
        tanggalPinjam: b.tanggalPinjam,
        tanggalKembali: b.tanggalKembali,
        status: b.status,
      );
    }

    final batch = _db.batch();
    var updates = 0;

    for (final item in items) {
      final desired = desiredByItem[item.id] ?? const {};
      if (_schedulesEqual(item.activeSchedules, desired)) continue;
      batch.update(_items.doc(item.id), {
        'active_schedules': {
          for (final entry in desired.entries) entry.key: entry.value.toMap(),
        },
        'updated_at': FieldValue.serverTimestamp(),
      });
      updates++;
    }

    if (updates > 0) await batch.commit();
  }

  bool _schedulesEqual(
    Map<String, ItemScheduleEntry> a,
    Map<String, ItemScheduleEntry> b,
  ) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      final left = a[key];
      final right = b[key];
      if (right == null || left == null) return false;
      if (left.jumlah != right.jumlah ||
          left.status != right.status ||
          left.tanggalPinjam != right.tanggalPinjam ||
          left.tanggalKembali != right.tanggalKembali) {
        return false;
      }
    }
    return true;
  }

  String? _cleanNote(String? note) {
    final text = note?.trim() ?? '';
    return text.isEmpty ? null : text;
  }
}

class BorrowFailure implements Exception {
  const BorrowFailure(this.message);
  final String message;

  @override
  String toString() => message;
}
