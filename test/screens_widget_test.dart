import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simikro/models/user_model.dart';
import 'package:simikro/screens/admin_main_screen.dart';
import 'package:simikro/screens/login_screen.dart';
import 'package:simikro/screens/register_screen.dart';
import 'package:simikro/screens/student_main_screen.dart';
import 'package:simikro/services/auth_service.dart';
import 'package:simikro/services/borrow_service.dart';
import 'package:simikro/services/item_service.dart';
import 'package:simikro/theme/app_theme.dart';
import 'package:simikro/utils/date_formatter.dart';
import 'package:simikro/utils/image_codec.dart';
import 'package:simikro/widgets/state_views.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
        theme: AppTheme.lightTheme,
        home: child,
      );

  group('ErrorStateView & Auth Screens', () {
    testWidgets('ErrorStateView memicu callback Coba Lagi saat ditekan', (
      tester,
    ) async {
      var retried = false;
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: ErrorStateView(
              error: 'unavailable',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('Coba Lagi'), findsOneWidget);
      await tester.tap(find.text('Coba Lagi'));
      await tester.pump();
      expect(retried, isTrue);
    });

    testWidgets('LoginScreen dan RegisterScreen memakai tema Olive & validasi', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final authService = AuthService(
        auth: MockFirebaseAuth(),
        firestore: db,
      );

      await tester.pumpWidget(wrap(LoginScreen(authService: authService)));
      expect(find.text('SIMIKRO'), findsOneWidget);
      expect(find.text('Masuk ke SiMikro'), findsOneWidget);

      await tester.tap(find.text('Masuk'));
      await tester.pump();
      expect(find.text('Email wajib diisi.'), findsOneWidget);

      await tester.pumpWidget(wrap(RegisterScreen(authService: authService)));
      expect(find.text('REGISTRASI'), findsOneWidget);
      expect(find.text('Akun Mahasiswa'), findsOneWidget);
    });
  });

  group('StudentMainScreen & AdminMainScreen Widget Tests', () {
    late FakeFirebaseFirestore db;
    late MockFirebaseAuth auth;
    late AuthService authService;
    late ItemService itemService;
    late BorrowService borrowService;
    late UserModel student;
    late UserModel admin;

    setUp(() async {
      db = FakeFirebaseFirestore();
      auth = MockFirebaseAuth();
      authService = AuthService(auth: auth, firestore: db);
      itemService = ItemService(firestore: db);
      borrowService = BorrowService(firestore: db);

      student = UserModel(
        id: 'stu_1',
        nama: 'Felix Trinidat',
        nim: 'K3522028',
        email: 'felix@uns.ac.id',
        role: UserRole.student,
        createdAt: DateTime(2026, 12, 1),
      );
      admin = UserModel(
        id: 'adm_1',
        nama: 'Eka Putra',
        nim: 'K3522021',
        email: 'admin@uns.ac.id',
        role: UserRole.admin,
        createdAt: DateTime(2026, 12, 1),
      );

      await db.collection('users').doc(student.id).set(student.toMap());
      await db.collection('users').doc(admin.id).set(admin.toMap());

      await itemService.addItem(
        namaAlat: 'Proyektor Epson',
        kategori: 'Audio & Visual',
        deskripsi: '3600 lumens',
        stokTotal: 3,
        kondisi: 'Baik',
      );
      final items = await itemService.itemsStream().first;
      final itemId = items.first.id;

      final today = DateTime.now();
      for (var i = 0; i < 20; i++) {
        await db.collection('borrowings').add({
          'user_id': student.id,
          'nama_peminjam': i == 0 ? 'Budi Santoso' : student.nama,
          'nim': student.nim,
          'item_id': itemId,
          'nama_alat': 'Proyektor Epson',
          'jumlah': 1,
          'tanggal_pinjam': Timestamp.fromDate(
            today.subtract(const Duration(days: 5)),
          ),
          'tanggal_kembali': Timestamp.fromDate(
            i == 0
                ? today.subtract(const Duration(days: 2))
                : today.add(const Duration(days: 2)),
          ),
          'alasan': 'Acara ke-$i',
          'status': i == 0 ? 'borrowed' : 'pending',
          'created_at': Timestamp.fromDate(
            today.subtract(Duration(minutes: i)),
          ),
        });
      }
    });

    testWidgets('StudentMainScreen navigasi 4 tab, paginasi, & Edit Profil', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          StudentMainScreen(
            user: student,
            authService: authService,
            itemService: itemService,
            borrowService: borrowService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Felix Trinidat'), findsOneWidget);

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Peminjaman Saya'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Muat Lebih Banyak'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Menampilkan 20 transaksi terakhir'), findsOneWidget);
      expect(find.text('Muat Lebih Banyak'), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Profil'), findsOneWidget);

      await tester.tap(find.text('Edit Profil'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Lengkap'),
        'Felix Baru',
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      final updated = await authService.getUserProfile(student.id);
      expect(updated?.nama, 'Felix Baru');
    });

    testWidgets('AdminMainScreen filter pencarian, terlambat, dan ekspor', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          AdminMainScreen(
            user: admin,
            authService: authService,
            itemService: itemService,
            borrowService: borrowService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dashboard Admin'), findsOneWidget);

      await tester.tap(find.text('Permintaan'));
      await tester.pumpAndSettle();
      expect(find.text('Permintaan Peminjaman'), findsOneWidget);

      // Filter status Terlambat
      await tester.tap(find.widgetWithText(FilterChip, 'Terlambat'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Budi Santoso'), findsOneWidget);

      // Pencarian teks
      await tester.enterText(
        find.widgetWithText(TextField, 'Cari peminjam, NIM, atau alat...'),
        'TidakAda',
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Tidak ada transaksi peminjaman yang cocok dengan filter.'),
        findsOneWidget,
      );

      // Buka dialog Ekspor Laporan
      await tester.tap(find.text('Ekspor'));
      await tester.pumpAndSettle();
      expect(find.text('Ekspor Laporan Peminjaman'), findsOneWidget);
      expect(find.text('Salin CSV'), findsOneWidget);
      expect(find.text('Cetak / PDF'), findsOneWidget);
    });

    testWidgets(
      'AdminMainScreen skenario CRUD inventaris dengan foto gambar tanpa link',
      (tester) async {
        final freshDb = FakeFirebaseFirestore();
        final freshAuth = AuthService(auth: MockFirebaseAuth(), firestore: freshDb);
        final freshItems = ItemService(firestore: freshDb);
        final freshBorrows = BorrowService(firestore: freshDb);
        await freshDb.collection('users').doc(admin.id).set(admin.toMap());

        final pngBytes = Uint8List.fromList(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
          ),
        );
        final pickedDataUri = encodeImageDataUri(
          pngBytes,
          mimeType: 'image/png',
        );

        await tester.pumpWidget(
          wrap(
            AdminMainScreen(
              user: admin,
              authService: freshAuth,
              itemService: freshItems,
              borrowService: freshBorrows,
              onPickImage: (_) async => pickedDataUri,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Buka tab Inventaris
        await tester.tap(find.text('Inventaris'));
        await tester.pumpAndSettle();
        expect(
          find.text('Belum ada alat. Tambahkan alat baru atau isi data awal.'),
          findsOneWidget,
        );

        // CREATE: tambah inventaris dengan foto gambar (tanpa input URL/link)
        await tester.tap(find.text('Tambah Alat'));
        await tester.pumpAndSettle();
        expect(find.text('Tambah Alat Baru'), findsOneWidget);
        expect(find.text('Foto Barang (opsional)'), findsOneWidget);
        expect(find.text('Pilih Galeri'), findsOneWidget);
        expect(find.textContaining('URL'), findsNothing);
        expect(find.textContaining('https://'), findsNothing);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Alat'),
          'Osiloskop Digital',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Deskripsi Alat'),
          'Osiloskop 2 channel 100MHz',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Stok Total'),
          '3',
        );

        await tester.ensureVisible(find.text('Pilih Galeri'));
        await tester.tap(find.text('Pilih Galeri'));
        await tester.pumpAndSettle();
        expect(find.text('Hapus'), findsOneWidget);

        await tester.ensureVisible(find.text('Simpan'));
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        // READ: pastikan tampil di daftar dan tersimpan di Firestore sebagai gambar base64
        expect(find.text('Osiloskop Digital'), findsOneWidget);
        expect(find.text('Tersedia 3/3'), findsOneWidget);
        var savedDocs = (await freshDb.collection('items').get()).docs;
        expect(savedDocs, hasLength(1));
        expect(savedDocs.first.data()['nama_alat'], 'Osiloskop Digital');
        expect(
          savedDocs.first.data()['image_url'] as String,
          startsWith('data:image/png;base64,'),
        );

        // UPDATE: ubah stok total & unit rusak, foto tetap terjaga
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        expect(find.text('Edit Alat'), findsOneWidget);
        expect(find.text('Hapus'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Stok Total'),
          '4',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Unit Rusak'),
          '1',
        );
        await tester.ensureVisible(find.text('Simpan'));
        await tester.tap(find.text('Simpan'));
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        expect(find.text('Tersedia 3/3'), findsOneWidget);
        expect(find.text('1 Unit Rusak'), findsOneWidget);
        savedDocs = (await freshDb.collection('items').get()).docs;
        expect(savedDocs.first.data()['stok_total'], 4);
        expect(savedDocs.first.data()['stok_rusak'], 1);
        expect(savedDocs.first.data()['stok_tersedia'], 3);
        expect(
          savedDocs.first.data()['image_url'] as String,
          startsWith('data:image/png;base64,'),
        );

        // DELETE: hapus inventaris
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();
        expect(find.text('Hapus / Arsipkan Alat?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
        await tester.pumpAndSettle();

        expect(find.text('Osiloskop Digital'), findsNothing);
        savedDocs = (await freshDb.collection('items').get()).docs;
        expect(savedDocs, isEmpty);
      },
    );

    testWidgets(
      'StudentMainScreen langsung berpindah ke Riwayat setelah selesai menyewa',
      (tester) async {
        final freshDb = FakeFirebaseFirestore();
        final freshAuth =
            AuthService(auth: MockFirebaseAuth(), firestore: freshDb);
        final freshItems = ItemService(firestore: freshDb);
        final freshBorrows = BorrowService(firestore: freshDb);
        await freshDb.collection('users').doc(student.id).set(student.toMap());
        await freshItems.addItem(
          namaAlat: 'Kamera Sony A6000',
          kategori: 'Dokumentasi',
          deskripsi: 'Mirrorless 24MP lengkap lensa kit',
          stokTotal: 3,
          kondisi: 'Baik',
        );

        await tester.pumpWidget(
          wrap(
            StudentMainScreen(
              user: student,
              authService: freshAuth,
              itemService: freshItems,
              borrowService: freshBorrows,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Mulai dari tab Katalog -> Detail -> Form Peminjaman
        await tester.tap(find.text('Katalog'));
        await tester.pumpAndSettle();
        expect(find.text('DAFTAR PERLENGKAPAN'), findsOneWidget);

        await tester.tap(find.text('Kamera Sony A6000'));
        await tester.pumpAndSettle();
        expect(find.text('Ajukan Peminjaman'), findsOneWidget);

        await tester.tap(find.text('Ajukan Peminjaman'));
        await tester.pumpAndSettle();
        expect(find.text('Formulir Peminjaman'), findsOneWidget);
        expect(find.textContaining('Ketentuan denda:'), findsOneWidget);

        await tester.enterText(
          find.byType(TextFormField).first,
          'Praktikum fotografi himpunan',
        );
        await tester.ensureVisible(find.text('Kirim Pengajuan'));
        await tester.tap(find.text('Kirim Pengajuan'));
        await tester.pumpAndSettle();

        // Harus langsung mendarat di tab Riwayat (Peminjaman Saya), bukan Katalog
        expect(find.text('Peminjaman Saya'), findsOneWidget);
        expect(find.text('DAFTAR PERLENGKAPAN'), findsNothing);
        expect(find.text('Kamera Sony A6000'), findsOneWidget);
        expect(
          find.textContaining('Alasan: Praktikum fotografi himpunan'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AdminMainScreen mencatat pengembalian dengan denda lalu melunasi denda',
      (tester) async {
        final freshDb = FakeFirebaseFirestore();
        final freshAuth =
            AuthService(auth: MockFirebaseAuth(), firestore: freshDb);
        final freshItems = ItemService(firestore: freshDb);
        final freshBorrows = BorrowService(firestore: freshDb);
        await freshDb.collection('users').doc(admin.id).set(admin.toMap());
        await freshItems.addItem(
          namaAlat: 'Tripod Takara',
          kategori: 'Dokumentasi',
          deskripsi: 'Tripod aluminium 140cm',
          stokTotal: 2,
          kondisi: 'Baik',
        );
        final itemDoc = (await freshDb.collection('items').get()).docs.first;
        await freshDb.collection('items').doc(itemDoc.id).update({
          'stok_tersedia': 1,
        });

        final today = dateOnly(DateTime.now());
        final borrowRef = await freshDb.collection('borrowings').add({
          'user_id': student.id,
          'nama_peminjam': student.nama,
          'nim': student.nim,
          'item_id': itemDoc.id,
          'nama_alat': 'Tripod Takara',
          'jumlah': 1,
          'tanggal_pinjam': Timestamp.fromDate(
            today.subtract(const Duration(days: 4)),
          ),
          'tanggal_kembali': Timestamp.fromDate(
            today.subtract(const Duration(days: 2)),
          ),
          'alasan': 'Pelatihan desain',
          'status': 'borrowed',
          'created_at': Timestamp.fromDate(
            today.subtract(const Duration(days: 4)),
          ),
        });

        await tester.pumpWidget(
          wrap(
            AdminMainScreen(
              user: admin,
              authService: freshAuth,
              itemService: freshItems,
              borrowService: freshBorrows,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Catat Pengembalian'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -150),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Catat Pengembalian'));
        await tester.pumpAndSettle();

        // Denda keterlambatan 2 hari otomatis = Rp10.000
        expect(find.textContaining('Keterlambatan (2 hr'), findsOneWidget);
        await tester.tap(find.widgetWithText(ChoiceChip, 'Rusak Ringan'));
        await tester.pumpAndSettle();
        // + Rusak Ringan Rp25.000 = Total Rp35.000
        expect(find.text('Total Denda: Rp35.000'), findsOneWidget);

        await tester.ensureVisible(find.text('Selesaikan'));
        await tester.tap(find.text('Selesaikan'));
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        // Buka tab Permintaan -> filter Denda -> tandai lunas
        await tester.tap(find.text('Permintaan'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.widgetWithText(FilterChip, 'Denda'));
        await tester.tap(find.widgetWithText(FilterChip, 'Denda'));
        await tester.pumpAndSettle();

        expect(find.text('Total Denda: Rp35.000'), findsOneWidget);
        expect(find.text('Belum Lunas'), findsOneWidget);
        expect(find.text('Tandai Denda Lunas'), findsOneWidget);

        await tester.ensureVisible(find.text('Tandai Denda Lunas'));
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tandai Denda Lunas'));
        await tester.pumpAndSettle();
        expect(find.text('Konfirmasi Pelunasan Denda'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Tandai Lunas'));
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        expect(find.text('Lunas'), findsOneWidget);
        final updatedBorrow =
            (await freshDb.collection('borrowings').doc(borrowRef.id).get())
                .data()!;
        expect(updatedBorrow['total_denda'], 35000);
        expect(updatedBorrow['denda_lunas'], isTrue);
      },
    );
  });
}
