import 'package:flutter/material.dart';

import '../../models/borrow_model.dart';
import '../../models/item_model.dart';
import '../../models/user_model.dart';
import '../../theme/app_theme.dart';
import '../../widgets/simikro_brand.dart';

/// Tab Beranda untuk Mahasiswa.
class StudentHomeTab extends StatelessWidget {
  const StudentHomeTab({
    super.key,
    required this.student,
    required this.items,
    required this.myBorrowings,
    required this.menuExpanded,
    required this.onToggleMenuExpand,
    required this.onOpenCatalog,
    required this.onOpenBorrowing,
    required this.onOpenHistory,
  });

  final UserModel student;
  final List<InventoryItem> items;
  final List<BorrowingRecord> myBorrowings;
  final List<bool> menuExpanded;
  final ValueChanged<int> onToggleMenuExpand;
  final VoidCallback onOpenCatalog;
  final VoidCallback onOpenBorrowing;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final totalItemTypes = items.length;
    final totalAvailableUnits = items.fold<int>(
      0,
      (sum, item) => sum + item.stokTersedia,
    );
    final pendingCount = myBorrowings
        .where((b) => b.status == BorrowingStatus.pending)
        .length;
    final activeCount = myBorrowings.where((b) => b.status.isActive).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: [
        Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.lg,
                64,
              ),
              decoration: BoxDecoration(
                color: AppColors.deepOlive,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: AppColors.charcoalOlive.withValues(alpha: 0.30),
                ),
              ),
              child: Column(
                children: [
                  const SiMikroLogo(size: 52),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'SiMikro',
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.onPrimary,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Sistem Informasi Peminjaman Inventaris Mikroptik',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -40),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.sandBeige,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: AppColors.charcoalOlive.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      student.nama,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: AppColors.charcoalOlive,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'NIM ${student.nim} · ${student.role.label}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.charcoalOlive,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'SESI AKTIF · $activeCount PEMINJAMAN AKTIF',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Text(
          'RINGKASAN INVENTARIS',
          style: theme.textTheme.labelSmall?.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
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
                    value: '$totalItemTypes'.padLeft(2, '0'),
                    label: 'Jenis Alat',
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.outlineVariant,
                ),
                Expanded(
                  child: EditorialMetricCell(
                    value: '$totalAvailableUnits'.padLeft(2, '0'),
                    label: 'Unit Tersedia',
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.outlineVariant,
                ),
                Expanded(
                  child: EditorialMetricCell(
                    value: '$pendingCount'.padLeft(2, '0'),
                    label: 'Pengajuan',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          'MENU UTAMA',
          style: theme.textTheme.labelSmall?.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _HomeMenuCard(
          title: 'Katalog Inventaris',
          description:
              'Telusuri seluruh daftar perangkat optik, kamera, audio, serta ketersediaan unit terkini.',
          isExpanded: menuExpanded[0],
          isPrimary: true,
          onToggleExpand: () => onToggleMenuExpand(0),
          onTap: onOpenCatalog,
        ),
        const SizedBox(height: AppSpacing.sm),
        _HomeMenuCard(
          title: 'Peminjaman',
          description:
              'Ajukan permohonan peminjaman alat baru, lihat jadwal pemakaian, dan pantau tenggat kembali.',
          isExpanded: menuExpanded[1],
          onToggleExpand: () => onToggleMenuExpand(1),
          onTap: onOpenBorrowing,
        ),
        const SizedBox(height: AppSpacing.sm),
        _HomeMenuCard(
          title: 'Riwayat Peminjaman',
          description:
              'Pantau status pengajuan, catatan admin, dan riwayat transaksi peminjaman Anda.',
          isExpanded: menuExpanded[2],
          onToggleExpand: () => onToggleMenuExpand(2),
          onTap: onOpenHistory,
        ),
      ],
    );
  }
}

class _HomeMenuCard extends StatelessWidget {
  const _HomeMenuCard({
    required this.title,
    required this.description,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.onTap,
    this.isPrimary = false,
  });

  final String title;
  final String description;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.warmLinen,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.charcoalOlive,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onToggleExpand,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      isExpanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: AppColors.onSurfaceVariant,
                    ),
                    tooltip: isExpanded
                        ? 'Sembunyikan deskripsi'
                        : 'Tampilkan deskripsi',
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.arrow_forward,
                    size: 18,
                    color: isPrimary
                        ? AppColors.deepOlive
                        : AppColors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.md,
              ),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: AppColors.outlineVariant.withValues(alpha: 0.60),
                  ),
                ),
              ),
              child: Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
