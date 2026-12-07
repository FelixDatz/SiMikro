import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/borrow_rules.dart';
import '../utils/date_formatter.dart';
import '../utils/firestore_parsers.dart';
import 'borrow_model.dart';

/// Kategori yang dipakai di Firestore dan filter UI.
const kItemCategories = ['Audio & Visual', 'Dokumentasi', 'Perlengkapan'];

/// Kondisi alat yang valid.
const kItemConditions = ['Baik', 'Rusak Ringan', 'Rusak'];

/// Peta aset foto bawaan untuk inventaris awal HMP Mikroptik.
const kDefaultItemImages = <String, String>{
  'proyektor epson eb-x500': 'assets/images/proyektor_epson.jpg',
  'kamera canon eos m50': 'assets/images/kamera_canon_m50.jpg',
  'tripod takara eco-193a': 'assets/images/tripod_takara.jpg',
  'mikrofon wireless shure': 'assets/images/mikrofon_shure.jpg',
  'sound system portabel': 'assets/images/sound_system_portabel.jpg',
  'kabel rol 15m': 'assets/images/kabel_rol_15m.jpg',
};

/// Entri jadwal publik anonim di `items/{item_id}.active_schedules`
/// (tanpa data pribadi peminjam).
class ItemScheduleEntry {
  const ItemScheduleEntry({
    required this.id,
    required this.jumlah,
    required this.tanggalPinjam,
    required this.tanggalKembali,
    required this.status,
  });

  final String id;
  final int jumlah;
  final DateTime tanggalPinjam;
  final DateTime tanggalKembali;
  final BorrowingStatus status;

  bool get isOverdue =>
      status == BorrowingStatus.borrowed &&
      daysOverdue(tanggalKembali, DateTime.now()) > 0;

  int get overdueDays => status == BorrowingStatus.borrowed
      ? daysOverdue(tanggalKembali, DateTime.now())
      : 0;

  ReservedRange toReservedRange() => ReservedRange(
    start: tanggalPinjam,
    end: tanggalKembali,
    jumlah: jumlah,
    isBorrowed: status == BorrowingStatus.borrowed,
  );

  Map<String, dynamic> toMap() => {
    'jumlah': jumlah,
    'tanggal_pinjam': dateToUtcNoonTimestamp(tanggalPinjam),
    'tanggal_kembali': dateToUtcNoonTimestamp(tanggalKembali),
    'status': status.firestoreValue,
  };

  static ItemScheduleEntry? fromMap(String id, dynamic raw) {
    if (raw is! Map) return null;
    final data = Map<String, dynamic>.from(raw);
    final pinjam = parseDate(data['tanggal_pinjam']);
    final kembali = parseDate(data['tanggal_kembali']);
    if (pinjam == null || kembali == null) return null;
    final status = BorrowingStatus.fromValue(data['status']);
    if (!status.reservesStock) return null;
    return ItemScheduleEntry(
      id: id,
      jumlah: parseInt(data['jumlah'], fallback: 1),
      tanggalPinjam: dateOnly(pinjam),
      tanggalKembali: dateOnly(kembali),
      status: status,
    );
  }
}

/// Representasi dokumen `items/{item_id}`.
class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.namaAlat,
    required this.kategori,
    required this.deskripsi,
    required this.stokTotal,
    required this.stokTersedia,
    this.stokRusak = 0,
    required this.kondisi,
    this.imageUrl,
    this.isArchived = false,
    this.activeSchedules = const {},
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String namaAlat;
  final String kategori;
  final String deskripsi;
  final int stokTotal;
  final int stokTersedia;
  final int stokRusak;
  final String kondisi;
  final String? imageUrl;
  final bool isArchived;
  final Map<String, ItemScheduleEntry> activeSchedules;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Jumlah unit yang kondisinya layak dipinjam.
  int get stokLayak {
    if (kondisi == 'Rusak' && stokRusak == 0) return 0;
    return (stokTotal - stokRusak).clamp(0, stokTotal);
  }

  /// Apakah item dapat diajukan peminjaman (tidak diarsipkan dan ada unit layak).
  bool get canBorrow => !isArchived && stokLayak > 0;

  bool get isAvailable => stokTersedia > 0 && stokLayak > 0;

  /// Mengembalikan `imageUrl` dari Firestore atau fallback foto aset bawaan.
  String? get resolvedImageUrl {
    final raw = imageUrl?.trim() ?? '';
    if (raw.isNotEmpty) return raw;
    return kDefaultItemImages[namaAlat.trim().toLowerCase()];
  }

  bool get hasImage => resolvedImageUrl != null;

  int get stokDipinjam => (stokLayak - stokTersedia).clamp(0, stokLayak);

  List<ItemScheduleEntry> get scheduleList {
    final list = activeSchedules.values.toList()
      ..sort((a, b) => a.tanggalPinjam.compareTo(b.tanggalPinjam));
    return list;
  }

  factory InventoryItem.fromMap(String id, Map<String, dynamic> data) {
    final total = parseInt(data['stok_total']);
    final safeTotal = total < 0 ? 0 : total;
    final damaged = parseInt(data['stok_rusak']).clamp(0, safeTotal);
    final usable = safeTotal - damaged;
    final available = parseInt(data['stok_tersedia'], fallback: usable);

    final schedules = <String, ItemScheduleEntry>{};
    final rawSchedules = data['active_schedules'];
    if (rawSchedules is Map) {
      for (final entry in rawSchedules.entries) {
        final parsed = ItemScheduleEntry.fromMap(
          entry.key.toString(),
          entry.value,
        );
        if (parsed != null) {
          schedules[parsed.id] = parsed;
        }
      }
    }

    return InventoryItem(
      id: id,
      namaAlat: parseString(data['nama_alat'], fallback: 'Tanpa Nama'),
      kategori: parseString(data['kategori'], fallback: 'Perlengkapan'),
      deskripsi: parseString(data['deskripsi']),
      stokTotal: safeTotal,
      stokTersedia: available.clamp(0, usable),
      stokRusak: damaged,
      kondisi: parseString(data['kondisi'], fallback: 'Baik'),
      imageUrl: parseNullableString(data['image_url']),
      isArchived: data['is_archived'] == true,
      activeSchedules: schedules,
      createdAt: parseDate(data['created_at']),
      updatedAt: parseDate(data['updated_at']),
    );
  }

  factory InventoryItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return InventoryItem.fromMap(doc.id, doc.data() ?? const {});
  }
}
