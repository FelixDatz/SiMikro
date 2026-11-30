import 'package:flutter/material.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
import '../utils/date_formatter.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import 'item_detail_screen.dart';

enum _AdminRequestFilter {
  all('Semua'),
  pending('Pending'),
  approved('Serah Terima'),
  borrowed('Dipinjam'),
  history('Riwayat');

  const _AdminRequestFilter(this.label);
  final String label;
}

class AdminMainScreen extends StatefulWidget {
  const AdminMainScreen({super.key, required this.user});

  final UserModel user;

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  final _itemService = ItemService();
  final _borrowService = BorrowService();
  late final Stream<List<InventoryItem>> _itemsStream =
      _itemService.itemsStream();
  late final Stream<List<BorrowingRecord>> _borrowingsStream =
      _borrowService.allBorrowingsStream();

  int _currentIndex = 0;
  String _inventoryCategory = 'Semua';
  bool _seeding = false;
  _AdminRequestFilter _requestFilter = _AdminRequestFilter.all;
  final _inventorySearchController = TextEditingController();

  static const _titles = [
    'Dashboard Admin',
    'Permintaan Peminjaman',
    'Manajemen Inventaris',
    'Profil Admin',
  ];

  static const _defaultCategories = kItemCategories;
  static const _conditionOptions = kItemConditions;

  @override
  void dispose() {
    _inventorySearchController.dispose();
    super.dispose();
  }

  void _showFeedback(String message, {bool error = false}) {
    if (!mounted) return;
    showAppSnack(context, message, error: error);
  }

  /// Menjalankan aksi async dengan dialog loading + SnackBar hasil.
  Future<void> _runAction(
    Future<void> Function() action,
    String successMessage,
  ) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      await action();
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      _showFeedback(successMessage);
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

