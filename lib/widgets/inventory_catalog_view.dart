import 'package:flutter/material.dart';

import '../models/item_model.dart';
import '../models/user_model.dart';
import '../screens/item_detail_screen.dart';
import '../theme/app_theme.dart';
import 'state_views.dart';
import 'status_badge.dart';

class InventoryCatalogView extends StatefulWidget {
  const InventoryCatalogView({
    super.key,
    required this.items,
    required this.user,
    this.header,
    this.showHeader = true,
  });

  /// Data item real-time dari StreamBuilder induk.
  final List<InventoryItem> items;
  final UserModel user;
  final Widget? header;
  final bool showHeader;

  @override
  State<InventoryCatalogView> createState() => _InventoryCatalogViewState();
}

class _InventoryCatalogViewState extends State<InventoryCatalogView> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'Semua';
  bool _sortAscending = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openDetail(InventoryItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemDetailScreen(itemId: item.id, user: widget.user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const categories = ['Semua', ...kItemCategories];
    final query = _searchController.text.trim().toLowerCase();

    final filteredItems =
        widget.items.where((item) {
          final matchCategory =
              _selectedCategory == 'Semua' ||
              item.kategori == _selectedCategory;
          final matchQuery =
              query.isEmpty ||
              item.namaAlat.toLowerCase().contains(query) ||
              item.deskripsi.toLowerCase().contains(query) ||
              item.kategori.toLowerCase().contains(query);
          return matchCategory && matchQuery;
        }).toList()..sort(
          (a, b) => _sortAscending
              ? a.namaAlat.toLowerCase().compareTo(b.namaAlat.toLowerCase())
              : b.namaAlat.toLowerCase().compareTo(a.namaAlat.toLowerCase()),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: [
        if (widget.showHeader) ...[
          // 1. Page Header Frame (Deep Olive)
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.deepOlive,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: AppColors.charcoalOlive.withValues(alpha: 0.30),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Inventaris',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.onPrimary,
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Temukan perlengkapan yang tersedia',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  '${widget.items.length} ITEM',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.onPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        if (widget.header != null) ...[
          widget.header!,
          const SizedBox(height: AppSpacing.md),
        ],

        // 2. Search & Filtering Frame
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.sandBeige.withValues(alpha: 0.30),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: theme.textTheme.bodyMedium,
                      decoration: InputDecoration(
                        hintText: 'Cari nama barang...',
                        hintStyle: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                        prefixIcon: const Icon(
                          Icons.search,
                          size: 18,
                          color: AppColors.onSurfaceVariant,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.clear, size: 18),
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.warmLinen,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          borderSide: const BorderSide(
                            color: AppColors.outlineVariant,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          borderSide: const BorderSide(
                            color: AppColors.outlineVariant,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          borderSide: const BorderSide(
                            color: AppColors.deepOlive,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  InkWell(
                    onTap: () =>
                        setState(() => _sortAscending = !_sortAscending),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.warmLinen,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.swap_vert,
                            size: 18,
                            color: AppColors.charcoalOlive,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            _sortAscending ? 'A–Z' : 'Z–A',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.charcoalOlive,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: AppColors.outlineVariant.withValues(alpha: 0.70),
                    ),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: categories.map((category) {
                      final selected = _selectedCategory == category;
                      return Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.xs),
                        child: InkWell(
                          onTap: () =>
                              setState(() => _selectedCategory = category),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.deepOlive
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                              category,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: selected
                                    ? AppColors.onPrimary
                                    : AppColors.onSurfaceVariant,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // 3. List Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'DAFTAR PERLENGKAPAN',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            Text(
              'MENAMPILKAN ${filteredItems.length}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // 4. Inventory List / Empty State
        if (filteredItems.isEmpty)
          EmptyStateView(
            icon: widget.items.isEmpty
                ? Icons.inventory_2_outlined
                : Icons.search_off_rounded,
            message: widget.items.isEmpty
                ? 'Belum ada alat di inventaris. Hubungi admin HMP Mikroptik.'
                : 'Tidak ada alat yang cocok dengan pencarian.',
          )
        else
          ...filteredItems.map(
            (item) =>
                _InventoryItemCard(item: item, onTap: () => _openDetail(item)),
          ),
      ],
    );
  }
}

class _InventoryItemCard extends StatelessWidget {
  const _InventoryItemCard({required this.item, required this.onTap});

  final InventoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isGood = item.kondisi.toLowerCase() == 'baik';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.warmLinen,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md - 1),
        child: InkWell(
          onTap: onTap,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.sandBeige.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: AppColors.outlineVariant.withValues(
                            alpha: 0.60,
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child:
                            item.imageUrl != null &&
                                item.imageUrl!.trim().isNotEmpty
                            ? Image.network(
                                item.imageUrl!,
                                fit: BoxFit.cover,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  );
                                },
                                errorBuilder: (_, _, _) => Center(
                                  child: ItemAvatar(
                                    kategori: item.kategori,
                                    imageUrl: null,
                                  ),
                                ),
                              )
                            : Center(
                                child: ItemAvatar(
                                  kategori: item.kategori,
                                  imageUrl: null,
                                ),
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
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppColors.charcoalOlive,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '${item.kategori} · ${item.deskripsi}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppColors.onSurfaceVariant,
                    ),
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
                      color: AppColors.outlineVariant.withValues(alpha: 0.60),
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.stokRusak > 0
                            ? '${item.stokTersedia} Tersedia · ${item.stokRusak} Rusak'
                            : '${item.stokTersedia} Unit Tersedia',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: AppColors.charcoalOlive,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: isGood
                            ? AppColors.primaryContainer
                            : AppColors.sandBeige,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isGood
                                  ? AppColors.deepOlive
                                  : AppColors.warning,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            item.kondisi.toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: isGood
                                  ? AppColors.onPrimaryContainer
                                  : AppColors.warning,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
