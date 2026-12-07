import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simikro/models/borrow_model.dart';
import 'package:simikro/models/user_model.dart';
import 'package:simikro/services/auth_service.dart';
import 'package:simikro/services/borrow_service.dart';
import 'package:simikro/services/item_service.dart';

void main() {
  group('AuthService (FakeFirestore + MockFirebaseAuth)', () {
    test('register, updateProfile, dan simpan/hapus FCM token', () async {
      final db = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth();
      final service = AuthService(auth: auth, firestore: db);

      final user = await service.register(
        nama: 'Felix Trinidat',
        nim: 'K3522028',
        email: 'felix@student.uns.ac.id',
        password: 'password123',
      );
      expect(user.role, UserRole.student);

      await service.updateProfile(
        uid: user.id,
        nama: 'Felix Updated',
        nim: 'K3522099',
      );
      final updated = await service.getUserProfile(user.id);
      expect(updated?.nama, 'Felix Updated');
      expect(updated?.nim, 'K3522099');

      await expectLater(
        () => service.updateProfile(uid: user.id, nama: 'AB', nim: 'K35'),
        throwsA(isA<AuthFailure>()),
      );

      await service.saveFcmToken(user.id, 'tok_abc');
      var raw = (await db.collection('users').doc(user.id).get()).data()!;
      expect(raw['fcm_tokens'], contains('tok_abc'));

      await service.removeFcmToken(user.id, 'tok_abc');
      raw = (await db.collection('users').doc(user.id).get()).data()!;
      expect(raw['fcm_tokens'], isEmpty);
    });
  });

  group('ItemService (FakeFirestore)', () {
    test('seed, add, update transaksi stok, dan delete/soft-archive', () async {
      final db = FakeFirebaseFirestore();
      final service = ItemService(firestore: db);

      expect(await service.seedInitialItems(), 6);
      expect(await service.seedInitialItems(), 0);

      await service.addItem(
        namaAlat: 'Lensa 50mm',
        kategori: 'Dokumentasi',
        deskripsi: 'Lensa prime f/1.8',
        stokTotal: 3,
        kondisi: 'Baik',
      );
      final items = await service.itemsStream().first;
      final lensa = items.firstWhere((i) => i.namaAlat == 'Lensa 50mm');

      await service.updateItem(
        itemId: lensa.id,
        namaAlat: 'Lensa 50mm f/1.8',
        kategori: 'Dokumentasi',
        deskripsi: 'Lensa prime f/1.8 STM',
        stokTotal: 5,
        stokRusak: 1,
        kondisi: 'Rusak Ringan',
      );
      await pumpEventQueue();
      final updated = await service.itemStream(lensa.id).first;
      expect(updated?.stokTotal, 5);
      expect(updated?.stokRusak, 1);
      expect(updated?.stokTersedia, 4);

      // Belum pernah dipinjam -> hapus permanen (false)
      expect(await service.deleteItem(lensa.id), isFalse);
      expect(await service.itemStream(lensa.id).first, isNull);

      // Memiliki riwayat selesai -> soft-archive (true)
      final proyektor = items.firstWhere((i) => i.namaAlat.contains('Proyektor'));
      await db.collection('borrowings').add({
        'item_id': proyektor.id,
        'status': 'returned',
      });
      expect(await service.deleteItem(proyektor.id), isTrue);
      final archivedDoc = await db.collection('items').doc(proyektor.id).get();
      expect(archivedDoc.data()?['is_archived'], isTrue);
    });
  });

  group('BorrowService (FakeFirestore)', () {
    late FakeFirebaseFirestore db;
    late BorrowService borrowService;
    late ItemService itemService;
    late UserModel student;
    late String itemId;

    setUp(() async {
      db = FakeFirebaseFirestore();
      borrowService = BorrowService(firestore: db);
      itemService = ItemService(firestore: db);
      student = UserModel(
        id: 'stu_1',
        nama: 'Felix Trinidat',
        nim: 'K3522028',
        email: 'felix@uns.ac.id',
        role: UserRole.student,
        createdAt: DateTime(2026, 12, 1),
      );
      await itemService.addItem(
        namaAlat: 'Kamera EOS M50',
        kategori: 'Dokumentasi',
        deskripsi: 'Mirrorless 24MP',
        stokTotal: 2,
        kondisi: 'Baik',
      );
      final items = await itemService.itemsStream().first;
      itemId = items.first.id;
    });

    test('siklus lengkap create -> approve -> handOver -> returnItem', () async {
      final today = DateTime.now();
      await borrowService.createBorrowing(
        user: student,
        itemId: itemId,
        jumlah: 1,
        tanggalPinjam: today.add(const Duration(days: 1)),
        tanggalKembali: today.add(const Duration(days: 3)),
        alasan: 'Dokumentasi seminar nasional.',
      );

      var records = await borrowService.allBorrowingsStream().first;
      expect(records.length, 1);
      final record = records.first;
      expect(record.status, BorrowingStatus.pending);

      await borrowService.approveBorrowing(record, note: 'Ambil jam 09.00');
      await pumpEventQueue();
      var item = (await itemService.itemStream(itemId).first)!;
      expect(item.activeSchedules.containsKey(record.id), isTrue);
      expect(item.stokTersedia, 2);

      await borrowService.handOver(record.id, note: 'Diserahkan lengkap');
      await pumpEventQueue();
      item = (await itemService.itemStream(itemId).first)!;
      expect(item.stokTersedia, 1);

      await borrowService.returnItem(
        record.id,
        kondisiKembali: 'Baik',
        note: 'Kembali mulus',
      );
      await pumpEventQueue();
      item = (await itemService.itemStream(itemId).first)!;
      expect(item.stokTersedia, 2);
      expect(item.activeSchedules, isEmpty);

      records = await borrowService.userBorrowingsStream(student.id).first;
      expect(records.first.status, BorrowingStatus.returned);
      expect(records.first.kondisiKembali, 'Baik');
    });

    test('kuota pending menolak pengajuan ke-4', () async {
      final today = DateTime.now();
      for (var i = 0; i < 3; i++) {
        await borrowService.createBorrowing(
          user: student,
          itemId: itemId,
          jumlah: 1,
          tanggalPinjam: today.add(Duration(days: i + 1)),
          tanggalKembali: today.add(Duration(days: i + 2)),
          alasan: 'Keperluan ke-$i',
        );
      }

      await expectLater(
        () => borrowService.createBorrowing(
          user: student,
          itemId: itemId,
          jumlah: 1,
          tanggalPinjam: today.add(const Duration(days: 10)),
          tanggalKembali: today.add(const Duration(days: 11)),
          alasan: 'Pengajuan melebihi kuota',
        ),
        throwsA(isA<BorrowFailure>()),
      );
    });

    test('paginasi limit & cancelExpiredApprovedBorrowings bekerja', () async {
      final base = DateTime(2026, 12, 1);
      for (var i = 0; i < 5; i++) {
        await db.collection('borrowings').add({
          'user_id': student.id,
          'nama_peminjam': student.nama,
          'nim': student.nim,
          'item_id': itemId,
          'nama_alat': 'Kamera EOS M50',
          'jumlah': 1,
          'tanggal_pinjam': Timestamp.fromDate(base),
          'tanggal_kembali': Timestamp.fromDate(base.add(const Duration(days: 1))),
          'alasan': 'Pinjam $i',
          'status': i == 0 ? 'approved' : 'returned',
          'created_at': Timestamp.fromDate(base.add(Duration(minutes: i))),
        });
      }

      final page2 = await borrowService.userBorrowingsStream(
        student.id,
        limit: 2,
      ).first;
      expect(page2.length, 2);

      final cancelled = await borrowService.cancelExpiredApprovedBorrowings(
        now: DateTime(2026, 12, 7),
      );
      await pumpEventQueue();
      expect(cancelled, 1);
    });

    test('returnItem menghitung denda terlambat/rusak dan markFinePaid melunasi', () async {
      final today = DateTime.now();
      await borrowService.createBorrowing(
        user: student,
        itemId: itemId,
        jumlah: 1,
        tanggalPinjam: today,
        tanggalKembali: today.add(const Duration(days: 1)),
        alasan: 'Liputan kegiatan kampus',
      );
      var records = await borrowService.allBorrowingsStream().first;
      final borrowId = records.first.id;

      await borrowService.approveBorrowing(records.first);
      await pumpEventQueue();
      await borrowService.handOver(borrowId);
      await pumpEventQueue();

      await borrowService.returnItem(
        borrowId,
        kondisiKembali: 'Rusak Ringan',
        returnedAt: today.add(const Duration(days: 3)), // terlambat 2 hari
        note: 'Lensa lecet ringan & telat 2 hari',
      );
      await pumpEventQueue();

      records = await borrowService.userBorrowingsStream(student.id).first;
      final returned = records.first;
      expect(returned.status, BorrowingStatus.returned);
      expect(returned.hariTerlambat, 2);
      expect(returned.dendaTerlambat, 10000);
      expect(returned.dendaKerusakan, 25000);
      expect(returned.totalDenda, 35000);
      expect(returned.dendaLunas, isFalse);
      expect(returned.hasUnpaidFine, isTrue);

      await borrowService.markFinePaid(borrowId);
      await pumpEventQueue();

      records = await borrowService.userBorrowingsStream(student.id).first;
      expect(records.first.dendaLunas, isTrue);
      expect(records.first.hasUnpaidFine, isFalse);

      await expectLater(
        () => borrowService.markFinePaid(borrowId),
        throwsA(isA<BorrowFailure>()),
      );
    });
  });
}
