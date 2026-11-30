import 'package:flutter/material.dart';

import '../models/item_model.dart';
import '../models/user_model.dart';
import '../screens/borrowing_form_screen.dart';
import '../screens/item_detail_screen.dart';
import 'state_views.dart';
import 'status_badge.dart';

class InventoryCatalogView extends StatefulWidget {
  const InventoryCatalogView({
    super.key,
    required this.items,
    required this.user,
    this.header,
  });

  /// Data item real-time dari StreamBuilder induk.
  final List<InventoryItem> items;
  final UserModel user;
  final Widget? header;

  @override
  State<InventoryCatalogView> createState() => _InventoryCatalogViewState();
}

class _InventoryCatalogViewState extends State<InventoryCatalogView> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'Semua';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openBorrowForm(InventoryItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BorrowingFormScreen(
          user: widget.user,
          initialItemId: item.id,
        ),
      ),
    );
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
    return Builder(
      builder: (context) {
        const categories = ['Semua', ...kItemCategories];
        final query = _searchController.text.trim().toLowerCase();

        final filteredItems = widget.items.where((item) {
          final matchCategory =
              _selectedCategory == 'Semua' || item.kategori == _selectedCategory;
          final matchQuery = query.isEmpty ||
              item.namaAlat.toLowerCase().contains(query) ||
              item.deskripsi.toLowerCase().contains(query) ||
              item.kategori.toLowerCase().contains(query);
          return matchCategory && matchQuery;
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.header != null) ...[
              widget.header!,
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Cari nama alat atau deskripsi...',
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
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: categories.map((category) {
                  final selected = _selectedCategory == category;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(category),
                      selected: selected,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = category),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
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
                (item) => _InventoryItemCard(
                  item: item,
                  onDetail: () => _openDetail(item),
                  onBorrow: () => _openBorrowForm(item),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _InventoryItemCard extends StatelessWidget {
  const _InventoryItemCard({
    required this.item,
    required this.onDetail,
    required this.onBorrow,
  });

  final InventoryItem item;
  final VoidCallback onDetail;
  final VoidCallback onBorrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final stockRatio =
        item.stokTotal == 0 ? 0.0 : item.stokTersedia / item.stokTotal;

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
                ItemAvatar(kategori: item.kategori, imageUrl: item.imageUrl),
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
                      const SizedBox(height: 2),
                      Text(
                        item.kategori,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 10),
            Text(
              item.deskripsi,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: stockRatio,
                minHeight: 6,
                backgroundColor: colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onDetail,
                    icon: const Icon(Icons.info_outline, size: 18),
                    label: const Text('Detail'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: item.isAvailable ? onBorrow : null,
                    icon: const Icon(Icons.assignment_add, size: 18),
                    label: const Text('Pinjam'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
