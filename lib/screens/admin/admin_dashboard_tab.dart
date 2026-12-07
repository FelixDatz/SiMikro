import 'package:flutter/material.dart';

import '../../models/borrow_model.dart';
import '../../models/item_model.dart';
import '../../models/user_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/borrow_rules.dart';
import '../../widgets/simikro_brand.dart';
import '../../widgets/state_views.dart';
import 'transaction_action_card.dart';

/// Tab Dashboard operasional untuk Admin.
class AdminDashboardTab extends StatelessWidget {
  const AdminDashboardTab({
    super.key,
    required this.admin,
    required this.items,
    required this.borrowings,
    required this.seeding,
    required this.onSeedItems,
    required this.onOpenPendingRequests,
    required this.onOpenAllRequests,
    required this.onCancelExpiredApproved,
    required this.onApprove,
    required this.onReject,
    required this.onHandOver,
    required this.onCancelApproved,
    required this.onReturn,
    this.onMarkFinePaid,
  });

  final UserModel admin;
  final List<InventoryItem> items;
  final List<BorrowingRecord> borrowings;
  final bool seeding;
  final VoidCallback onSeedItems;
  final VoidCallback onOpenPendingRequests;
  final VoidCallback onOpenAllRequests;
  final VoidCallback onCancelExpiredApproved;
  final ValueChanged<BorrowingRecord> onApprove;
  final ValueChanged<BorrowingRecord> onReject;
  final ValueChanged<BorrowingRecord> onHandOver;
  final ValueChanged<BorrowingRecord> onCancelApproved;
  final ValueChanged<BorrowingRecord> onReturn;
  final ValueChanged<BorrowingRecord>? onMarkFinePaid;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();

    final availableUnits = items.fold(0, (sum, i) => sum + i.stokTersedia);
    final borrowedList = borrowings
        .where((b) => b.status == BorrowingStatus.borrowed)
        .toList();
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
    final expiredApprovedCount = borrowings
        .where(
          (b) =>
              b.status == BorrowingStatus.approved &&
              isApprovedExpired(b.tanggalKembali, now),
        )
        .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: [
        EditorialHeaderCard(
          badgeText: 'ADMIN',
          title: 'Dashboard Admin',
          subtitle: '${admin.nama} · Kelola operasional inventaris SiMikro',
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          decoration: BoxDecoration(
            color: AppColors.warmLinen,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md - 1),
            child: Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          color: AppColors.sandBeige.withValues(alpha: 0.65),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'PERLU TINDAKAN',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: AppColors.charcoalOlive,
                                    ),
                                  ),
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.honeyGold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                '${pendingList.length}'.padLeft(2, '0'),
                                style: AppTheme.monoMetric,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Menunggu Persetujuan',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.charcoalOlive,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppColors.outlineVariant,
                      ),
                      Expanded(
                        child: Container(
                          color: AppColors.warmLinen,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'SIRKULASI',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: overdueCount > 0
                                          ? AppColors.error
                                          : AppColors.deepOlive,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                '$borrowedUnits'.padLeft(2, '0'),
                                style: AppTheme.monoMetric,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                overdueCount > 0
                                    ? '$overdueCount terlambat kembali'
                                    : 'Sedang Dipinjam',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: overdueCount > 0
                                      ? AppColors.error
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
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.sandBeige.withValues(alpha: 0.25),
                    border: const Border(
                      top: BorderSide(color: AppColors.outlineVariant),
                    ),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: _SubMetricRow(
                            label: 'Jenis Inventaris',
                            value: '${items.length}',
                          ),
                        ),
                        const VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: AppColors.outlineVariant,
                        ),
                        Expanded(
                          child: _SubMetricRow(
                            label: 'Stok Tersedia',
                            value: '$availableUnits',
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
        if (expiredApprovedCount > 0) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.honeyGold.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.honeyGold),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.event_busy_outlined,
                  color: AppColors.onAccent,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '$expiredApprovedCount jadwal disetujui sudah melewati tanggal kembali tanpa serah terima.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.charcoalOlive,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                TextButton(
                  onPressed: onCancelExpiredApproved,
                  child: const Text('Bersihkan'),
                ),
              ],
            ),
          ),
        ],
        if (items.isEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          EmptyStateView(
            icon: Icons.inventory_2_outlined,
            message:
                'Koleksi items masih kosong. Isi data awal inventaris HMP Mikroptik agar aplikasi siap diuji.',
            action: FilledButton.icon(
              onPressed: seeding ? null : onSeedItems,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(seeding ? 'Mengisi...' : 'Isi Data Awal'),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'MENUNGGU PERSETUJUAN (${pendingList.length})',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            TextButton(
              onPressed: onOpenPendingRequests,
              child: const Text('Kelola'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (pendingList.isEmpty)
          const EmptyStateView(
            icon: Icons.check_circle_outline,
            message: 'Tidak ada pengajuan yang menunggu persetujuan.',
          )
        else
          ...pendingList.map(
            (record) => TransactionActionCard(
              record: record,
              onApprove: () => onApprove(record),
              onReject: () => onReject(record),
              onHandOver: () => onHandOver(record),
              onCancelApproved: () => onCancelApproved(record),
              onReturn: () => onReturn(record),
              onMarkFinePaid:
                  onMarkFinePaid != null ? () => onMarkFinePaid!(record) : null,
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'SERAH TERIMA & PENGEMBALIAN (${activeHandoverList.length})',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            TextButton(
              onPressed: onOpenAllRequests,
              child: const Text('Semua'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (activeHandoverList.isEmpty)
          const EmptyStateView(
            icon: Icons.handshake_outlined,
            message: 'Belum ada serah terima atau pengembalian aktif.',
          )
        else
          ...activeHandoverList.map(
            (record) => TransactionActionCard(
              record: record,
              onApprove: () => onApprove(record),
              onReject: () => onReject(record),
              onHandOver: () => onHandOver(record),
              onCancelApproved: () => onCancelApproved(record),
              onReturn: () => onReturn(record),
              onMarkFinePaid:
                  onMarkFinePaid != null ? () => onMarkFinePaid!(record) : null,
            ),
          ),
      ],
    );
  }
}

class _SubMetricRow extends StatelessWidget {
  const _SubMetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFamily: 'monospace',
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