  Future<void> _confirmDelete(InventoryItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.delete_outline, color: Colors.red.shade700),
        title: const Text('Hapus Alat?'),
        content: Text(
          '"${item.namaAlat}" akan dihapus permanen dari inventaris. '
          'Penghapusan ditolak jika alat masih disetujui/sedang dipinjam.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _runAction(
      () => _itemService.deleteItem(item.id),
      'Alat "${item.namaAlat}" berhasil dihapus.',
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari SiMikro?'),
        content: const Text('Anda perlu login kembali untuk mengelola inventaris.'),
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

  Future<void> _showDecisionDialog(
    BorrowingRecord record, {
    required bool approve,
  }) async {
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(approve ? 'Setujui Peminjaman' : 'Tolak Peminjaman'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${record.namaPeminjam} mengajukan ${record.jumlah} unit ${record.namaAlat}.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: approve
                        ? 'Catatan Admin (opsional)'
                        : 'Alasan Penolakan',
                    hintText: approve
                        ? 'Contoh: Ambil di sekretariat mulai pukul 09.00'
                        : 'Contoh: Alat digunakan untuk agenda wajib himpunan',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(approve ? 'Setujui' : 'Tolak'),
            ),
          ],
        );
      },
    );

    final note = noteController.text;
    noteController.dispose();

    if (!mounted || confirmed != true) return;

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

  Future<void> _showHandOverDialog(BorrowingRecord record) async {
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Konfirmasi Serah Terima'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Serahkan ${record.jumlah} unit ${record.namaAlat} kepada ${record.namaPeminjam}? '
                  'Stok tersedia akan berkurang otomatis sesuai jumlah pinjaman.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan Serah Terima (opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Serahkan Alat'),
            ),
          ],
        );
      },
    );

    final note = noteController.text;
    noteController.dispose();

    if (!mounted || confirmed != true) return;

    await _runAction(
      () => _borrowService.handOver(record.id, note: note),
      'Serah terima dicatat. Stok tersedia telah dikurangi.',
    );
  }

  Future<void> _showReturnDialog(BorrowingRecord record) async {
    final noteController = TextEditingController();
    var selectedCondition = 'Baik';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Catat Pengembalian Alat'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Terima kembali ${record.jumlah} unit ${record.namaAlat} dari ${record.namaPeminjam}.',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Kondisi Alat Saat Dikembalikan',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: kItemConditions
                          .map((option) {
                        return ChoiceChip(
                          label: Text(option),
                          selected: selectedCondition == option,
                          onSelected: (_) => setDialogState(
                            () => selectedCondition = option,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Catatan Pengembalian (opsional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Selesaikan'),
                ),
              ],
            );
          },
        );
      },
    );

    final note = noteController.text;
    noteController.dispose();

    if (!mounted || confirmed != true) return;

    await _runAction(
      () => _borrowService.returnItem(
        record.id,
        kondisiKembali: selectedCondition,
        note: note,
      ),
      'Pengembalian dicatat dan stok tersedia telah dikembalikan.',
    );
  }

  Future<void> _showInventoryFormDialog({InventoryItem? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: existing?.namaAlat ?? '');
    final descController = TextEditingController(
      text: existing?.deskripsi ?? '',
    );
    final totalController = TextEditingController(
      text: existing != null ? '${existing.stokTotal}' : '1',
    );
    final imageController = TextEditingController(
      text: existing?.imageUrl ?? '',
    );

    var selectedCategory = _defaultCategories.contains(existing?.kategori)
        ? existing!.kategori
        : _defaultCategories.first;
    var selectedCondition = _conditionOptions.contains(existing?.kondisi)
        ? existing!.kondisi
        : _conditionOptions.first;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(existing == null ? 'Tambah Alat Baru' : 'Edit Alat'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nama Alat',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Nama alat wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Kategori',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _defaultCategories.map((cat) {
                          return ChoiceChip(
                            label: Text(cat),
                            selected: selectedCategory == cat,
                            onSelected: (_) =>
                                setDialogState(() => selectedCategory = cat),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: descController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Deskripsi Alat',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Deskripsi wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: totalController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Stok Total',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) {
                                final parsed = int.tryParse(v?.trim() ?? '');
                                if (parsed == null || parsed <= 0) {
                                  return 'Minimal 1';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      if (existing != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Saat ini ${existing.stokTersedia}/${existing.stokTotal} tersedia, '
                          '${existing.stokDipinjam} unit sedang dipinjam. Stok tersedia '
                          'disesuaikan otomatis mengikuti stok total baru.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: imageController,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'URL Gambar (opsional)',
                          hintText: 'https://...',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final text = v?.trim() ?? '';
                          if (text.isEmpty) return null;
                          final uri = Uri.tryParse(text);
                          if (uri == null || !uri.hasScheme) {
                            return 'URL tidak valid.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Kondisi Alat',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _conditionOptions.map((cond) {
                          return ChoiceChip(
                            label: Text(cond),
                            selected: selectedCondition == cond,
                            onSelected: (_) =>
                                setDialogState(() => selectedCondition = cond),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    final nama = nameController.text.trim();
    final deskripsi = descController.text.trim();
    final stokTotal = int.tryParse(totalController.text.trim()) ?? 0;
    final imageUrl = imageController.text.trim();

    nameController.dispose();
    descController.dispose();
    totalController.dispose();
    imageController.dispose();

    if (!mounted || saved != true) return;

    if (existing == null) {
      await _runAction(
        () => _itemService.addItem(
          namaAlat: nama,
          kategori: selectedCategory,
          deskripsi: deskripsi,
          stokTotal: stokTotal,
          kondisi: selectedCondition,
          imageUrl: imageUrl,
        ),
        'Alat "$nama" berhasil ditambahkan ke inventaris.',
      );
    } else {
      await _runAction(
        () => _itemService.updateItem(
          itemId: existing.id,
          namaAlat: nama,
          kategori: selectedCategory,
          deskripsi: deskripsi,
          stokTotal: stokTotal,
          kondisi: selectedCondition,
          imageUrl: imageUrl,
        ),
        'Data alat "$nama" berhasil diperbarui.',
      );
    }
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
              stream: _borrowingsStream,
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
                  return const LoadingView(message: 'Memuat data Firestore...');
                }
                final items = itemSnap.data ?? const <InventoryItem>[];
                final borrowings =
                    borrowSnap.data ?? const <BorrowingRecord>[];
                return switch (_currentIndex) {
                  0 => _buildDashboardTab(context, items, borrowings),
                  1 => _buildRequestsTab(context, borrowings),
                  2 => _buildInventoryTab(context, items, borrowings),
                  _ => _buildProfileTab(context, items),
                };
              },
            );
          },
        ),
      ),
      floatingActionButton: _currentIndex == 2
          ? FloatingActionButton.extended(
              onPressed: () => _showInventoryFormDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Alat'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Permintaan',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_outlined),
            selectedIcon: Icon(Icons.inventory),
            label: 'Inventaris',
          ),
          NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: Icon(Icons.admin_panel_settings),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTab(
    BuildContext context,
    List<InventoryItem> items,
    List<BorrowingRecord> borrowings,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final admin = widget.user;

    final totalUnits = items.fold(0, (sum, i) => sum + i.stokTotal);
    final availableUnits = items.fold(0, (sum, i) => sum + i.stokTersedia);
    final borrowedList =
        borrowings.where((b) => b.status == BorrowingStatus.borrowed).toList();
    final borrowedUnits = borrowedList.fold(0, (sum, b) => sum + b.jumlah);
    final overdueCount = borrowedList.where((b) => b.isOverdue).length;

    final pendingList = borrowings
        .where((b) => b.status == BorrowingStatus.pending)
        .toList();
    final activeHandoverList = borrowings
        .where(
          (b) =>
              b.status == BorrowingStatus.approved ||
              b.status == BorrowingStatus.borrowed,
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          color: colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  child: const Icon(Icons.admin_panel_settings_outlined),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dashboard Admin SiMikro',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${admin.nama} • Pengelola Inventaris HMP Mikroptik',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                icon: Icons.category_outlined,
                label: 'Total Inventaris',
                value: '${items.length} alat',
                subtitle: '$totalUnits total unit',
                accentColor: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MetricCard(
                icon: Icons.check_box_outlined,
                label: 'Stok Tersedia',
                value: '$availableUnits unit',
                subtitle: 'Siap dipinjam',
                accentColor: Colors.green.shade700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                icon: Icons.pending_actions,
                label: 'Perlu Persetujuan',
                value: '${pendingList.length}',
                subtitle: 'Status pending',
                accentColor: Colors.orange.shade800,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MetricCard(
                icon: Icons.sync_alt,
                label: 'Sedang Dipinjam',
                value: '$borrowedUnits unit',
                subtitle: overdueCount > 0
                    ? '$overdueCount terlambat kembali'
                    : 'Semua tepat waktu',
                accentColor: overdueCount > 0
                    ? Colors.red.shade700
                    : Colors.indigo.shade700,
              ),
            ),
          ],
        ),
        if (items.isEmpty) ...[
          const SizedBox(height: 14),
          EmptyStateView(
            icon: Icons.inventory_2_outlined,
            message:
                'Koleksi items masih kosong. Isi data awal inventaris HMP Mikroptik agar aplikasi siap diuji.',
            action: FilledButton.icon(
              onPressed: _seeding ? null : _seedItems,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(_seeding ? 'Mengisi...' : 'Isi Data Awal'),
            ),
          ),
        ],
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                'Menunggu Persetujuan (${pendingList.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _requestFilter = _AdminRequestFilter.pending;
                _currentIndex = 1;
              }),
              child: const Text('Kelola'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (pendingList.isEmpty)
          const Card(
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Tidak ada pengajuan yang menunggu persetujuan.'),
            ),
          )
        else
          ...pendingList.map(
            (record) => _TransactionActionCard(
              record: record,
              onApprove: () => _showDecisionDialog(record, approve: true),
              onReject: () => _showDecisionDialog(record, approve: false),
              onHandOver: () => _showHandOverDialog(record),
              onReturn: () => _showReturnDialog(record),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Serah Terima & Pengembalian (${activeHandoverList.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _requestFilter = _AdminRequestFilter.all;
                _currentIndex = 1;
              }),
              child: const Text('Semua'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (activeHandoverList.isEmpty)
          const Card(
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada serah terima atau pengembalian aktif.'),
            ),
          )
        else
          ...activeHandoverList.map(
            (record) => _TransactionActionCard(
              record: record,
              onApprove: () => _showDecisionDialog(record, approve: true),
              onReject: () => _showDecisionDialog(record, approve: false),
              onHandOver: () => _showHandOverDialog(record),
              onReturn: () => _showReturnDialog(record),
            ),
          ),
      ],
    );
  }

  Widget _buildRequestsTab(
    BuildContext context,
    List<BorrowingRecord> allBorrowings,
  ) {
    final borrowings = allBorrowings.where((record) {
      return switch (_requestFilter) {
        _AdminRequestFilter.all => true,
        _AdminRequestFilter.pending => record.status == BorrowingStatus.pending,
        _AdminRequestFilter.approved =>
          record.status == BorrowingStatus.approved,
        _AdminRequestFilter.borrowed =>
          record.status == BorrowingStatus.borrowed,
        _AdminRequestFilter.history =>
          record.status == BorrowingStatus.returned ||
              record.status == BorrowingStatus.rejected ||
              record.status == BorrowingStatus.cancelled,
      };
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _AdminRequestFilter.values.map((filter) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(filter.label),
                  selected: _requestFilter == filter,
                  onSelected: (_) => setState(() => _requestFilter = filter),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (borrowings.isEmpty)
          const EmptyStateView(
            icon: Icons.assignment_outlined,
            message: 'Tidak ada transaksi peminjaman pada kategori ini.',
          )
        else
          ...borrowings.map(
            (record) => _TransactionActionCard(
              record: record,
              onApprove: () => _showDecisionDialog(record, approve: true),
              onReject: () => _showDecisionDialog(record, approve: false),
              onHandOver: () => _showHandOverDialog(record),
              onReturn: () => _showReturnDialog(record),
            ),
          ),
      ],
    );
  }

  Widget _buildInventoryTab(
    BuildContext context,
    List<InventoryItem> allItems,
    List<BorrowingRecord> borrowings,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final query = _inventorySearchController.text.trim().toLowerCase();

    final items = allItems.where((item) {
      final matchCategory =
          _inventoryCategory == 'Semua' || item.kategori == _inventoryCategory;
      final matchQuery = query.isEmpty ||
          item.namaAlat.toLowerCase().contains(query) ||
          item.kategori.toLowerCase().contains(query) ||
          item.kondisi.toLowerCase().contains(query);
      return matchCategory && matchQuery;
    }).toList();

    final activeItemIds = borrowings
        .where((b) => b.status.reservesStock)
        .map((b) => b.itemId)
        .toSet();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _inventorySearchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Cari alat inventaris...',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['Semua', ...kItemCategories].map((category) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(category),
                  selected: _inventoryCategory == category,
                  onSelected: (_) =>
                      setState(() => _inventoryCategory = category),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          EmptyStateView(
            icon: allItems.isEmpty
                ? Icons.inventory_2_outlined
                : Icons.search_off_rounded,
            message: allItems.isEmpty
                ? 'Belum ada alat. Tambahkan alat baru atau isi data awal.'
                : 'Tidak ada alat yang cocok dengan pencarian/filter.',
            action: allItems.isEmpty
                ? FilledButton.icon(
                    onPressed: _seeding ? null : _seedItems,
                    icon: const Icon(Icons.cloud_upload_outlined),
                    label: Text(_seeding ? 'Mengisi...' : 'Isi Data Awal'),
                  )
                : null,
          ),
        ...items.map(
          (item) => Card(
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
                      ItemAvatar(
                        kategori: item.kategori,
                        imageUrl: item.imageUrl,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.namaAlat,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              item.kategori,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            _showInventoryFormDialog(existing: item),
                        tooltip: 'Edit alat',
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        onPressed: () => _confirmDelete(item),
                        tooltip: activeItemIds.contains(item.id)
                            ? 'Masih dipinjam, tidak dapat dihapus'
                            : 'Hapus alat',
                        icon: Icon(
                          Icons.delete_outline,
                          color: activeItemIds.contains(item.id)
                              ? colorScheme.outline
                              : Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      StockBadge(
                        tersedia: item.stokTersedia,
                        total: item.stokTotal,
                      ),
                      ConditionBadge(kondisi: item.kondisi),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.deskripsi,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ItemDetailScreen(
                            itemId: item.id,
                            user: widget.user,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.event_note_outlined, size: 18),
                      label: const Text('Lihat Jadwal'),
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

  Widget _buildProfileTab(BuildContext context, List<InventoryItem> items) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final admin = widget.user;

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
                  child: const Icon(Icons.admin_panel_settings, size: 32),
                ),
                const SizedBox(height: 12),
                Text(
                  admin.nama,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pengelola Inventaris HMP Mikroptik',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Chip(
                  avatar: const Icon(Icons.verified_user_outlined, size: 16),
                  label: Text('Peran: ${admin.role.label}'),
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
                subtitle: Text(admin.nama),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('NIM'),
                subtitle: Text(admin.nim),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.email_outlined),
                title: const Text('Email'),
                subtitle: Text(admin.email),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: const Text('Peran'),
                subtitle: Text(
                  '${admin.role.label} (${admin.role.firestoreValue})',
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
            leading: const Icon(Icons.cloud_upload_outlined),
            title: const Text('Seeder Data Awal Inventaris'),
            subtitle: Text(
              items.isEmpty
                  ? 'Koleksi items kosong — isi 6 alat awal HMP Mikroptik.'
                  : 'Tambahkan alat awal yang belum ada (${items.length} alat saat ini).',
            ),
            trailing: _seeding
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right),
            onTap: _seeding ? null : _seedItems,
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

class _TransactionActionCard extends StatelessWidget {
  const _TransactionActionCard({
    required this.record,
    required this.onApprove,
    required this.onReject,
    required this.onHandOver,
    required this.onReturn,
  });

  final BorrowingRecord record;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onHandOver;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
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
                      const SizedBox(height: 2),
                      Text(
                        '${record.namaPeminjam} (${record.nim}) • ${record.jumlah} unit',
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
            const SizedBox(height: 8),
            Text(
              'Jadwal: ${formatDateRange(record.tanggalPinjam, record.tanggalKembali)}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Alasan: ${record.alasan}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (record.isOverdue) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.red.shade700.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Terlambat ${record.overdueDays} hari (batas ${formatDate(record.tanggalKembali)})',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.red.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (record.catatanAdmin != null &&
                record.catatanAdmin!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Catatan: ${record.catatanAdmin}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (record.status == BorrowingStatus.returned &&
                record.tanggalDikembalikan != null) ...[
              const SizedBox(height: 6),
              Text(
                'Dikembalikan ${formatDate(record.tanggalDikembalikan!)} • Kondisi: ${record.kondisiKembali ?? '-'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.green.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            if (record.status == BorrowingStatus.pending) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onReject,
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Tolak'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onApprove,
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Setujui'),
                    ),
                  ),
                ],
              ),
            ] else if (record.status == BorrowingStatus.approved) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onHandOver,
                  icon: const Icon(Icons.handshake_outlined, size: 18),
                  label: const Text('Serah Terima Barang'),
                ),
              ),
            ] else if (record.status == BorrowingStatus.borrowed) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: onReturn,
                  icon: const Icon(Icons.assignment_return_outlined, size: 18),
                  label: const Text('Catat Pengembalian'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
