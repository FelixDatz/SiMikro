import 'package:flutter/material.dart';

import '../../models/borrow_model.dart';
import '../../models/item_model.dart';
import '../../models/user_model.dart';
import '../../theme/app_theme.dart';
import '../../widgets/simikro_brand.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_badge.dart';
import '../item_detail_screen.dart';

/// Tab Manajemen Inventaris Admin bergaya Olive & Honey.
class AdminInventoryTab extends StatefulWidget {
  const AdminInventoryTab({
    super.key,
    required this.admin,
    required this.allItems,
    required this.borrowings,
    required this.seeding,
    required this.onSeedItems,
    required this.onEditItem,
    required this.onDeleteItem,
  });

  final UserModel admin;
  final List<InventoryItem> allItems;
  final List<BorrowingRecord> borrowings;
  final bool seeding;
  final VoidCallback onSeedItems;
  final ValueChanged<InventoryItem> onEditItem;
  final ValueChanged<InventoryItem> onDeleteItem;

  @override
  State<AdminInventoryTab> createState() => _AdminInventoryTabState();
}

class _AdminInventoryTabState extends State<AdminInventoryTab> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'Semua';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchController.text.trim().toLowerCase();

    final items = widget.allItems.where((item) {
      final matchCategory =
          _selectedCategory == 'Semua' || item.kategori == _selectedCategory;
      final matchQuery =
          query.isEmpty ||
          item.namaAlat.toLowerCase().contains(query) ||
          item.kategori.toLowerCase().contains(query) ||
          item.kondisi.toLowerCase().contains(query);
      return matchCategory && matchQuery;
    }).toList();

    final activeItemIds = widget.borrowings
        .where((b) => b.status.isActive)
        .map((b) => b.itemId)
        .toSet();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        88,
      ),
      children: [
        EditorialHeaderCard(
          title: 'Manajemen Inventaris',
          subtitle: 'Kelola stok, kondisi alat, dan jadwal pemakaian',
          trailing: Text(
            '${widget.allItems.length} ALAT',
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.honeyGold,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Cari alat inventaris...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.clear),
                  )
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['Semua', ...kItemCategories].map((category) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(category),
                  selected: _selectedCategory == category,
                  onSelected: (_) =>
                      setState(() => _selectedCategory = category),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (items.isEmpty)
          EmptyStateView(
            icon: widget.allItems.isEmpty
                ? Icons.inventory_2_outlined
                : Icons.search_off_rounded,
            message: widget.allItems.isEmpty
                ? 'Belum ada alat. Tambahkan alat baru atau isi data awal.'
                : 'Tidak ada alat yang cocok dengan pencarian/filter.',
            action: widget.allItems.isEmpty
                ? FilledButton.icon(
                    onPressed: widget.seeding ? null : widget.onSeedItems,
                    icon: const Icon(Icons.cloud_upload_outlined),
                    label: Text(widget.seeding ? 'Mengisi...' : 'Isi Data Awal'),
                  )
                : null,
          ),
        ...items.map((item) {
          final isBusy = activeItemIds.contains(item.id);
          return Container(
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
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: AppColors.sandBeige.withValues(
                                  alpha: 0.45,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                border: Border.all(
                                  color: AppColors.outlineVariant,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm - 1,
                                ),
                                child: ItemPhotoView(
                                  kategori: item.kategori,
                                  imageUrl: item.resolvedImageUrl,
                                  fit: BoxFit.cover,
                                  fallbackRadius: 18,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.namaAlat,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                      color: AppColors.charcoalOlive,
                                    ),
                                  ),
                                  Text(
                                    item.kategori,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => widget.onEditItem(item),
                              tooltip: 'Edit alat',
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: AppColors.deepOlive,
                              ),
                            ),
                            IconButton(
                              onPressed: () => widget.onDeleteItem(item),
                              tooltip: isBusy
                                  ? 'Masih dipinjam, tidak dapat dihapus'
                                  : 'Hapus alat',
                              icon: Icon(
                                Icons.delete_outline,
                                color: isBusy
                                    ? AppColors.outlineVariant
                                    : AppColors.error,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            StockBadge(
                              tersedia: item.stokTersedia,
                              total: item.stokLayak,
                            ),
                            ConditionBadge(kondisi: item.kondisi),
                            if (item.stokRusak > 0)
                              ConditionBadge(
                                kondisi: '${item.stokRusak} Unit Rusak',
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          item.deskripsi,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.sandBeige.withValues(alpha: 0.25),
                      border: Border(
                        top: BorderSide(
                          color: AppColors.outlineVariant.withValues(
                            alpha: 0.60,
                          ),
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${item.stokTersedia}/${item.stokLayak} Unit Layak',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            color: AppColors.charcoalOlive,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ItemDetailScreen(
                                itemId: item.id,
                                user: widget.admin,
                              ),
                            ),
                          ),
                          icon: const Icon(
                            Icons.event_note_outlined,
                            size: 16,
                          ),
                          label: const Text('Lihat Jadwal'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
