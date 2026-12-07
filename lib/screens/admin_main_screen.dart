import 'package:flutter/material.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
import '../theme/app_theme.dart';
import '../utils/borrow_rules.dart';
import '../widgets/profile_tab_view.dart';
import '../widgets/simikro_brand.dart';
import '../widgets/state_views.dart';
import 'admin/admin_dashboard_tab.dart';
import 'admin/admin_dialogs.dart';
import 'admin/admin_inventory_tab.dart';
import 'admin/admin_requests_tab.dart';

class AdminMainScreen extends StatefulWidget {
  const AdminMainScreen({
    super.key,
    required this.user,
    this.authService,
    this.itemService,
    this.borrowService,
    this.onPickImage,
  });

  final UserModel user;
  final AuthService? authService;
  final ItemService? itemService;
  final BorrowService? borrowService;
  final InventoryImagePicker? onPickImage;

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  late final AuthService _authService = widget.authService ?? AuthService();
  late final ItemService _itemService = widget.itemService ?? ItemService();
  late final BorrowService _borrowService =
      widget.borrowService ?? BorrowService();

  int _borrowingsLimit = BorrowService.defaultAdminPageSize;
  late Stream<List<InventoryItem>> _itemsStream = _itemService.itemsStream();
  late Stream<List<BorrowingRecord>> _borrowingsStream =
      _borrowService.allBorrowingsStream(limit: _borrowingsLimit);

  int _currentIndex = 0;
  bool _seeding = false;
  bool _syncingSchedules = false;
  String? _lastSyncSignature;
  AdminRequestFilter _requestFilter = AdminRequestFilter.all;

  static const _navItems = [
    EditorialNavItem(
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard,
      label: 'Dashboard',
    ),
    EditorialNavItem(
      icon: Icons.assignment_outlined,
      activeIcon: Icons.assignment,
      label: 'Permintaan',
    ),
    EditorialNavItem(
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2,
      label: 'Inventaris',
    ),
    EditorialNavItem(
      icon: Icons.admin_panel_settings_outlined,
      activeIcon: Icons.admin_panel_settings,
      label: 'Profil',
    ),
  ];

  void _retry() {
    setState(() {
      _itemsStream = _itemService.itemsStream();
      _borrowingsStream =
          _borrowService.allBorrowingsStream(limit: _borrowingsLimit);
      _lastSyncSignature = null;
    });
  }

  void _loadMoreBorrowings() {
    setState(() {
      _borrowingsLimit += BorrowService.defaultAdminPageSize;
      _borrowingsStream =
          _borrowService.allBorrowingsStream(limit: _borrowingsLimit);
    });
  }

