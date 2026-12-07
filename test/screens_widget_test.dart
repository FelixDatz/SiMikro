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
  });
}
