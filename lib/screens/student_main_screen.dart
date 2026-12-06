import 'package:flutter/material.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';
import '../widgets/inventory_catalog_view.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import 'borrowing_form_screen.dart';
import 'borrowing_main_screen.dart';

enum _HistoryView {
  active('Aktif'),
  finished('Selesai');

  const _HistoryView(this.label);
  final String label;
}

class StudentMainScreen extends StatefulWidget {
  const StudentMainScreen({super.key, required this.user});

  final UserModel user;

  @override
  State<StudentMainScreen> createState() => _StudentMainScreenState();
}

class _StudentMainScreenState extends State<StudentMainScreen> {
  final _borrowService = BorrowService();
  late final Stream<List<InventoryItem>> _itemsStream =
      ItemService().itemsStream();
  late final Stream<List<BorrowingRecord>> _myBorrowingsStream =
      _borrowService.userBorrowingsStream(widget.user.id);

  int _currentIndex = 0;
  _HistoryView _historyView = _HistoryView.active;
  final List<bool> _menuExpanded = [false, false, false];

  static const _titles = [
    'Dashboard Mahasiswa',
    'Katalog Inventaris',
    'Riwayat Peminjaman',
    'Profil Mahasiswa',
  ];

  void _openBorrowingMain() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BorrowingMainScreen(user: widget.user),
      ),
    );
  }

  void _openBorrowForm({String? itemId}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BorrowingFormScreen(
          user: widget.user,
          initialItemId: itemId,
        ),
      ),
    );
  }

  Future<void> _confirmCancel(BorrowingRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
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
      await _borrowService.cancelBorrowing(record.id);
      if (mounted) showAppSnack(context, 'Pengajuan peminjaman dibatalkan.');
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari SiMikro?'),
        content: const Text('Anda perlu login kembali untuk mengakses aplikasi.'),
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
    if (confirmed == true) await AuthService().logout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _currentIndex == 0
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
                return switch (_currentIndex) {
                  0 => _buildHomeTab(context, items, myBorrowings),
                  1 => InventoryCatalogView(items: items, user: widget.user),
                  2 => _buildHistoryTab(context, myBorrowings),
                  _ => _buildProfileTab(context, myBorrowings),
                };
              },
            );
          },
        ),
      ),
      bottomNavigationBar: _EditorialBottomNav(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
      ),
    );
  }

  Widget _buildHomeTab(
    BuildContext context,
    List<InventoryItem> items,
    List<BorrowingRecord> myBorrowings,
  ) {
    final theme = Theme.of(context);
    final student = widget.user;

    final totalItemTypes = items.length;
    final totalAvailableUnits =
        items.fold<int>(0, (sum, item) => sum + item.stokTersedia);
    final pendingCount =
        myBorrowings.where((b) => b.status == BorrowingStatus.pending).length;
    final activeCount = myBorrowings.where((b) => b.status.isActive).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: [
        // 1. Brand Header + Overlapping Identity Card
        Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.lg,
                64,
              ),
              decoration: BoxDecoration(
                color: AppColors.deepOlive,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: AppColors.charcoalOlive.withValues(alpha: 0.30),
                ),
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: CustomPaint(painter: _SiMikroLogoPainter()),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'SiMikro',
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.onPrimary,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Sistem Informasi Peminjaman Inventaris Mikroptik',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -40),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.sandBeige,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: AppColors.charcoalOlive.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      student.nama,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: AppColors.charcoalOlive,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'NIM ${student.nim} · ${student.role.label}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.charcoalOlive,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'SESI AKTIF · $activeCount PEMINJAMAN AKTIF',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // 2. Ringkasan Inventaris (3-column horizontal metric grid)
        Text(
          'RINGKASAN INVENTARIS',
          style: theme.textTheme.labelSmall?.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          decoration: BoxDecoration(
            color: AppColors.sandBeige.withValues(alpha: 0.30),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _EditorialMetricCell(
                    value: '$totalItemTypes'.padLeft(2, '0'),
                    label: 'Jenis Alat',
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.outlineVariant,
                ),
                Expanded(
                  child: _EditorialMetricCell(
                    value: '$totalAvailableUnits'.padLeft(2, '0'),
                    label: 'Unit Tersedia',
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.outlineVariant,
                ),
                Expanded(
                  child: _EditorialMetricCell(
                    value: '$pendingCount'.padLeft(2, '0'),
                    label: 'Pengajuan',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),

        // 3. Menu Utama (3 framed items with expandable descriptions)
        Text(
          'MENU UTAMA',
          style: theme.textTheme.labelSmall?.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _HomeMenuCard(
          title: 'Katalog Inventaris',
          description:
              'Telusuri seluruh daftar perangkat optik, kamera, audio, serta ketersediaan unit terkini.',
          isExpanded: _menuExpanded[0],
          isPrimary: true,
          onToggleExpand: () =>
              setState(() => _menuExpanded[0] = !_menuExpanded[0]),
          onTap: () => setState(() => _currentIndex = 1),
        ),
        const SizedBox(height: AppSpacing.sm),
        _HomeMenuCard(
          title: 'Peminjaman',
          description:
              'Ajukan permohonan peminjaman alat baru, lihat jadwal pemakaian, dan pantau tenggat kembali.',
          isExpanded: _menuExpanded[1],
          onToggleExpand: () =>
              setState(() => _menuExpanded[1] = !_menuExpanded[1]),
          onTap: _openBorrowingMain,
        ),
        const SizedBox(height: AppSpacing.sm),
        _HomeMenuCard(
          title: 'Riwayat & Profil',
          description:
              'Kelola ringkasan aktivitas mahasiswa, riwayat transaksi, dan pantau status pengajuan.',
          isExpanded: _menuExpanded[2],
          onToggleExpand: () =>
              setState(() => _menuExpanded[2] = !_menuExpanded[2]),
          onTap: () => setState(() => _currentIndex = 2),
        ),
      ],
    );
  }

  Widget _buildHistoryTab(
    BuildContext context,
    List<BorrowingRecord> myBorrowings,
  ) {
    final theme = Theme.of(context);

    final pendingCount =
        myBorrowings.where((b) => b.status == BorrowingStatus.pending).length;
    final borrowedCount =
        myBorrowings.where((b) => b.status == BorrowingStatus.borrowed).length;
    final returnedCount =
        myBorrowings.where((b) => b.status == BorrowingStatus.returned).length;

    final activeCount = myBorrowings.where((b) => b.status.isActive).length;
    final filtered = myBorrowings.where((record) {
      return _historyView == _HistoryView.active
          ? record.status.isActive
          : !record.status.isActive;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: [
        // 1. Centered Page Header Frame
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.deepOlive,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: AppColors.charcoalOlive.withValues(alpha: 0.30),
            ),
          ),
          child: Column(
            children: [
              Text(
                'Peminjaman Saya',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.onPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Pantau pengajuan dan aktivitas peminjaman',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.onPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // 2. Borrowing Summary Frame (3-column horizontal metrics)
        Container(
          decoration: BoxDecoration(
            color: AppColors.sandBeige.withValues(alpha: 0.30),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _EditorialMetricCell(
                    value: '$pendingCount',
                    label: 'Menunggu',
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.outlineVariant,
                ),
                Expanded(
                  child: _EditorialMetricCell(
                    value: '$borrowedCount',
                    label: 'Dipinjam',
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.outlineVariant,
                ),
                Expanded(
                  child: _EditorialMetricCell(
                    value: '$returnedCount',
                    label: 'Selesai',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // 3. Borrowing Status Filters (Aktif / Selesai)
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.warmLinen,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Row(
            children: _HistoryView.values.map((view) {
              final selected = _historyView == view;
              final count = view == _HistoryView.active
                  ? activeCount
                  : myBorrowings.length - activeCount;
              return Expanded(
                child: InkWell(
                  onTap: () => setState(() => _historyView = view),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color:
                          selected ? AppColors.deepOlive : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      '${view.label} ($count)',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: selected
                            ? AppColors.onPrimary
                            : AppColors.onSurfaceVariant,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // 4. List Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'RIWAYAT & PENGAJUAN',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            Text(
              '${filtered.length} TRANSAKSI',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        if (filtered.isEmpty)
          EmptyStateView(
            icon: Icons.history_toggle_off,
            message: _historyView == _HistoryView.active
                ? 'Tidak ada peminjaman aktif (Menunggu, Disetujui, Dipinjam).'
                : 'Belum ada riwayat peminjaman yang selesai.',
          )
        else
          ...filtered.map(
            (record) => Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.warmLinen,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md - 1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            record.namaAlat,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppColors.charcoalOlive,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            formatDateRange(
                              record.tanggalPinjam,
                              record.tanggalKembali,
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontFamily: 'monospace',
                              color: AppColors.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Alasan: ${record.alasan}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.charcoalOlive,
                            ),
                          ),
                          if (record.isOverdue) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Terlambat ${record.overdueDays} hari dari batas pengembalian (${formatDate(record.tanggalKembali)}). Segera kembalikan ke sekretariat.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (record.catatanAdmin != null &&
                              record.catatanAdmin!.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: AppColors.sandBeige
                                    .withValues(alpha: 0.30),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                                border: Border.all(
                                  color: AppColors.outlineVariant
                                      .withValues(alpha: 0.60),
                                ),
                              ),
                              child: Text(
                                'Catatan Admin: ${record.catatanAdmin}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                          if (record.status == BorrowingStatus.returned &&
                              record.tanggalDikembalikan != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Dikembalikan ${formatDate(record.tanggalDikembalikan!)} · Kondisi: ${record.kondisiKembali ?? '-'}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (record.status == BorrowingStatus.pending) ...[
                            const SizedBox(height: AppSpacing.xs),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => _confirmCancel(record),
                                icon: const Icon(
                                  Icons.cancel_outlined,
                                  size: 18,
                                  color: AppColors.error,
                                ),
                                label: const Text(
                                  'Batalkan Pengajuan',
                                  style: TextStyle(color: AppColors.error),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.sandBeige.withValues(alpha: 0.25),
                        border: Border(
                          top: BorderSide(
                            color: AppColors.outlineVariant
                                .withValues(alpha: 0.60),
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${record.jumlah} Unit',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontFamily: 'monospace',
                              color: AppColors.charcoalOlive,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          BorrowingStatusBadge.fromRecord(record),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProfileTab(
    BuildContext context,
    List<BorrowingRecord> myBorrowings,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final student = widget.user;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundColor: colorScheme.onPrimaryContainer,
                  child: const Icon(Icons.person, size: 32),
                ),
                const SizedBox(height: 12),
                Text(
                  student.nama,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    Chip(
                      avatar: const Icon(Icons.badge_outlined, size: 16),
                      label: Text('Peran: ${student.role.label}'),
                    ),
                    Chip(
                      avatar: const Icon(Icons.receipt_long_outlined, size: 16),
                      label: Text('${myBorrowings.length} Total Pengajuan'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Nama'),
                subtitle: Text(student.nama),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('NIM'),
                subtitle: Text(student.nim),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.email_outlined),
                title: const Text('Email'),
                subtitle: Text(student.email),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: const Text('Peran'),
                subtitle: Text(
                  '${student.role.label} (${student.role.firestoreValue})',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: ListTile(
            leading: const Icon(Icons.assignment_add),
            title: const Text('Halaman Utama Peminjaman'),
            subtitle: const Text('Buka katalog dan pengajuan alat'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openBorrowingMain,
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _confirmLogout,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red.shade700,
            side: BorderSide(color: Colors.red.shade200),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: const Icon(Icons.logout),
          label: const Text('Logout'),
        ),
      ],
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        child: Column(
          children: [
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _EditorialMetricCell extends StatelessWidget {
  const _EditorialMetricCell({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: AppTheme.monoMetric),
          const SizedBox(height: AppSpacing.xs),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeMenuCard extends StatelessWidget {
  const _HomeMenuCard({
    required this.title,
    required this.description,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.onTap,
    this.isPrimary = false,
  });

  final String title;
  final String description;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.warmLinen,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.charcoalOlive,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onToggleExpand,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      isExpanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: AppColors.onSurfaceVariant,
                    ),
                    tooltip: isExpanded
                        ? 'Sembunyikan deskripsi'
                        : 'Tampilkan deskripsi',
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.arrow_forward,
                    size: 18,
                    color: isPrimary
                        ? AppColors.deepOlive
                        : AppColors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.md,
              ),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: AppColors.outlineVariant.withValues(alpha: 0.60),
                  ),
                ),
              ),
              child: Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EditorialBottomNav extends StatelessWidget {
  const _EditorialBottomNav({
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const _items = [
    (icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Beranda'),
    (
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2,
      label: 'Katalog',
    ),
    (
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_today,
      label: 'Riwayat',
    ),
    (icon: Icons.person_outline, activeIcon: Icons.person, label: 'Profil'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.warmLinen,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md - 1),
            child: IntrinsicHeight(
              child: Row(
                children: List.generate(_items.length, (index) {
                  final item = _items[index];
                  final selected = index == currentIndex;
                  return Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.sandBeige.withValues(alpha: 0.55)
                            : Colors.transparent,
                        border: index > 0
                            ? Border(
                                left: BorderSide(
                                  color: AppColors.outlineVariant
                                      .withValues(alpha: 0.50),
                                ),
                              )
                            : null,
                      ),
                      child: InkWell(
                        onTap: () => onTap(index),
                        child: Stack(
                          children: [
                            if (selected)
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  height: 2,
                                  color: AppColors.deepOlive,
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.sm,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      selected ? item.activeIcon : item.icon,
                                      size: 20,
                                      color: selected
                                          ? AppColors.deepOlive
                                          : AppColors.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      item.label,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: selected
                                            ? AppColors.charcoalOlive
                                            : AppColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SiMikroLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 56;
    final cornerPaint = Paint()
      ..color = AppColors.onPrimary
      ..strokeWidth = 1.5 * s
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;

    // 4 corner brackets
    canvas.drawPath(
      Path()
        ..moveTo(10 * s, 16 * s)
        ..lineTo(10 * s, 10 * s)
        ..lineTo(16 * s, 10 * s),
      cornerPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(40 * s, 10 * s)
        ..lineTo(46 * s, 10 * s)
        ..lineTo(46 * s, 16 * s),
      cornerPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(10 * s, 40 * s)
        ..lineTo(10 * s, 46 * s)
        ..lineTo(16 * s, 46 * s),
      cornerPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(40 * s, 46 * s)
        ..lineTo(46 * s, 46 * s)
        ..lineTo(46 * s, 40 * s),
      cornerPaint,
    );

    // Crosshair lines
    final linePaint = Paint()
      ..color = AppColors.primaryContainer
      ..strokeWidth = 1.25 * s;
    canvas.drawLine(Offset(28 * s, 6 * s), Offset(28 * s, 17 * s), linePaint);
    canvas.drawLine(Offset(28 * s, 39 * s), Offset(28 * s, 50 * s), linePaint);
    canvas.drawLine(Offset(6 * s, 28 * s), Offset(17 * s, 28 * s), linePaint);
    canvas.drawLine(Offset(39 * s, 28 * s), Offset(50 * s, 28 * s), linePaint);

    // Center frame
    final frameRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(17 * s, 17 * s, 22 * s, 22 * s),
      Radius.circular(2 * s),
    );
    canvas.drawRRect(frameRect, Paint()..color = AppColors.deepOlive);
    canvas.drawRRect(
      frameRect,
      Paint()
        ..color = AppColors.onPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.75 * s,
    );

    // 2x2 inner grid
    canvas.drawRect(
      Rect.fromLTWH(21 * s, 21 * s, 6 * s, 6 * s),
      Paint()..color = AppColors.onPrimary,
    );
    canvas.drawRect(
      Rect.fromLTWH(29 * s, 21 * s, 6 * s, 6 * s),
      Paint()..color = AppColors.mutedOlive,
    );
    canvas.drawRect(
      Rect.fromLTWH(21 * s, 29 * s, 6 * s, 6 * s),
      Paint()..color = AppColors.mutedOlive,
    );
    canvas.drawRect(
      Rect.fromLTWH(29 * s, 29 * s, 6 * s, 6 * s),
      Paint()..color = AppColors.honeyGold,
    );

    // 4 axis dots
    canvas.drawCircle(
      Offset(28 * s, 6 * s),
      2 * s,
      Paint()..color = AppColors.honeyGold,
    );
    canvas.drawCircle(
      Offset(28 * s, 50 * s),
      2 * s,
      Paint()..color = AppColors.onPrimary,
    );
    canvas.drawCircle(
      Offset(6 * s, 28 * s),
      2 * s,
      Paint()..color = AppColors.onPrimary,
    );
    canvas.drawCircle(
      Offset(50 * s, 28 * s),
      2 * s,
      Paint()..color = AppColors.honeyGold,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
