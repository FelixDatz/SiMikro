import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simikro/models/borrow_model.dart';
import 'package:simikro/models/item_model.dart';
import 'package:simikro/models/user_model.dart';
import 'package:simikro/services/item_service.dart';
import 'package:simikro/utils/borrow_rules.dart';
import 'package:simikro/utils/firestore_parsers.dart';
import 'package:simikro/utils/image_codec.dart';
import 'package:simikro/utils/report_exporter.dart';

void main() {
  group('firestore_parsers', () {
    test('parseDate mendukung Timestamp, DateTime, ISO String, dan millis', () {
      final dt = DateTime(2026, 12, 5, 10, 30);
      expect(parseDate(Timestamp.fromDate(dt)), dt);
      expect(parseDate(dt), dt);
      expect(parseDate(dt.toIso8601String()), dt);
      expect(parseDate(dt.millisecondsSinceEpoch), dt);
      expect(parseDate(null), isNull);
      expect(parseDate('bukan-tanggal'), isNull);
    });

    test('parseInt, parseString, dan parseNullableString menangani fallback', () {
      expect(parseInt(5), 5);
      expect(parseInt(5.8), 5);
      expect(parseInt('12'), 12);
      expect(parseInt('abc', fallback: 3), 3);

      expect(parseString(null, fallback: '-'), '-');
      expect(parseString(42), '42');

      expect(parseNullableString(null), isNull);
      expect(parseNullableString('   '), isNull);
      expect(parseNullableString(' ok '), 'ok');
    });
  });

  group('UserModel', () {
    test('fromMap dan toMap memetakan peran dengan benar', () {
      final created = DateTime(2026, 11, 1);
      final admin = UserModel.fromMap('u1', {
        'nama': 'Eka Putra',
        'nim': 'K3522021',
        'email': 'eka@uns.ac.id',
        'role': 'admin',
        'created_at': Timestamp.fromDate(created),
      });
      expect(admin.isAdmin, isTrue);
      expect(admin.role.label, 'Admin');
      expect(admin.toMap()['role'], 'admin');

      final fallbackStudent = UserModel.fromMap('u2', const {});
      expect(fallbackStudent.isAdmin, isFalse);
      expect(fallbackStudent.role, UserRole.student);
      expect(fallbackStudent.nama, 'Pengguna SiMikro');
    });
  });

  group('InventoryItem', () {
    test('menghitung stokLayak, stokDipinjam, dan activeSchedules', () {
      final item = InventoryItem.fromMap('itm_1', {
        'nama_alat': 'Proyektor',
        'kategori': 'Audio & Visual',
        'deskripsi': '3600 lumens',
        'stok_total': 5,
        'stok_tersedia': 2,
        'stok_rusak': 1,
        'kondisi': 'Rusak Ringan',
        'active_schedules': {
          'brw_1': {
            'jumlah': 2,
            'tanggal_pinjam': Timestamp.fromDate(DateTime(2026, 12, 1)),
            'tanggal_kembali': Timestamp.fromDate(DateTime(2026, 12, 3)),
            'status': 'borrowed',
          },
          'brw_ignored': {
            'jumlah': 1,
            'tanggal_pinjam': Timestamp.fromDate(DateTime(2026, 12, 4)),
            'tanggal_kembali': Timestamp.fromDate(DateTime(2026, 12, 5)),
            'status': 'returned',
          },
        },
      });

      expect(item.stokLayak, 4);
      expect(item.stokDipinjam, 2);
      expect(item.canBorrow, isTrue);
      expect(item.activeSchedules.length, 1);
      expect(item.scheduleList.first.id, 'brw_1');
    });
  });

  group('BorrowingRecord & report_exporter', () {
    final record = BorrowingRecord.fromMap('brw_1', {
      'user_id': 'u1',
      'nama_peminjam': 'Felix, Jr.',
      'nim': 'K3522028',
      'item_id': 'itm_1',
      'nama_alat': 'Kamera "M50"',
      'jumlah': 1,
      'tanggal_pinjam': Timestamp.fromDate(DateTime(2026, 12, 1)),
      'tanggal_kembali': Timestamp.fromDate(DateTime(2026, 12, 3)),
      'alasan': 'Dokumentasi acara',
      'status': 'returned',
      'catatan_persetujuan': 'Silakan ambil',
      'catatan_pengembalian': 'Lengkap',
      'kondisi_kembali': 'Baik',
      'hari_terlambat': 2,
      'denda_terlambat': 10000,
      'denda_kerusakan': 0,
      'total_denda': 10000,
      'denda_lunas': false,
      'tanggal_dikembalikan': Timestamp.fromDate(DateTime(2026, 12, 3)),
      'created_at': Timestamp.fromDate(DateTime(2026, 11, 30)),
    });

    test('stageNotes memetakan catatan per tahap secara berurutan', () {
      expect(record.stageNotes.length, 2);
      expect(record.stageNotes.first.label, 'Catatan Persetujuan');
      expect(record.stageNotes.last.label, 'Catatan Pengembalian');
    });

    test('buildBorrowingsCsv menghasilkan BOM UTF-8 dan escaping RFC-4180', () {
      final csv = buildBorrowingsCsv([record]);
      expect(csv.startsWith('\uFEFFID,'), isTrue);
      expect(csv, contains('"Felix, Jr."'));
      expect(csv, contains('"Kamera ""M50"""'));
      expect(csv, contains('Dikembalikan'));
      expect(csv, contains('Rp10.000'));
      expect(csv, contains('Belum Lunas'));
      expect(record.hasFine, isTrue);
      expect(record.hasUnpaidFine, isTrue);
    });

    test('buildBorrowingsPdf menghasilkan bytes PDF yang valid', () async {
      final bytes = await buildBorrowingsPdf(
        records: [record],
        generatedBy: 'Admin Test',
        filterLabel: 'Semua',
        generatedAt: DateTime(2026, 12, 7),
      );
      expect(bytes, isNotEmpty);
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });
  });

  group('image_codec & ItemService.isValidImageUrl', () {
    test('encode/decode Data URI gambar dan guessImageMimeType', () {
      expect(guessImageMimeType('foto.PNG'), 'image/png');
      expect(guessImageMimeType('foto.webp'), 'image/webp');
      expect(guessImageMimeType('foto.gif'), 'image/gif');
      expect(guessImageMimeType('foto.jpg'), 'image/jpeg');
      expect(guessImageMimeType(null), 'image/jpeg');

      final raw = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3, 4]);
      final uri = encodeImageDataUri(raw, mimeType: 'image/png');
      expect(isDataImageUri(uri), isTrue);
      expect(decodeImageDataUri(uri), orderedEquals(raw));

      expect(isDataImageUri('https://example.com/a.jpg'), isFalse);
      expect(decodeImageDataUri('data:image/png;base64,!!!invalid!!!'), isNull);
    });

    test('ItemService.isValidImageUrl menerima Data URI valid dan menolak rusak/kebesaran', () {
      final smallUri = encodeImageDataUri(
        Uint8List.fromList([1, 2, 3, 4]),
        mimeType: 'image/jpeg',
      );
      expect(ItemService.isValidImageUrl(smallUri), isTrue);
      expect(ItemService.isValidImageUrl(''), isTrue);
      expect(
        ItemService.isValidImageUrl('assets/images/kabel_rol_15m.jpg'),
        isTrue,
      );
      expect(ItemService.isValidImageUrl('https://example.com/a.jpg'), isTrue);
      expect(ItemService.isValidImageUrl('ftp://example.com/a.jpg'), isFalse);
      expect(
        ItemService.isValidImageUrl('data:image/png;base64,!!!invalid!!!'),
        isFalse,
      );

      final oversized = Uint8List(kMaxEncodedImageBytes + 1);
      final tooLargeUri = encodeImageDataUri(oversized, mimeType: 'image/jpeg');
      expect(ItemService.isValidImageUrl(tooLargeUri), isFalse);
    });
  });

  group('Fine rules & formatRupiah', () {
    test('formatRupiah dan defaultDamageFine memformat tarif standar', () {
      expect(formatRupiah(0), 'Rp0');
      expect(formatRupiah(5000), 'Rp5.000');
      expect(formatRupiah(125000), 'Rp125.000');
      expect(defaultDamageFine('Baik', 2), 0);
      expect(defaultDamageFine('Rusak Ringan', 2), 50000);
      expect(defaultDamageFine('Rusak', 1), 100000);
    });

    test('calculateReturnFine menggabungkan denda terlambat dan kerusakan', () {
      final result = calculateReturnFine(
        tanggalKembali: DateTime(2026, 12, 1),
        returnedAt: DateTime(2026, 12, 4),
        jumlah: 2,
        kondisiKembali: 'Rusak Ringan',
      );
      expect(result.overdueDays, 3);
      expect(result.lateFine, 30000); // 3 hari * 2 unit * Rp5.000
      expect(result.damageFine, 50000); // 2 unit * Rp25.000
      expect(result.totalFine, 80000);
      expect(result.hasFine, isTrue);
    });
  });
}