  void _maybeSyncSchedules(
    List<InventoryItem> items,
    List<BorrowingRecord> borrowings,
  ) {
    if (_syncingSchedules || items.isEmpty) return;
    final activeIds = borrowings
        .where((b) => b.status.reservesStock)
        .map((b) => '${b.id}:${b.status.name}')
        .join(',');
    final itemKeys = items
        .map((i) => '${i.id}:${i.activeSchedules.keys.join("|")}')
        .join(';');
    final sig = '$activeIds#$itemKeys';
    if (_lastSyncSignature == sig) return;
    _lastSyncSignature = sig;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _syncingSchedules) return;
      _syncingSchedules = true;
      try {
        await _borrowService.syncActiveSchedules(
          items: items,
          borrowings: borrowings,
        );
      } catch (_) {
        // Sinkronisasi jadwal bersifat best-effort saat admin membuka panel.
      } finally {
        _syncingSchedules = false;
      }
    });
  }

  void _showFeedback(String message, {bool error = false}) {
    if (!mounted) return;
    showAppSnack(context, message, error: error);
  }

  Future<void> _runAction(
    Future<void> Function() action,
    String successMessage,
  ) =>
      _runActionWithMessage(() async {
        await action();
        return successMessage;
      });

  Future<void> _runActionWithMessage(Future<String> Function() action) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    try {
      final message = await action();
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      _showFeedback(message);
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      _showFeedback(friendlyError(e), error: true);
    }
  }

  Future<void> _seedItems() async {
    setState(() => _seeding = true);
    try {
      final added = await _itemService.seedInitialItems();
      _showFeedback(
        added > 0
            ? '$added alat inventaris awal berhasil ditambahkan.'
            : 'Data awal sudah lengkap, tidak ada alat baru yang ditambahkan.',
      );
    } catch (e) {
      _showFeedback(friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  Future<void> _handleDecision(
    BorrowingRecord record, {
    required bool approve,
  }) async {
    final note = await showDecisionDialog(context, record, approve: approve);
    if (!mounted || note == null) return;
    if (!approve && note.trim().isEmpty) {
      _showFeedback('Alasan penolakan wajib diisi.', error: true);
      return;
    }
    await _runAction(
      () => approve
          ? _borrowService.approveBorrowing(record, note: note)
          : _borrowService.rejectBorrowing(record.id, note: note),
      approve
          ? 'Pengajuan disetujui dan siap serah terima.'
          : 'Pengajuan peminjaman ditolak.',
    );
  }

  Future<void> _handleHandOver(BorrowingRecord record) async {
    final note = await showHandOverDialog(context, record);
    if (!mounted || note == null) return;
    await _runAction(
      () => _borrowService.handOver(record.id, note: note),
      'Serah terima dicatat. Stok tersedia telah dikurangi.',
    );
  }

  Future<void> _handleCancelApproved(BorrowingRecord record) async {
    final note = await showCancelApprovedDialog(context, record);
    if (!mounted || note == null) return;
    if (note.trim().isEmpty) {
      _showFeedback('Alasan pembatalan wajib diisi.', error: true);
      return;
    }
    await _runAction(
      () => _borrowService.cancelApprovedBorrowing(record.id, note: note),
      'Persetujuan dibatalkan dan jadwal alat telah dibebaskan.',
    );
  }

  Future<void> _handleReturn(BorrowingRecord record) async {
    final result = await showReturnDialog(context, record);
    if (!mounted || result == null) return;
    await _runAction(
      () => _borrowService.returnItem(
        record.id,
        kondisiKembali: result.kondisi,
        note: result.note,
        dendaTerlambat: result.dendaTerlambat,
        dendaKerusakan: result.dendaKerusakan,
        dendaLunas: result.dendaLunas,
      ),
      result.totalDenda > 0
          ? 'Pengembalian dicatat dengan denda ${formatRupiah(result.totalDenda)}.'
          : 'Pengembalian dicatat dan stok tersedia telah dikembalikan.',
    );
  }

  Future<void> _handleMarkFinePaid(BorrowingRecord record) async {
    final confirmed = await showMarkFinePaidDialog(context, record);
    if (!mounted || !confirmed) return;
    await _runAction(
      () => _borrowService.markFinePaid(record.id),
      'Denda ${formatRupiah(record.totalDenda)} ditandai sudah lunas.',
    );
  }

  Future<void> _handleCancelExpiredApproved() async {
    await _runActionWithMessage(() async {
      final count = await _borrowService.cancelExpiredApprovedBorrowings();
      return count > 0
          ? '$count jadwal kedaluwarsa berhasil dibatalkan otomatis.'
          : 'Tidak ada jadwal disetujui yang kedaluwarsa.';
    });
  }

  Future<void> _handleInventoryForm({InventoryItem? existing}) async {
    final result = await showInventoryFormDialog(
      context,
      existing: existing,
      onPickImage: widget.onPickImage,
    );
    if (!mounted || result == null) return;

    if (existing == null) {
      await _runAction(
        () => _itemService.addItem(
          namaAlat: result.namaAlat,
          kategori: result.kategori,
          deskripsi: result.deskripsi,
          stokTotal: result.stokTotal,
          stokRusak: result.stokRusak,
          kondisi: result.kondisi,
          imageUrl: result.imageUrl,
        ),
        'Alat "${result.namaAlat}" berhasil ditambahkan ke inventaris.',
      );
    } else {
      await _runAction(
        () => _itemService.updateItem(
          itemId: existing.id,
          namaAlat: result.namaAlat,
          kategori: result.kategori,
          deskripsi: result.deskripsi,
          stokTotal: result.stokTotal,
          stokRusak: result.stokRusak,
          kondisi: result.kondisi,
          imageUrl: result.imageUrl,
        ),
        'Data alat "${result.namaAlat}" berhasil diperbarui.',
      );
    }
  }

  Future<void> _handleDeleteItem(InventoryItem item) async {
    final confirmed = await showDeleteItemDialog(context, item);
    if (!mounted || !confirmed) return;
    await _runActionWithMessage(() async {
      final archived = await _itemService.deleteItem(item.id);
      return archived
          ? 'Alat "${item.namaAlat}" diarsipkan karena memiliki riwayat transaksi.'
          : 'Alat "${item.namaAlat}" berhasil dihapus.';
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.warmLinen,
        title: const Text('Keluar dari SiMikro?'),
        content: const Text(
          'Anda perlu login kembali untuk mengelola inventaris.',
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
      body: SafeArea(
        child: StreamBuilder<List<InventoryItem>>(
          stream: _itemsStream,
          builder: (context, itemSnap) {
            return StreamBuilder<List<BorrowingRecord>>(
              stream: _borrowingsStream,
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
                  return const LoadingView(message: 'Memuat data Firestore...');
                }
                final items = itemSnap.data ?? const <InventoryItem>[];
                final borrowings =
                    borrowSnap.data ?? const <BorrowingRecord>[];
                if (itemSnap.hasData && borrowSnap.hasData) {
                  _maybeSyncSchedules(items, borrowings);
                }
                final hasMore = borrowings.length >= _borrowingsLimit;

                return switch (_currentIndex) {
                  0 => AdminDashboardTab(
                      admin: widget.user,
                      items: items,
                      borrowings: borrowings,
                      seeding: _seeding,
                      onSeedItems: _seedItems,
                      onOpenPendingRequests: () => setState(() {
                        _requestFilter = AdminRequestFilter.pending;
                        _currentIndex = 1;
                      }),
                      onOpenAllRequests: () => setState(() {
                        _requestFilter = AdminRequestFilter.all;
                        _currentIndex = 1;
                      }),
                      onCancelExpiredApproved: _handleCancelExpiredApproved,
                      onApprove: (r) => _handleDecision(r, approve: true),
                      onReject: (r) => _handleDecision(r, approve: false),
                      onHandOver: _handleHandOver,
                      onCancelApproved: _handleCancelApproved,
                      onReturn: _handleReturn,
                      onMarkFinePaid: _handleMarkFinePaid,
                    ),
                  1 => AdminRequestsTab(
                      allBorrowings: borrowings,
                      filter: _requestFilter,
                      onFilterChanged: (f) => setState(() => _requestFilter = f),
                      hasMore: hasMore,
                      onLoadMore: _loadMoreBorrowings,
                      onExport: (filtered, label) => showExportReportDialog(
                        context,
                        records: filtered,
                        adminName: widget.user.nama,
                        filterLabel: label,
                        onFeedback: _showFeedback,
                      ),
                      onApprove: (r) => _handleDecision(r, approve: true),
                      onReject: (r) => _handleDecision(r, approve: false),
                      onHandOver: _handleHandOver,
                      onCancelApproved: _handleCancelApproved,
                      onReturn: _handleReturn,
                      onMarkFinePaid: _handleMarkFinePaid,
                    ),
                  2 => AdminInventoryTab(
                      admin: widget.user,
                      allItems: items,
                      borrowings: borrowings,
                      seeding: _seeding,
                      onSeedItems: _seedItems,
                      onEditItem: (item) => _handleInventoryForm(existing: item),
                      onDeleteItem: _handleDeleteItem,
                    ),
                  _ => ProfileTabView(
                      user: widget.user,
                      authService: _authService,
                      roleSubtitle: 'Pengelola Inventaris HMP Mikroptik',
                      badges: [
                        (
                          icon: Icons.inventory_2_outlined,
                          label: '${items.length} Jenis Alat',
                        ),
                        (
                          icon: Icons.receipt_long_outlined,
                          label: '${borrowings.length} Transaksi Dimuat',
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
                          child: Column(
                            children: [
                              ListTile(
                                leading: const Icon(
                                  Icons.cloud_upload_outlined,
                                  color: AppColors.deepOlive,
                                ),
                                title: const Text('Seeder Data Awal Inventaris'),
                                subtitle: Text(
                                  items.isEmpty
                                      ? 'Koleksi items kosong — isi 6 alat awal.'
                                      : 'Tambahkan alat awal yang belum ada (${items.length} alat saat ini).',
                                ),
                                trailing: _seeding
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.chevron_right),
                                onTap: _seeding ? null : _seedItems,
                              ),
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(
                                  Icons.download_outlined,
                                  color: AppColors.deepOlive,
                                ),
                                title: const Text('Ekspor Laporan Peminjaman'),
                                subtitle: const Text(
                                  'Unduh PDF atau salin CSV dari transaksi yang dimuat',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => showExportReportDialog(
                                  context,
                                  records: borrowings,
                                  adminName: widget.user.nama,
                                  filterLabel: 'Semua Dimuat',
                                  onFeedback: _showFeedback,
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(
                                  Icons.event_busy_outlined,
                                  color: AppColors.deepOlive,
                                ),
                                title: const Text('Bersihkan Jadwal Kedaluwarsa'),
                                subtitle: const Text(
                                  'Batalkan status Disetujui yang melewati tanggal kembali',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: _handleCancelExpiredApproved,
                              ),
                            ],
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
      floatingActionButton: _currentIndex == 2
          ? FloatingActionButton.extended(
              onPressed: () => _handleInventoryForm(),
              backgroundColor: AppColors.deepOlive,
              foregroundColor: AppColors.onPrimary,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Alat'),
            )
          : null,
      bottomNavigationBar: EditorialBottomNav(
        items: _navItems,
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
      ),
    );
  }
}
