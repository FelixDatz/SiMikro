import 'package:flutter/material.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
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
      appBar: AppBar(title: Text(_titles[_currentIndex])),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Katalog',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            selectedIcon: Icon(Icons.history),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab(
    BuildContext context,
    List<InventoryItem> items,
    List<BorrowingRecord> myBorrowings,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final student = widget.user;

    final pendingCount =
        myBorrowings.where((b) => b.status == BorrowingStatus.pending).length;
    final borrowedCount =
        myBorrowings.where((b) => b.status == BorrowingStatus.borrowed).length;
    final returnedCount =
        myBorrowings.where((b) => b.status == BorrowingStatus.returned).length;

    // Aktif diprioritaskan, lalu riwayat terbaru.
    final recentBorrowings = [
      ...myBorrowings.where((b) => b.status.isActive),
      ...myBorrowings.where((b) => !b.status.isActive),
    ].take(3).toList();
    final availableItems =
        items.where((item) => item.isAvailable).take(3).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          color: colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                      child: const Icon(Icons.school_outlined),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Halo, ${student.nama}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'NIM ${student.nim} • ${student.role.label}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _openBorrowingMain,
                        icon: const Icon(Icons.inventory_2_outlined, size: 18),
                        label: const Text('Ajukan Peminjaman'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () => _openBorrowForm(),
                      icon: const Icon(Icons.edit_note, size: 18),
                      label: const Text('Form'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _MiniStatCard(
                label: 'Pending',
                value: '$pendingCount',
                color: Colors.orange.shade800,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniStatCard(
                label: 'Dipinjam',
                value: '$borrowedCount',
                color: Colors.indigo.shade700,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniStatCard(
                label: 'Selesai',
                value: '$returnedCount',
                color: Colors.green.shade700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                'Peminjaman Aktif & Terbaru',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _currentIndex = 2),
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (recentBorrowings.isEmpty)
          const EmptyStateView(
            icon: Icons.receipt_long_outlined,
            message: 'Belum ada peminjaman. Ajukan peminjaman pertama Anda!',
          )
        else
          ...recentBorrowings.map(
            (record) => Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              child: ListTile(
                title: Text(
                  record.namaAlat,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${record.jumlah} unit • ${formatDateRange(record.tanggalPinjam, record.tanggalKembali)}',
                ),
                trailing: BorrowingStatusBadge.fromRecord(record),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Alat Tersedia',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _currentIndex = 1),
              child: const Text('Lihat Katalog'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (availableItems.isEmpty)
          const EmptyStateView(
            icon: Icons.inventory_2_outlined,
            message: 'Belum ada alat yang tersedia saat ini.',
          ),
        ...availableItems.map(
          (item) => Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: ListTile(
              leading: ItemAvatar(
                kategori: item.kategori,
                imageUrl: item.imageUrl,
              ),
              title: Text(
                item.namaAlat,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${item.kategori} • Tersedia ${item.stokTersedia}/${item.stokTotal}',
              ),
              trailing: FilledButton.tonal(
                onPressed: () => _openBorrowForm(itemId: item.id),
                child: const Text('Pinjam'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab(
    BuildContext context,
    List<BorrowingRecord> myBorrowings,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final activeCount = myBorrowings.where((b) => b.status.isActive).length;
    final filtered = myBorrowings.where((record) {
      return _historyView == _HistoryView.active
          ? record.status.isActive
          : !record.status.isActive;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<_HistoryView>(
          segments: _HistoryView.values
              .map(
                (view) => ButtonSegment<_HistoryView>(
                  value: view,
                  label: Text(
                    view == _HistoryView.active
                        ? '${view.label} ($activeCount)'
                        : '${view.label} (${myBorrowings.length - activeCount})',
                  ),
                  icon: Icon(
                    view == _HistoryView.active
                        ? Icons.pending_actions
                        : Icons.task_alt,
                  ),
                ),
              )
              .toList(),
          selected: {_historyView},
          onSelectionChanged: (selection) =>
              setState(() => _historyView = selection.first),
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          EmptyStateView(
            icon: Icons.history_toggle_off,
            message: _historyView == _HistoryView.active
                ? 'Tidak ada peminjaman aktif (Menunggu, Disetujui, Dipinjam).'
                : 'Belum ada riwayat peminjaman yang selesai.',
          )
        else
          ...filtered.map(
            (record) => Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.namaAlat,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${record.jumlah} unit • ${formatDateRange(record.tanggalPinjam, record.tanggalKembali)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        BorrowingStatusBadge.fromRecord(record),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Alasan: ${record.alasan}',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (record.isOverdue) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Terlambat ${record.overdueDays} hari dari batas pengembalian (${formatDate(record.tanggalKembali)}). Segera kembalikan ke sekretariat.',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.red.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (record.catatanAdmin != null &&
                        record.catatanAdmin!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Catatan Admin: ${record.catatanAdmin}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                    if (record.status == BorrowingStatus.returned &&
                        record.tanggalDikembalikan != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Dikembalikan ${formatDate(record.tanggalDikembalikan!)} • Kondisi: ${record.kondisiKembali ?? '-'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    if (record.status == BorrowingStatus.pending) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => _confirmCancel(record),
                          icon: Icon(
                            Icons.cancel_outlined,
                            size: 18,
                            color: Colors.red.shade700,
                          ),
                          label: Text(
                            'Batalkan Pengajuan',
                            style: TextStyle(color: Colors.red.shade700),
                          ),
                        ),
                      ),
                    ],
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
