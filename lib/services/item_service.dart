import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/item_model.dart';
import '../utils/borrow_rules.dart';
import '../utils/image_codec.dart';

/// CRUD koleksi `items`.
class ItemService {
  ItemService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection('items');

  CollectionReference<Map<String, dynamic>> get _borrowings =>
      _db.collection('borrowings');

  static bool isValidImageUrl(String? url) {
    final text = url?.trim() ?? '';
    if (text.isEmpty) return true;
    if (text.startsWith('assets/')) return true;
    if (isDataImageUri(text)) {
      final bytes = decodeImageDataUri(text);
      return bytes != null &&
          bytes.isNotEmpty &&
          bytes.length <= kMaxEncodedImageBytes;
    }
    final uri = Uri.tryParse(text);
    if (uri == null) return false;
    final isHttp = uri.isScheme('http') || uri.isScheme('https');
    return isHttp && uri.host.isNotEmpty;
  }

  /// READ: seluruh item aktif (non-arsip), real-time, urut nama.
  Stream<List<InventoryItem>> itemsStream() {
    return _items.orderBy('nama_alat').snapshots().map(
          (snap) => snap.docs
              .map(InventoryItem.fromDoc)
              .where((item) => !item.isArchived)
              .toList(),
        );
  }

  /// READ: satu item, real-time (halaman detail).
  Stream<InventoryItem?> itemStream(String itemId) {
    return _items.doc(itemId).snapshots().map(
          (doc) => doc.exists ? InventoryItem.fromDoc(doc) : null,
        );
  }

  /// CREATE: stok_tersedia awal = stok_total - stok_rusak.
  Future<void> addItem({
    required String namaAlat,
    required String kategori,
    required String deskripsi,
    required int stokTotal,
    int stokRusak = 0,
    required String kondisi,
    String? imageUrl,
  }) async {
    _validate(
      namaAlat: namaAlat,
      deskripsi: deskripsi,
      stokTotal: stokTotal,
      stokRusak: stokRusak,
      imageUrl: imageUrl,
    );
    final usable = stokTotal - stokRusak;
    await _items.add({
      'nama_alat': namaAlat.trim(),
      'kategori': kategori,
      'deskripsi': deskripsi.trim(),
      'stok_total': stokTotal,
      'stok_tersedia': usable,
      'stok_rusak': stokRusak,
      'kondisi': kondisi,
      'image_url': _cleanUrl(imageUrl),
      'is_archived': false,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  /// UPDATE: detail alat dan penyesuaian stok dalam satu transaksi.
  /// Unit yang sedang dipinjam dipertahankan; stok layak pakai baru tidak boleh
  /// lebih kecil dari jumlah unit yang sedang dipinjam.
  Future<void> updateItem({
    required String itemId,
    required String namaAlat,
    required String kategori,
    required String deskripsi,
    required int stokTotal,
    int stokRusak = 0,
    required String kondisi,
    String? imageUrl,
  }) async {
    _validate(
      namaAlat: namaAlat,
      deskripsi: deskripsi,
      stokTotal: stokTotal,
      stokRusak: stokRusak,
      imageUrl: imageUrl,
    );
    final ref = _items.doc(itemId);

    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        throw const ItemFailure('Data alat tidak ditemukan.');
      }
      final current = InventoryItem.fromDoc(snap);
      final newUsable = stokTotal - stokRusak;
      if (newUsable < current.stokDipinjam) {
        throw ItemFailure(
          'Stok layak pakai ($newUsable unit) tidak boleh kurang dari '
          '${current.stokDipinjam} unit yang sedang dipinjam.',
        );
      }
      final newAvailable = adjustAvailableStock(
        oldTotal: current.stokTotal,
        oldAvailable: current.stokTersedia,
        newTotal: stokTotal,
        oldDamaged: current.stokRusak,
        newDamaged: stokRusak,
      );
      tx.update(ref, {
        'nama_alat': namaAlat.trim(),
        'kategori': kategori,
        'deskripsi': deskripsi.trim(),
        'stok_total': stokTotal,
        'stok_tersedia': newAvailable,
        'stok_rusak': stokRusak,
        'kondisi': kondisi,
        'image_url': _cleanUrl(imageUrl),
        'updated_at': FieldValue.serverTimestamp(),
      });
    });
  }

