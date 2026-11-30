import 'package:flutter/material.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
import '../widgets/inventory_catalog_view.dart';
import '../widgets/state_views.dart';
import 'borrowing_form_screen.dart';

/// Halaman Peminjaman / Katalog Barang (real-time Firestore).
class BorrowingMainScreen extends StatefulWidget {
  const BorrowingMainScreen({super.key, required this.user});

  final UserModel user;

  @override
  State<BorrowingMainScreen> createState() => _BorrowingMainScreenState();
}

class _BorrowingMainScreenState extends State<BorrowingMainScreen> {
  late final Stream<List<InventoryItem>> _itemsStream =
      ItemService().itemsStream();
  late final Stream<List<BorrowingRecord>> _myBorrowingsStream =
      BorrowService().userBorrowingsStream(widget.user.id);

  void _openBorrowForm() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BorrowingFormScreen(user: widget.user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Halaman Peminjaman'),
        actions: [
          IconButton(
            onPressed: _openBorrowForm,
            tooltip: 'Ajukan Peminjaman',
            icon: const Icon(Icons.assignment_add),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openBorrowForm,
        icon: const Icon(Icons.add_box_outlined),
        label: const Text('Ajukan Pinjam'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<InventoryItem>>(
          stream: _itemsStream,
          builder: (context, itemSnap) {
            if (itemSnap.hasError) return ErrorStateView(error: itemSnap.error);
            if (itemSnap.connectionState == ConnectionState.waiting) {
              return const LoadingView(message: 'Memuat katalog...');
            }
            final items = itemSnap.data ?? const <InventoryItem>[];
            return StreamBuilder<List<BorrowingRecord>>(
              stream: _myBorrowingsStream,
              builder: (context, borrowSnap) {
                final pending = (borrowSnap.data ?? const <BorrowingRecord>[])
                    .where((b) => b.status == BorrowingStatus.pending)
                    .length;
                return InventoryCatalogView(
                  items: items,
                  user: widget.user,
                  header: BorrowingHeroCard(
                    totalItemTypes: items.length,
                    totalAvailableUnits:
                        items.fold(0, (sum, i) => sum + i.stokTersedia),
                    pendingCount: pending,
                    onQuickBorrow: _openBorrowForm,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class BorrowingHeroCard extends StatelessWidget {
  const BorrowingHeroCard({
    super.key,
    required this.totalItemTypes,
    required this.totalAvailableUnits,
    required this.pendingCount,
    required this.onQuickBorrow,
  });

  final int totalItemTypes;
  final int totalAvailableUnits;
  final int pendingCount;
  final VoidCallback onQuickBorrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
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
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  child: const Icon(Icons.inventory_2_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Peminjaman Inventaris HMP Mikroptik',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pilih alat dari katalog, periksa jadwal, lalu ajukan peminjaman.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _HeroMetricChip(
                  icon: Icons.category_outlined,
                  label: '$totalItemTypes Jenis Alat',
                ),
                _HeroMetricChip(
                  icon: Icons.check_circle_outline,
                  label: '$totalAvailableUnits Unit Tersedia',
                ),
                _HeroMetricChip(
                  icon: Icons.schedule,
                  label: '$pendingCount Menunggu Persetujuan',
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surface.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: const [
                  Expanded(
                    child: _StepIndicator(
                      number: '1',
                      label: 'Pilih Alat',
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 18),
                  Expanded(
                    child: _StepIndicator(
                      number: '2',
                      label: 'Isi Jadwal',
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 18),
                  Expanded(
                    child: _StepIndicator(
                      number: '3',
                      label: 'Verifikasi Admin',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onQuickBorrow,
                icon: const Icon(Icons.assignment_outlined),
                label: const Text('Buka Form Peminjaman'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMetricChip extends StatelessWidget {
  const _HeroMetricChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.number, required this.label});

  final String number;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 10,
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: theme.colorScheme.onPrimary,
          child: Text(
            number,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
