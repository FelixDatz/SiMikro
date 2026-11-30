import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/firestore_parsers.dart';

/// Kategori yang dipakai di Firestore dan filter UI.
const kItemCategories = ['Audio & Visual', 'Dokumentasi', 'Perlengkapan'];

/// Kondisi alat yang valid.
const kItemConditions = ['Baik', 'Rusak Ringan', 'Rusak'];

/// Representasi dokumen `items/{item_id}`.
class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.namaAlat,
    required this.kategori,
    required this.deskripsi,
    required this.stokTotal,
    required this.stokTersedia,
    required this.kondisi,
    this.imageUrl,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String namaAlat;
  final String kategori;
  final String deskripsi;
  final int stokTotal;
  final int stokTersedia;
  final String kondisi;
  final String? imageUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isAvailable => stokTersedia > 0;

  bool get hasImage => imageUrl != null && imageUrl!.trim().isNotEmpty;

  int get stokDipinjam => (stokTotal - stokTersedia).clamp(0, stokTotal);

  factory InventoryItem.fromMap(String id, Map<String, dynamic> data) {
    final total = parseInt(data['stok_total']);
    final available = parseInt(data['stok_tersedia'], fallback: total);
    return InventoryItem(
      id: id,
      namaAlat: parseString(data['nama_alat'], fallback: 'Tanpa Nama'),
      kategori: parseString(data['kategori'], fallback: 'Perlengkapan'),
      deskripsi: parseString(data['deskripsi']),
      stokTotal: total,
      stokTersedia: available.clamp(0, total < 0 ? 0 : total),
      kondisi: parseString(data['kondisi'], fallback: 'Baik'),
      imageUrl: parseNullableString(data['image_url']),
      createdAt: parseDate(data['created_at']),
      updatedAt: parseDate(data['updated_at']),
    );
  }

  factory InventoryItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return InventoryItem.fromMap(doc.id, doc.data() ?? const {});
  }
}
