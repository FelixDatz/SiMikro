import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/borrow_rules.dart';
import '../utils/date_formatter.dart';
import '../utils/firestore_parsers.dart';

enum BorrowingStatus {
  pending,
  approved,
  borrowed,
  returned,
  rejected,
  cancelled;

  String get label {
    switch (this) {
      case BorrowingStatus.pending:
        return 'Menunggu';
      case BorrowingStatus.approved:
        return 'Disetujui';
      case BorrowingStatus.borrowed:
        return 'Dipinjam';
      case BorrowingStatus.returned:
        return 'Dikembalikan';
      case BorrowingStatus.rejected:
        return 'Ditolak';
      case BorrowingStatus.cancelled:
        return 'Dibatalkan';
    }
  }

  String get firestoreValue => name;

  /// Status yang masih berjalan (tampil di tab "Aktif").
  bool get isActive =>
      this == BorrowingStatus.pending ||
      this == BorrowingStatus.approved ||
      this == BorrowingStatus.borrowed;

  /// Status yang memesan/menahan unit alat pada suatu rentang tanggal.
  bool get reservesStock =>
      this == BorrowingStatus.approved || this == BorrowingStatus.borrowed;

  static BorrowingStatus fromValue(dynamic value) {
    for (final status in BorrowingStatus.values) {
      if (status.name == value) return status;
    }
    return BorrowingStatus.pending;
  }
}

/// Representasi dokumen `borrowings/{borrow_id}`.
class BorrowingRecord {
  const BorrowingRecord({
    required this.id,
    required this.userId,
    required this.namaPeminjam,
    required this.nim,
    required this.itemId,
    required this.namaAlat,
    required this.jumlah,
    required this.tanggalPinjam,
    required this.tanggalKembali,
    this.tanggalDikembalikan,
    required this.alasan,
    required this.status,
    this.catatanAdmin,
    this.catatanPersetujuan,
    this.catatanSerahTerima,
    this.catatanPengembalian,
    this.kondisiKembali,
    this.hariTerlambat = 0,
    this.dendaTerlambat = 0,
    this.dendaKerusakan = 0,
    this.totalDenda = 0,
    this.dendaLunas = false,
    this.tanggalBayarDenda,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String namaPeminjam;
  final String nim;
  final String itemId;
  final String namaAlat;
  final int jumlah;
  final DateTime tanggalPinjam;
  final DateTime tanggalKembali;
  final DateTime? tanggalDikembalikan;
  final String alasan;
  final BorrowingStatus status;
  final String? catatanAdmin;
  final String? catatanPersetujuan;
  final String? catatanSerahTerima;
  final String? catatanPengembalian;
  final String? kondisiKembali;
  final int hariTerlambat;
  final int dendaTerlambat;
  final int dendaKerusakan;
  final int totalDenda;
  final bool dendaLunas;
  final DateTime? tanggalBayarDenda;
  final DateTime createdAt;

  /// Terlambat jika masih dipinjam dan hari ini sudah melewati tanggal kembali.
  bool get isOverdue =>
      status == BorrowingStatus.borrowed &&
      daysOverdue(tanggalKembali, DateTime.now()) > 0;

  int get overdueDays => status == BorrowingStatus.borrowed
      ? daysOverdue(tanggalKembali, DateTime.now())
      : 0;

  bool get hasFine => totalDenda > 0;

  bool get hasUnpaidFine => totalDenda > 0 && !dendaLunas;

  int get estimatedCurrentLateFine => status == BorrowingStatus.borrowed
      ? calculateReturnFine(
          tanggalKembali: tanggalKembali,
          jumlah: jumlah,
          kondisiKembali: 'Baik',
        ).lateFine
      : 0;

  /// Ringkasan catatan per tahap (mundur ke `catatanAdmin` untuk data lama).
  List<({String label, String text})> get stageNotes {
    final notes = <({String label, String text})>[];
    if (catatanPersetujuan != null) {
      notes.add((
        label: status == BorrowingStatus.rejected
            ? 'Alasan Penolakan'
            : 'Catatan Persetujuan',
        text: catatanPersetujuan!,
      ));
    }
    if (catatanSerahTerima != null) {
      notes.add((label: 'Catatan Serah Terima', text: catatanSerahTerima!));
    }
    if (catatanPengembalian != null) {
      notes.add((
        label: status == BorrowingStatus.cancelled
            ? 'Alasan Pembatalan'
            : 'Catatan Pengembalian',
        text: catatanPengembalian!,
      ));
    }
    if (notes.isEmpty && catatanAdmin != null) {
      notes.add((label: 'Catatan Admin', text: catatanAdmin!));
    }
    return notes;
  }

  factory BorrowingRecord.fromMap(String id, Map<String, dynamic> data) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    final pinjam = parseDate(data['tanggal_pinjam']) ?? epoch;
    final lateFine = parseInt(data['denda_terlambat']);
    final damageFine = parseInt(data['denda_kerusakan']);
    final totalFine = parseInt(
      data['total_denda'],
      fallback: lateFine + damageFine,
    );
    return BorrowingRecord(
      id: id,
      userId: parseString(data['user_id']),
      namaPeminjam: parseString(data['nama_peminjam'], fallback: '-'),
      nim: parseString(data['nim'], fallback: '-'),
      itemId: parseString(data['item_id']),
      namaAlat: parseString(data['nama_alat'], fallback: '-'),
      jumlah: parseInt(data['jumlah'], fallback: 1),
      tanggalPinjam: dateOnly(pinjam),
      tanggalKembali: dateOnly(parseDate(data['tanggal_kembali']) ?? pinjam),
      tanggalDikembalikan: parseDate(data['tanggal_dikembalikan']),
      alasan: parseString(data['alasan']),
      status: BorrowingStatus.fromValue(data['status']),
      catatanAdmin: parseNullableString(data['catatan_admin']),
      catatanPersetujuan: parseNullableString(data['catatan_persetujuan']),
      catatanSerahTerima: parseNullableString(data['catatan_serah_terima']),
      catatanPengembalian: parseNullableString(data['catatan_pengembalian']),
      kondisiKembali: parseNullableString(data['kondisi_kembali']),
      hariTerlambat: parseInt(data['hari_terlambat']),
      dendaTerlambat: lateFine,
      dendaKerusakan: damageFine,
      totalDenda: totalFine,
      dendaLunas: data['denda_lunas'] == true,
      tanggalBayarDenda: parseDate(data['tanggal_bayar_denda']),
      createdAt: parseDate(data['created_at']) ?? epoch,
    );
  }

  factory BorrowingRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return BorrowingRecord.fromMap(doc.id, doc.data() ?? const {});
  }
}
