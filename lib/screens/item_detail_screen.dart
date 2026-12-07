import 'package:flutter/material.dart';

import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import 'borrowing_form_screen.dart';

/// Detail barang dengan stok & jadwal terpakai real-time.
class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({super.key, required this.itemId, required this.user});

  final String itemId;
  final UserModel user;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final _itemService = ItemService();
  final _borrowService = BorrowService();
  late Stream<InventoryItem?> _itemStream =
      _itemService.itemStream(widget.itemId);
  late Stream<List<ItemScheduleEntry>> _scheduleStream =
      _borrowService.activeScheduleStream(widget.itemId);

  void _retry() {
    setState(() {
      _itemStream = _itemService.itemStream(widget.itemId);
      _scheduleStream = _borrowService.activeScheduleStream(widget.itemId);
    });
  }

  void _openBorrowForm(InventoryItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            BorrowingFormScreen(user: widget.user, initialItemId: item.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return StreamBuilder<InventoryItem?>(
      stream: _itemStream,
      builder: (context, snap) {
        final item = snap.data;

        return Scaffold(
          body: SafeArea(
            child: Builder(
              builder: (context) {
                if (snap.hasError) {
                  return ErrorStateView(error: snap.error, onRetry: _retry);
                }
                if (snap.connectionState == ConnectionState.waiting) {
                  return const LoadingView(message: 'Memuat detail alat...');
                }
                if (item == null || item.isArchived) {
                  return Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      children: [
                        _DetailHeader(
                          title: 'Detail Alat',
                          code: widget.itemId.toUpperCase(),
                          category: '-',
                          onBack: () => Navigator.of(context).pop(),
                        ),
                        const Expanded(
                          child: EmptyStateView(
                            icon: Icons.inventory_2_outlined,
                            message:
                                'Alat ini sudah tidak tersedia di inventaris.',
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final isGood = item.kondisi.toLowerCase() == 'baik';

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  children: [
                    // 1. Contextual Header Frame
                    _DetailHeader(
                      title: 'Detail Alat',
                      code: item.id.toUpperCase(),
                      category: item.kategori.toUpperCase(),
                      onBack: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // 2. Prominent Product Image & Identity Frame
                    Container(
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
                            Container(
                              height: 224,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: AppColors.sandBeige.withValues(
                                  alpha: 0.40,
                                ),
                                border: const Border(
                                  bottom: BorderSide(
                                    color: AppColors.outlineVariant,
                                  ),
                                ),
                              ),
                              child: item.imageUrl != null &&
                                      item.imageUrl!.trim().isNotEmpty
                                  ? Image.network(
                                      item.imageUrl!,
                                      fit: BoxFit.cover,
                                      loadingBuilder:
                                          (context, child, progress) {
                                        if (progress == null) return child;
                                        return const Center(
                                          child: CircularProgressIndicator(),
                                        );
                                      },
                                      errorBuilder: (_, _, _) => Center(
                                        child: ItemAvatar(
                                          kategori: item.kategori,
                                          imageUrl: null,
                                          radius: 40,
                                        ),
                                      ),
                                    )
                                  : Center(
                                      child: ItemAvatar(
                                        kategori: item.kategori,
                                        imageUrl: null,
                                        radius: 40,
                                      ),
                                    ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.kategori.toUpperCase(),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    item.namaAlat,
                                    style: theme.textTheme.headlineLarge
                                        ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.charcoalOlive,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    item.deskripsi,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg,
                                vertical: AppSpacing.md,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.sandBeige.withValues(
                                  alpha: 0.25,
                                ),
                                border: Border(
                                  top: BorderSide(
                                    color: AppColors.outlineVariant.withValues(
                                      alpha: 0.70,
                                    ),
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'KETERSEDIAAN HARI INI',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        '${item.stokTersedia} Unit Tersedia',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontFamily: 'monospace',
                                          color: AppColors.charcoalOlive,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                      vertical: AppSpacing.xs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isGood
                                          ? AppColors.primaryContainer
                                          : AppColors.sandBeige,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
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
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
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
                    const SizedBox(height: AppSpacing.lg),

                    // 3. Informasi Stok & Inventaris (2-column editorial table)
                    Text(
                      'INFORMASI STOK & INVENTARIS',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.warmLinen,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          _SpecRow(
                            label: 'Total Stok',
                            value: '${item.stokTotal} Unit',
                            isMono: true,
                          ),
                          const Divider(height: 1),
                          _SpecRow(
                            label: 'Layak Pakai',
                            value: '${item.stokLayak} Unit',
                            isMono: true,
                          ),
                          if (item.stokRusak > 0) ...[
                            const Divider(height: 1),
                            _SpecRow(
                              label: 'Unit Rusak',
                              value: '${item.stokRusak} Unit',
                              isMono: true,
                            ),
                          ],
                          const Divider(height: 1),
                          _SpecRow(
                            label: 'Tersedia Saat Ini',
                            value: '${item.stokTersedia} Unit',
                            isMono: true,
                          ),
                          const Divider(height: 1),
                          _SpecRow(
                            label: 'Sedang Dipinjam',
                            value: '${item.stokDipinjam} Unit',
                            isMono: true,
                          ),
                          const Divider(height: 1),
                          _SpecRow(label: 'Kategori', value: item.kategori),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // 4. Jadwal Terpakai Real-time
                    StreamBuilder<List<ItemScheduleEntry>>(
                      stream: _scheduleStream,
                      builder: (context, scheduleSnap) {
                        final schedules = scheduleSnap.data ?? const [];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'JADWAL TERPAKAI (${schedules.length})',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (scheduleSnap.hasError)
                              Text(
                                'Jadwal tidak dapat dimuat: ${friendlyError(scheduleSnap.error!)}',
                                style: theme.textTheme.bodySmall,
                              )
                            else if (scheduleSnap.connectionState ==
                                ConnectionState.waiting)
                              const LinearProgressIndicator()
                            else if (schedules.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  color: AppColors.sandBeige.withValues(
                                    alpha: 0.20,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                  border: Border.all(
                                    color: AppColors.outlineVariant,
                                  ),
                                ),
                                child: Text(
                                  'Belum ada jadwal peminjaman aktif untuk alat ini.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              )
                            else
                              ...schedules.map(
                                (rec) => Container(
                                  margin: const EdgeInsets.only(
                                    bottom: AppSpacing.sm,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.warmLinen,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.md,
                                    ),
                                    border: Border.all(
                                      color: AppColors.outlineVariant,
                                    ),
                                  ),
                                  child: ListTile(
                                    dense: true,
                                    title: Text(
                                      '${rec.jumlah} unit terpakai',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      formatDateRange(
                                        rec.tanggalPinjam,
                                        rec.tanggalKembali,
                                      ),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    trailing: BorrowingStatusBadge.fromSchedule(
                                      rec,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
          bottomNavigationBar:
              item != null && !item.isArchived && !widget.user.isAdmin
                  ? SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          AppSpacing.md,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: AppColors.warmLinen,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.outlineVariant),
                          ),
                          child: FilledButton(
                            onPressed: item.canBorrow
                                ? () => _openBorrowForm(item)
                                : null,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg,
                                vertical: AppSpacing.md,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  item.canBorrow
                                      ? (item.isAvailable
                                            ? 'Ajukan Peminjaman'
                                            : 'Ajukan Jadwal Lain')
                                      : 'Alat Sedang Rusak',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: item.canBorrow
                                        ? AppColors.onPrimary
                                        : AppColors.onSurfaceVariant,
                                  ),
                                ),
                                Icon(
                                  item.canBorrow
                                      ? Icons.arrow_forward
                                      : Icons.build_circle_outlined,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : null,
        );
      },
    );
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({
    required this.title,
    required this.code,
    required this.category,
    required this.onBack,
  });

  final String title;
  final String code;
  final String category;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.deepOlive,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: AppColors.charcoalOlive.withValues(alpha: 0.30),
        ),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onBack,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: AppColors.onPrimary.withValues(alpha: 0.30),
                ),
              ),
              child: const Icon(
                Icons.arrow_back,
                size: 18,
                color: AppColors.onPrimary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppColors.onPrimary,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.onPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            category,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.onPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({
    required this.label,
    required this.value,
    this.isMono = false,
  });

  final String label;
  final String value;
  final bool isMono;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: isMono ? 'monospace' : null,
                color: AppColors.charcoalOlive,
                fontFeatures: isMono
                    ? const [FontFeature.tabularFigures()]
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
