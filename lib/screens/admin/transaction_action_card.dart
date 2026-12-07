import 'package:flutter/material.dart';

import '../../models/borrow_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/borrow_rules.dart';
import '../../utils/date_formatter.dart';
import '../../widgets/status_badge.dart';

/// Kartu transaksi peminjaman bergaya Olive & Honey untuk panel Admin.
class TransactionActionCard extends StatelessWidget {
  const TransactionActionCard({
    super.key,
    required this.record,
    required this.onApprove,
    required this.onReject,
    required this.onHandOver,
    required this.onCancelApproved,
    required this.onReturn,
    this.onMarkFinePaid,
  });

  final BorrowingRecord record;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onHandOver;
  final VoidCallback onCancelApproved;
  final VoidCallback onReturn;
  final VoidCallback? onMarkFinePaid;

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
                                color: AppColors.charcoalOlive,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${record.namaPeminjam} (${record.nim}) · ${record.jumlah} unit',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      BorrowingStatusBadge.fromRecord(record),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Jadwal: ${formatDateRange(record.tanggalPinjam, record.tanggalKembali)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      color: AppColors.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Alasan: ${record.alasan}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.charcoalOlive,
                    ),
                  ),
                  if (record.isOverdue) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        'Terlambat ${record.overdueDays} hari (batas ${formatDate(record.tanggalKembali)}) · '
                        'Estimasi denda ${formatRupiah(record.estimatedCurrentLateFine)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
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
                    _AdminFineSummaryBox(record: record),
                  ],
                ],
              ),
            ),
            if (record.status == BorrowingStatus.pending ||
                record.status == BorrowingStatus.approved ||
                record.status == BorrowingStatus.borrowed ||
                (record.hasUnpaidFine && onMarkFinePaid != null))
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.sandBeige.withValues(alpha: 0.25),
                  border: Border(
                    top: BorderSide(
                      color: AppColors.outlineVariant.withValues(alpha: 0.60),
                    ),
                  ),
                ),
                child: _buildActionRow(context),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionRow(BuildContext context) {
    if (record.status == BorrowingStatus.pending) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onReject,
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Tolak'),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: FilledButton.icon(
              onPressed: onApprove,
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Setujui'),
            ),
          ),
        ],
      );
    }

    if (record.status == BorrowingStatus.approved) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onCancelApproved,
              icon: const Icon(Icons.block, size: 18),
              label: const Text('Batalkan'),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: FilledButton.icon(
              onPressed: onHandOver,
              icon: const Icon(Icons.handshake_outlined, size: 18),
              label: const Text('Serah Terima'),
            ),
          ),
        ],
      );
    }

    if (record.status == BorrowingStatus.returned && record.hasUnpaidFine) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onMarkFinePaid,
          icon: const Icon(Icons.payments_outlined, size: 18),
          label: const Text('Tandai Denda Lunas'),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: FilledButton.tonalIcon(
        onPressed: onReturn,
        icon: const Icon(Icons.assignment_return_outlined, size: 18),
        label: const Text('Catat Pengembalian'),
      ),
    );
  }
}

class _AdminFineSummaryBox extends StatelessWidget {
  const _AdminFineSummaryBox({required this.record});

  final BorrowingRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPaid = record.dendaLunas;
    final accentColor = isPaid ? AppColors.success : AppColors.error;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Denda: ${formatRupiah(record.totalDenda)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                isPaid ? 'Lunas' : 'Belum Lunas',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: accentColor,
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
    );
  }
}
