import 'package:flutter/material.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
import '../theme/app_theme.dart';
import '../widgets/inventory_catalog_view.dart';
import '../widgets/profile_tab_view.dart';
import '../widgets/simikro_brand.dart';
import '../widgets/state_views.dart';
import 'borrowing_main_screen.dart';
import 'student/student_history_tab.dart';
import 'student/student_home_tab.dart';

class StudentMainScreen extends StatefulWidget {
  const StudentMainScreen({
    super.key,
    required this.user,
    this.authService,
    this.itemService,
    this.borrowService,
  });

  final UserModel user;
  final AuthService? authService;
  final ItemService? itemService;
  final BorrowService? borrowService;

  @override
  State<StudentMainScreen> createState() => _StudentMainScreenState();
}

class _StudentMainScreenState extends State<StudentMainScreen> {
  late final AuthService _authService = widget.authService ?? AuthService();
  late final ItemService _itemService = widget.itemService ?? ItemService();
  late final BorrowService _borrowService =
      widget.borrowService ?? BorrowService();

  int _borrowingsLimit = BorrowService.defaultStudentPageSize;
  late Stream<List<InventoryItem>> _itemsStream = _itemService.itemsStream();
  late Stream<List<BorrowingRecord>> _myBorrowingsStream =
      _borrowService.userBorrowingsStream(
        widget.user.id,
        limit: _borrowingsLimit,
      );

  int _currentIndex = 0;
  StudentHistoryView _historyView = StudentHistoryView.active;
  final List<bool> _menuExpanded = [false, false, false];

  static const _titles = [
    'Dashboard Mahasiswa',
    'Katalog Inventaris',
    'Riwayat Peminjaman',
    'Profil Mahasiswa',
  ];

  static const _navItems = [
    EditorialNavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home,
      label: 'Beranda',
    ),
    EditorialNavItem(
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2,
      label: 'Katalog',
    ),
    EditorialNavItem(
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_today,
      label: 'Riwayat',
    ),
    EditorialNavItem(
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      label: 'Profil',
    ),
  ];

  void _retry() {
    setState(() {
      _itemsStream = _itemService.itemsStream();
      _myBorrowingsStream = _borrowService.userBorrowingsStream(
        widget.user.id,
        limit: _borrowingsLimit,
      );
    });
  }

  void _loadMoreBorrowings() {
    setState(() {
      _borrowingsLimit += BorrowService.defaultStudentPageSize;
      _myBorrowingsStream = _borrowService.userBorrowingsStream(
        widget.user.id,
        limit: _borrowingsLimit,
      );
    });
  }

  void _goToActiveHistory() {
    setState(() {
      _historyView = StudentHistoryView.active;
      _currentIndex = 2;
    });
  }

  Future<void> _openBorrowingMain() async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BorrowingMainScreen(
          user: widget.user,
          itemService: _itemService,
          borrowService: _borrowService,
        ),
      ),
    );
    if (mounted && submitted == true) {
      _goToActiveHistory();
    }
  }

  Future<void> _confirmCancel(BorrowingRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.warmLinen,
          title: const Text('Batalkan Pengajuan?'),
          content: Text(
            'Pengajuan peminjaman ${record.namaAlat} (${record.jumlah} unit) akan dibatalkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Kembali'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Ya, Batalkan'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    try {
      await _borrowService.cancelBorrowing(
        record.id,
        userId: widget.user.id,
      );
      if (mounted) showAppSnack(context, 'Pengajuan peminjaman dibatalkan.');
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.warmLinen,
        title: const Text('Keluar dari SiMikro?'),
        content: const Text(
          'Anda perlu login kembali untuk mengakses aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _authService.logout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: (_currentIndex == 0 || _currentIndex == 3)
          ? null
          : AppBar(title: Text(_titles[_currentIndex])),
      body: SafeArea(
        child: StreamBuilder<List<InventoryItem>>(
          stream: _itemsStream,
          builder: (context, itemSnap) {
            return StreamBuilder<List<BorrowingRecord>>(
              stream: _myBorrowingsStream,
              builder: (context, borrowSnap) {
                if (itemSnap.hasError || borrowSnap.hasError) {
                  return ErrorStateView(
                    error: itemSnap.error ?? borrowSnap.error,
                    onRetry: _retry,
                  );
                }
                if (_currentIndex != 3 &&
                    (itemSnap.connectionState == ConnectionState.waiting ||
                        borrowSnap.connectionState ==
                            ConnectionState.waiting)) {
                  return const LoadingView(message: 'Memuat data...');
                }
                final items = itemSnap.data ?? const <InventoryItem>[];
                final myBorrowings =
                    borrowSnap.data ?? const <BorrowingRecord>[];
                final hasMore = myBorrowings.length >= _borrowingsLimit;

                return switch (_currentIndex) {
                  0 => StudentHomeTab(
                      student: widget.user,
                      items: items,
                      myBorrowings: myBorrowings,
                      menuExpanded: _menuExpanded,
                      onToggleMenuExpand: (i) => setState(
                        () => _menuExpanded[i] = !_menuExpanded[i],
                      ),
                      onOpenCatalog: () => setState(() => _currentIndex = 1),
                      onOpenBorrowing: _openBorrowingMain,
                      onOpenHistory: () => setState(() => _currentIndex = 2),
                    ),
                  1 => InventoryCatalogView(
                      items: items,
                      user: widget.user,
                      itemService: _itemService,
                      borrowService: _borrowService,
                      onBorrowingSubmitted: _goToActiveHistory,
                    ),
                  2 => StudentHistoryTab(
                      myBorrowings: myBorrowings,
                      historyView: _historyView,
                      onChangeView: (view) =>
                          setState(() => _historyView = view),
                      onCancelPending: _confirmCancel,
                      hasMore: hasMore,
                      onLoadMore: _loadMoreBorrowings,
                    ),
                  _ => ProfileTabView(
                      user: widget.user,
                      authService: _authService,
                      roleSubtitle: 'Mahasiswa HMP Mikroptik',
                      badges: [
                        (
                          icon: Icons.badge_outlined,
                          label: 'NIM: ${widget.user.nim}',
                        ),
                        (
                          icon: Icons.receipt_long_outlined,
                          label: '${myBorrowings.length} Riwayat Dimuat',
                        ),
                      ],
                      extraSections: [
                        Material(
                          color: AppColors.warmLinen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            side: const BorderSide(
                              color: AppColors.outlineVariant,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: const Icon(
                              Icons.assignment_add,
                              color: AppColors.deepOlive,
                            ),
                            title: const Text('Halaman Utama Peminjaman'),
                            subtitle: const Text(
                              'Buka katalog dan pengajuan alat',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: _openBorrowingMain,
                          ),
                        ),
                      ],
                      onLogout: _confirmLogout,
                    ),
                };
              },
            );
          },
        ),
      ),
      bottomNavigationBar: EditorialBottomNav(
        items: _navItems,
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
      ),
    );
  }
}
