import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../utils/borrow_rules.dart';
import '../utils/date_formatter.dart';

/// CRUD & siklus hidup koleksi `borrowings`.
class BorrowService {
  BorrowService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _borrowings =>
      _db.collection('borrowings');

  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection('items');

  List<BorrowingRecord> _sortNewest(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs.map(BorrowingRecord.fromDoc).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// READ (mahasiswa): peminjaman milik user, terbaru di atas.
  /// Pengurutan `created_at desc` dilakukan di sisi klien supaya tidak
  /// memerlukan composite index (user_id + created_at) di Firestore.
  Stream<List<BorrowingRecord>> userBorrowingsStream(String uid) {
    return _borrowings
        .where('user_id', isEqualTo: uid)
        .snapshots()
        .map(_sortNewest);
  }

  /// READ (admin): seluruh peminjaman, terbaru di atas.
  Stream<List<BorrowingRecord>> allBorrowingsStream() {
    return _borrowings
        .orderBy('created_at', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(BorrowingRecord.fromDoc).toList());
  }

  /// READ: jadwal aktif (approved/borrowed) suatu alat, real-time.
  Stream<List<BorrowingRecord>> activeScheduleStream(String itemId) {
    return _borrowings
        .where('item_id', isEqualTo: itemId)
        .where('status', whereIn: ['approved', 'borrowed'])
        .snapshots()
        .map(_sortNewest);
  }

  Future<List<BorrowingRecord>> _activeSchedule(String itemId) async {
    final snap = await _borrowings
        .where('item_id', isEqualTo: itemId)
        .where('status', whereIn: ['approved', 'borrowed'])
        .get();
    return snap.docs.map(BorrowingRecord.fromDoc).toList();
  }

  /// Cek stok & bentrok jadwal berdasarkan data Firestore terbaru.
  Future<ScheduleCheckResult> checkSchedule({
    required InventoryItem item,
    required int jumlah,
    required DateTime tanggalPinjam,
    required DateTime tanggalKembali,
    String? excludeBorrowId,
  }) async {
    final schedule = await _activeSchedule(item.id);
    return evaluateBorrowRequest(
      stokTotal: item.stokTotal,
      stokTersedia: item.stokTersedia,
      jumlah: jumlah,
      tanggalPinjam: tanggalPinjam,
      tanggalKembali: tanggalKembali,
      existing: schedule.where((b) => b.id != excludeBorrowId).map(
            (b) => ReservedRange(
              start: b.tanggalPinjam,
              end: b.tanggalKembali,
              jumlah: b.jumlah,
            ),
          ),
    );
  }

  /// CREATE: pengajuan baru berstatus `pending` setelah semua validasi lolos.
  Future<void> createBorrowing({
    required UserModel user,
    required String itemId,
    required int jumlah,
    required DateTime tanggalPinjam,
    required DateTime tanggalKembali,
    required String alasan,
  }) async {
    final reason = alasan.trim();
    if (reason.length < 5) {
      throw const BorrowFailure('Alasan peminjaman minimal 5 karakter.');
    }

    final itemSnap = await _items.doc(itemId).get();
    if (!itemSnap.exists) {
      throw const BorrowFailure('Alat tidak ditemukan.');
    }
    final item = InventoryItem.fromDoc(itemSnap);

    final check = await checkSchedule(
      item: item,
      jumlah: jumlah,
      tanggalPinjam: tanggalPinjam,
      tanggalKembali: tanggalKembali,
    );
    if (!check.isValid) throw BorrowFailure(check.message);

    await _borrowings.add({
      'user_id': user.id,
      'nama_peminjam': user.nama,
      'nim': user.nim,
      'item_id': item.id,
      'nama_alat': item.namaAlat,
      'jumlah': jumlah,
      'tanggal_pinjam': Timestamp.fromDate(dateOnly(tanggalPinjam)),
      'tanggal_kembali': Timestamp.fromDate(dateOnly(tanggalKembali)),
      'tanggal_dikembalikan': null,
      'alasan': reason,
      'status': BorrowingStatus.pending.firestoreValue,
      'catatan_admin': null,
      'kondisi_kembali': null,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  /// UPDATE (mahasiswa): batalkan pengajuan yang masih pending.
  Future<void> cancelBorrowing(String borrowId) async {
    final ref = _borrowings.doc(borrowId);
    final snap = await ref.get();
    if (!snap.exists) throw const BorrowFailure('Transaksi tidak ditemukan.');
    if (snap.data()?['status'] != 'pending') {
      throw const BorrowFailure(
        'Hanya pengajuan berstatus Menunggu yang dapat dibatalkan.',
      );
    }
    await ref.update({'status': BorrowingStatus.cancelled.firestoreValue});
  }

  /// ADMIN: pending -> approved. Jadwal dicek ulang agar tidak terjadi
  /// double-booking antar pengajuan yang masuk bersamaan.
  Future<void> approveBorrowing(BorrowingRecord record, {String? note}) async {
    final itemSnap = await _items.doc(record.itemId).get();
    if (!itemSnap.exists) {
      throw const BorrowFailure('Data alat sudah tidak tersedia.');
    }
    final item = InventoryItem.fromDoc(itemSnap);
    final schedule = await _activeSchedule(record.itemId);
    final check = evaluateBorrowRequest(
      stokTotal: item.stokTotal,
      // Saat persetujuan, batasnya stok total pada rentang tanggal itu.
      stokTersedia: item.stokTotal,
      jumlah: record.jumlah,
      tanggalPinjam: record.tanggalPinjam,
      tanggalKembali: record.tanggalKembali,
      existing: schedule.where((b) => b.id != record.id).map(
            (b) => ReservedRange(
              start: b.tanggalPinjam,
              end: b.tanggalKembali,
              jumlah: b.jumlah,
            ),
          ),
    );
    if (!check.isValid) throw BorrowFailure(check.message);

    final ref = _borrowings.doc(record.id);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.data()?['status'] != 'pending') {
        throw const BorrowFailure('Pengajuan ini sudah diproses.');
      }
      tx.update(ref, {
        'status': BorrowingStatus.approved.firestoreValue,
        'catatan_admin': _cleanNote(note),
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
      if (snap.data()?['status'] != 'pending') {
        throw const BorrowFailure('Pengajuan ini sudah diproses.');
      }
      tx.update(ref, {
        'status': BorrowingStatus.rejected.firestoreValue,
        'catatan_admin': reason,
      });
    });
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
      tx.update(itemRef, {
        'stok_tersedia': item.stokTersedia - record.jumlah,
        'updated_at': FieldValue.serverTimestamp(),
      });
      final update = <String, dynamic>{
        'status': BorrowingStatus.borrowed.firestoreValue,
      };
      final cleaned = _cleanNote(note);
      if (cleaned != null) update['catatan_admin'] = cleaned;
      tx.update(borrowRef, update);
    });
  }

  /// ADMIN: borrowed -> returned. Mengembalikan stok & mencatat kondisi.
  Future<void> returnItem(
    String borrowId, {
    required String kondisiKembali,
    String? note,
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
        tx.update(itemRef, {
          'stok_tersedia': restoreStock(
            stokTersedia: item.stokTersedia,
            jumlah: record.jumlah,
            stokTotal: item.stokTotal,
          ),
          'kondisi': worseCondition(item.kondisi, kondisiKembali),
          'updated_at': FieldValue.serverTimestamp(),
        });
      }

      final update = <String, dynamic>{
        'status': BorrowingStatus.returned.firestoreValue,
        'kondisi_kembali': kondisiKembali,
        'tanggal_dikembalikan': Timestamp.now(),
      };
      final cleaned = _cleanNote(note);
      if (cleaned != null) update['catatan_admin'] = cleaned;
      tx.update(borrowRef, update);
    });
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