  /// DELETE: ditolak bila masih ada peminjaman pending/approved/borrowed.
  /// Jika memiliki riwayat selesai, alat diarsipkan (soft-delete) agar
  /// referensi riwayat tetap utuh; jika belum pernah dipinjam, dihapus permanen.
  /// Mengembalikan `true` jika diarsipkan, `false` jika dihapus permanen.
  Future<bool> deleteItem(String itemId) async {
    final active = await _borrowings
        .where('item_id', isEqualTo: itemId)
        .where('status', whereIn: ['pending', 'approved', 'borrowed'])
        .limit(1)
        .get();
    if (active.docs.isNotEmpty) {
      throw const ItemFailure(
        'Alat tidak dapat dihapus karena masih memiliki pengajuan menunggu, '
        'disetujui, atau sedang dipinjam.',
      );
    }

    final history = await _borrowings
        .where('item_id', isEqualTo: itemId)
        .limit(1)
        .get();
    final ref = _items.doc(itemId);
    if (history.docs.isNotEmpty) {
      await ref.update({
        'is_archived': true,
        'updated_at': FieldValue.serverTimestamp(),
      });
      return true;
    }

    await ref.delete();
    return false;
  }

  /// SEEDER: mengisi inventaris awal HMP Mikroptik. Item yang namanya sudah
  /// ada (dan tidak diarsipkan) dilewati, sekaligus melengkapi `image_url`
  /// bawaan jika sebelumnya masih kosong.
  Future<int> seedInitialItems() async {
    final existing = await _items.get();
    final existingByName = <String, InventoryItem>{};
    for (final doc in existing.docs) {
      final item = InventoryItem.fromDoc(doc);
      if (!item.isArchived) {
        existingByName[item.namaAlat.toLowerCase()] = item;
      }
    }

    final batch = _db.batch();
    var added = 0;
    var updatedImages = 0;
    for (final seed in _seedData) {
      final key = (seed['nama_alat'] as String).toLowerCase();
      final match = existingByName[key];
      if (match != null) {
        final rawImg = match.imageUrl?.trim() ?? '';
        if (rawImg.isEmpty && seed['image_url'] != null) {
          batch.update(_items.doc(match.id), {
            'image_url': seed['image_url'],
            'updated_at': FieldValue.serverTimestamp(),
          });
          updatedImages++;
        }
        continue;
      }
      batch.set(_items.doc(), {
        ...seed,
        'stok_tersedia': seed['stok_total'],
        'stok_rusak': 0,
        'is_archived': false,
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });
      added++;
    }
    if (added > 0 || updatedImages > 0) await batch.commit();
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
      'image_url': 'assets/images/proyektor_epson.jpg',
    },
    {
      'nama_alat': 'Kamera Canon EOS M50',
      'kategori': 'Dokumentasi',
      'deskripsi':
          'Kamera mirrorless lensa kit 15-45mm, baterai cadangan, dan memori 64GB.',
      'stok_total': 2,
      'kondisi': 'Baik',
      'image_url': 'assets/images/kamera_canon_m50.jpg',
    },
    {
      'nama_alat': 'Tripod Takara Eco-193A',
      'kategori': 'Dokumentasi',
      'deskripsi':
          'Tripod aluminium tinggi maksimal 140 cm dengan quick release plate.',
      'stok_total': 4,
      'kondisi': 'Baik',
      'image_url': 'assets/images/tripod_takara.jpg',
    },
    {
      'nama_alat': 'Mikrofon Wireless Shure',
      'kategori': 'Audio & Visual',
      'deskripsi':
          'Set mikrofon nirkabel dual-channel UHF beserta receiver dan adaptor daya.',
      'stok_total': 4,
      'kondisi': 'Baik',
      'image_url': 'assets/images/mikrofon_shure.jpg',
    },
    {
      'nama_alat': 'Sound System Portabel',
      'kategori': 'Audio & Visual',
      'deskripsi':
          'Speaker aktif portabel 15 inci dengan baterai internal untuk seminar dan kegiatan outdoor.',
      'stok_total': 2,
      'kondisi': 'Baik',
      'image_url': 'assets/images/sound_system_portabel.jpg',
    },
    {
      'nama_alat': 'Kabel Rol 15M',
      'kategori': 'Perlengkapan',
      'deskripsi':
          'Kabel rol 15 meter 4 lubang stopkontak dengan pengaman beban lebih.',
      'stok_total': 5,
      'kondisi': 'Baik',
      'image_url': 'assets/images/kabel_rol_15m.jpg',
    },
  ];

  void _validate({
    required String namaAlat,
    required String deskripsi,
    required int stokTotal,
    required int stokRusak,
    String? imageUrl,
  }) {
    if (namaAlat.trim().isEmpty || deskripsi.trim().isEmpty) {
      throw const ItemFailure('Nama alat dan deskripsi wajib diisi.');
    }
    if (stokTotal <= 0) {
      throw const ItemFailure('Stok total harus lebih dari 0.');
    }
    if (stokRusak < 0 || stokRusak > stokTotal) {
      throw const ItemFailure(
        'Jumlah unit rusak harus berada di antara 0 dan stok total.',
      );
    }
    if (!isValidImageUrl(imageUrl)) {
      throw const ItemFailure(
        'Foto barang tidak valid atau ukuran gambar melebihi batas (maks 450 KB).',
      );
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
