import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/item_model.dart';
import '../utils/borrow_rules.dart';

/// CRUD koleksi `items`.
class ItemService {
  ItemService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection('items');

  CollectionReference<Map<String, dynamic>> get _borrowings =>
      _db.collection('borrowings');

  /// READ: seluruh item, real-time, urut nama.
  Stream<List<InventoryItem>> itemsStream() {
    return _items.orderBy('nama_alat').snapshots().map(
          (snap) => snap.docs.map(InventoryItem.fromDoc).toList(),
        );
  }

  /// READ: satu item, real-time (halaman detail).
  Stream<InventoryItem?> itemStream(String itemId) {
    return _items.doc(itemId).snapshots().map(
          (doc) => doc.exists ? InventoryItem.fromDoc(doc) : null,
        );
  }

  /// CREATE: stok_tersedia awal = stok_total.
  Future<void> addItem({
    required String namaAlat,
    required String kategori,
    required String deskripsi,
    required int stokTotal,
    required String kondisi,
    String? imageUrl,
  }) async {
    _validate(namaAlat: namaAlat, deskripsi: deskripsi, stokTotal: stokTotal);
    await _items.add({
      'nama_alat': namaAlat.trim(),
      'kategori': kategori,
      'deskripsi': deskripsi.trim(),
      'stok_total': stokTotal,
      'stok_tersedia': stokTotal,
      'kondisi': kondisi,
      'image_url': _cleanUrl(imageUrl),
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  /// UPDATE: detail alat dan penyesuaian stok dalam satu transaksi.
  /// Unit yang sedang dipinjam dipertahankan; stok total baru tidak boleh
  /// lebih kecil dari jumlah unit yang sedang dipinjam.
  Future<void> updateItem({
    required String itemId,
    required String namaAlat,
    required String kategori,
    required String deskripsi,
    required int stokTotal,
    required String kondisi,
    String? imageUrl,
  }) async {
    _validate(namaAlat: namaAlat, deskripsi: deskripsi, stokTotal: stokTotal);
    final ref = _items.doc(itemId);

    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        throw const ItemFailure('Data alat tidak ditemukan.');
      }
      final current = InventoryItem.fromDoc(snap);
      if (stokTotal < current.stokDipinjam) {
        throw ItemFailure(
          'Stok total tidak boleh kurang dari ${current.stokDipinjam} unit '
          'yang sedang dipinjam.',
        );
      }
      final newAvailable = adjustAvailableStock(
        oldTotal: current.stokTotal,
        oldAvailable: current.stokTersedia,
        newTotal: stokTotal,
      );
      tx.update(ref, {
        'nama_alat': namaAlat.trim(),
        'kategori': kategori,
        'deskripsi': deskripsi.trim(),
        'stok_total': stokTotal,
        'stok_tersedia': newAvailable,
        'kondisi': kondisi,
        'image_url': _cleanUrl(imageUrl),
        'updated_at': FieldValue.serverTimestamp(),
      });
    });
  }

  /// DELETE: ditolak bila masih ada peminjaman approved/borrowed.
  Future<void> deleteItem(String itemId) async {
    final active = await _borrowings
        .where('item_id', isEqualTo: itemId)
        .where('status', whereIn: ['approved', 'borrowed'])
        .limit(1)
        .get();
    if (active.docs.isNotEmpty) {
      throw const ItemFailure(
        'Alat tidak dapat dihapus karena masih memiliki peminjaman '
        'yang disetujui atau sedang dipinjam.',
      );
    }
    await _items.doc(itemId).delete();
  }

  /// SEEDER: mengisi inventaris awal HMP Mikroptik. Item yang namanya sudah
  /// ada dilewati sehingga aman dijalankan lebih dari sekali.
  /// Mengembalikan jumlah item yang baru ditambahkan.
  Future<int> seedInitialItems() async {
    final existing = await _items.get();
    final names = existing.docs
        .map((d) => (d.data()['nama_alat'] ?? '').toString().toLowerCase())
        .toSet();

    final batch = _db.batch();
    var added = 0;
    for (final seed in _seedData) {
      if (names.contains((seed['nama_alat'] as String).toLowerCase())) {
        continue;
      }
      batch.set(_items.doc(), {
        ...seed,
        'stok_tersedia': seed['stok_total'],
        'image_url': null,
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });
      added++;
    }
    if (added > 0) await batch.commit();
    return added;
  }

  static const List<Map<String, dynamic>> _seedData = [
    {
      'nama_alat': 'Proyektor Epson EB-X500',
      'kategori': 'Audio & Visual',
      'deskripsi':
          'Proyektor XGA 3600 lumens lengkap dengan kabel HDMI, VGA, dan tas pembawa.',
      'stok_total': 3,
      'kondisi': 'Baik',
    },
    {
      'nama_alat': 'Kamera Canon EOS M50',
      'kategori': 'Dokumentasi',
      'deskripsi':
          'Kamera mirrorless lensa kit 15-45mm, baterai cadangan, dan memori 64GB.',
      'stok_total': 2,
      'kondisi': 'Baik',
    },
    {
      'nama_alat': 'Tripod Takara Eco-193A',
      'kategori': 'Dokumentasi',
      'deskripsi':
          'Tripod aluminium tinggi maksimal 140 cm dengan quick release plate.',
      'stok_total': 4,
      'kondisi': 'Baik',
    },
    {
      'nama_alat': 'Mikrofon Wireless Shure',
      'kategori': 'Audio & Visual',
      'deskripsi':
          'Set mikrofon nirkabel dual-channel UHF beserta receiver dan adaptor daya.',
      'stok_total': 4,
      'kondisi': 'Baik',
    },
    {
      'nama_alat': 'Sound System Portabel',
      'kategori': 'Audio & Visual',
      'deskripsi':
          'Speaker aktif portabel 15 inci dengan baterai internal untuk seminar dan kegiatan outdoor.',
      'stok_total': 2,
      'kondisi': 'Baik',
    },
    {
      'nama_alat': 'Kabel Rol 15M',
      'kategori': 'Perlengkapan',
      'deskripsi':
          'Kabel rol 15 meter 4 lubang stopkontak dengan pengaman beban lebih.',
      'stok_total': 5,
      'kondisi': 'Baik',
    },
  ];

  void _validate({
    required String namaAlat,
    required String deskripsi,
    required int stokTotal,
  }) {
    if (namaAlat.trim().isEmpty || deskripsi.trim().isEmpty) {
      throw const ItemFailure('Nama alat dan deskripsi wajib diisi.');
    }
    if (stokTotal <= 0) {
      throw const ItemFailure('Stok total harus lebih dari 0.');
    }
  }

  String? _cleanUrl(String? url) {
    final text = url?.trim() ?? '';
    return text.isEmpty ? null : text;
  }
}

class ItemFailure implements Exception {
  const ItemFailure(this.message);
  final String message;

  @override
  String toString() => message;
}
