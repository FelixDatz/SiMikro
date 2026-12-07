import 'package:flutter/material.dart';

import '../../models/borrow_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/borrow_rules.dart';
import '../../utils/date_formatter.dart';
import '../../widgets/simikro_brand.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_badge.dart';

enum StudentHistoryView {
  active('Aktif'),
  finished('Selesai');

  const StudentHistoryView(this.label);
  final String label;
}

/// Tab Riwayat Peminjaman Mahasiswa dengan paginasi hemat read Firestore.
class StudentHistoryTab extends StatelessWidget {
  const StudentHistoryTab({
    super.key,
    required this.myBorrowings,
    required this.historyView,
    required this.onChangeView,
    required this.onCancelPending,
    required this.hasMore,
    required this.onLoadMore,
  });

  final List<BorrowingRecord> myBorrowings;
  final StudentHistoryView historyView;
  final ValueChanged<StudentHistoryView> onChangeView;
  final ValueChanged<BorrowingRecord> onCancelPending;
  final bool hasMore;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final pendingCount = myBorrowings
        .where((b) => b.status == BorrowingStatus.pending)
        .length;
    final borrowedCount = myBorrowings
        .where((b) => b.status == BorrowingStatus.borrowed)
        .length;
    final returnedCount = myBorrowings
        .where((b) => b.status == BorrowingStatus.returned)
        .length;

    final unpaidTotal = myBorrowings
        .where((b) => b.hasUnpaidFine)
        .fold<int>(0, (sum, b) => sum + b.totalDenda);
    final activeCount = myBorrowings.where((b) => b.status.isActive).length;
    final filtered = myBorrowings.where((record) {
      return historyView == StudentHistoryView.active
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
        const EditorialHeaderCard(
          title: 'Peminjaman Saya',
          subtitle: 'Pantau pengajuan dan aktivitas peminjaman',
        ),
        if (unpaidTotal > 0) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: AppColors.error.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.error,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Denda Belum Lunas: ${formatRupiah(unpaidTotal)}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Selesaikan pembayaran denda di sekretariat HMP Mikroptik.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.charcoalOlive,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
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
                  child: EditorialMetricCell(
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
                  child: EditorialMetricCell(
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
                  child: EditorialMetricCell(
                    value: '$returnedCount',
                    label: 'Selesai',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.warmLinen,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Row(
            children: StudentHistoryView.values.map((view) {
              final selected = historyView == view;
              final count = view == StudentHistoryView.active
                  ? activeCount
                  : myBorrowings.length - activeCount;
              return Expanded(
                child: InkWell(
                  onTap: () => onChangeView(view),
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
            message: historyView == StudentHistoryView.active
                ? 'Tidak ada peminjaman aktif (Menunggu, Disetujui, Dipinjam).'
                : 'Belum ada riwayat peminjaman yang selesai.',
          )
        else
          ...filtered.map(
            (record) => _StudentHistoryCard(
              record: record,
              onCancelPending: () => onCancelPending(record),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Menampilkan ${myBorrowings.length} transaksi terakhir',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        if (hasMore) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: onLoadMore,
            icon: const Icon(Icons.expand_more),
            label: const Text('Muat Lebih Banyak'),
          ),
        ],
      ],
    );
  }
}

class _StudentHistoryCard extends StatelessWidget {
  const _StudentHistoryCard({
    required this.record,
    required this.onCancelPending,
  });

  final BorrowingRecord record;
  final VoidCallback onCancelPending;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                      fontFeatures: const [FontFeature.tabularFigures()],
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
                      'Terlambat ${record.overdueDays} hari dari batas pengembalian (${formatDate(record.tanggalKembali)}) · '
                      'Estimasi denda ${formatRupiah(record.estimatedCurrentLateFine)}. Segera kembalikan ke sekretariat.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (record.stageNotes.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.sandBeige.withValues(alpha: 0.30),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: AppColors.outlineVariant.withValues(
                            alpha: 0.60,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: record.stageNotes
                            .map(
                              (entry) => Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Text(
                                  '${entry.label}: ${entry.text}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            )
                            .toList(),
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
                  if (record.status == BorrowingStatus.returned &&
                      record.hasFine) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: (record.dendaLunas
                                ? AppColors.success
                                : AppColors.error)
                            .withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: (record.dendaLunas
                                  ? AppColors.success
                                  : AppColors.error)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Denda: ${formatRupiah(record.totalDenda)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: record.dendaLunas
                                      ? AppColors.success
                                      : AppColors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                record.dendaLunas ? 'Lunas' : 'Belum Lunas',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: record.dendaLunas
                                      ? AppColors.success
                                      : AppColors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Terlambat (${record.hariTerlambat} hr): ${formatRupiah(record.dendaTerlambat)} · '
                            'Kerusakan: ${formatRupiah(record.dendaKerusakan)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.charcoalOlive,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (record.status == BorrowingStatus.pending) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: onCancelPending,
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
                    color: AppColors.outlineVariant.withValues(alpha: 0.60),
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
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  BorrowingStatusBadge.fromRecord(record),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
