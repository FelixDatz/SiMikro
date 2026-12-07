import 'package:flutter/material.dart';

import '../../models/borrow_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/borrow_rules.dart';
import '../../utils/date_formatter.dart';
import '../../widgets/simikro_brand.dart';
import '../../widgets/state_views.dart';
import 'transaction_action_card.dart';

enum AdminRequestFilter {
  all('Semua'),
  pending('Pending'),
  approved('Serah Terima'),
  borrowed('Dipinjam'),
  overdue('Terlambat'),
  fine('Denda'),
  history('Riwayat');

  const AdminRequestFilter(this.label);
  final String label;
}

/// Tab Permintaan Peminjaman Admin dengan pencarian, filter status/tanggal,
/// ekspor laporan (CSV/PDF), serta paginasi.
class AdminRequestsTab extends StatefulWidget {
  const AdminRequestsTab({
    super.key,
    required this.allBorrowings,
    required this.filter,
    required this.onFilterChanged,
    required this.hasMore,
    required this.onLoadMore,
    required this.onExport,
    required this.onApprove,
    required this.onReject,
    required this.onHandOver,
    required this.onCancelApproved,
    required this.onReturn,
    this.onMarkFinePaid,
  });

  final List<BorrowingRecord> allBorrowings;
  final AdminRequestFilter filter;
  final ValueChanged<AdminRequestFilter> onFilterChanged;
  final bool hasMore;
  final VoidCallback onLoadMore;
  final void Function(List<BorrowingRecord> filtered, String filterLabel)
      onExport;
  final ValueChanged<BorrowingRecord> onApprove;
  final ValueChanged<BorrowingRecord> onReject;
  final ValueChanged<BorrowingRecord> onHandOver;
  final ValueChanged<BorrowingRecord> onCancelApproved;
  final ValueChanged<BorrowingRecord> onReturn;
  final ValueChanged<BorrowingRecord>? onMarkFinePaid;

  @override
  State<AdminRequestsTab> createState() => _AdminRequestsTabState();
}

class _AdminRequestsTabState extends State<AdminRequestsTab> {
  final _searchController = TextEditingController();
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _dateRange,
    );
    if (!mounted || picked == null) return;
    setState(() => _dateRange = picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchController.text.trim().toLowerCase();

    final filtered = widget.allBorrowings.where((record) {
      final matchesStatus = switch (widget.filter) {
        AdminRequestFilter.all => true,
        AdminRequestFilter.pending => record.status == BorrowingStatus.pending,
        AdminRequestFilter.approved =>
          record.status == BorrowingStatus.approved,
        AdminRequestFilter.borrowed =>
          record.status == BorrowingStatus.borrowed,
        AdminRequestFilter.overdue => record.isOverdue,
        AdminRequestFilter.fine => record.hasFine,
        AdminRequestFilter.history =>
          record.status == BorrowingStatus.returned ||
              record.status == BorrowingStatus.rejected ||
              record.status == BorrowingStatus.cancelled,
      };
      if (!matchesStatus) return false;

      if (query.isNotEmpty) {
        final matchText =
            record.namaPeminjam.toLowerCase().contains(query) ||
            record.nim.toLowerCase().contains(query) ||
            record.namaAlat.toLowerCase().contains(query) ||
            record.alasan.toLowerCase().contains(query) ||
            record.id.toLowerCase().contains(query);
        if (!matchText) return false;
      }

      if (_dateRange != null) {
        final overlap = rangesOverlap(
          record.tanggalPinjam,
          record.tanggalKembali,
          _dateRange!.start,
          _dateRange!.end,
        );
        if (!overlap) return false;
      }

      return true;
    }).toList();

    final filterLabel = _dateRange == null
        ? widget.filter.label
        : '${widget.filter.label} (${formatDateRange(_dateRange!.start, _dateRange!.end)})';

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: [
        EditorialHeaderCard(
          title: 'Permintaan Peminjaman',
          subtitle: 'Verifikasi, serah terima, pengembalian, & laporan',
          trailing: FilledButton.tonalIcon(
            onPressed: () => widget.onExport(filtered, filterLabel),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.honeyGold,
              foregroundColor: AppColors.onAccent,
            ),
            icon: const Icon(Icons.download_outlined, size: 18),
            label: const Text('Ekspor'),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Cari peminjam, NIM, atau alat...',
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
            ),
            const SizedBox(width: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _pickDateRange,
              icon: const Icon(Icons.date_range_outlined, size: 18),
              label: Text(_dateRange == null ? 'Tanggal' : 'Ubah'),
            ),
          ],
        ),
        if (_dateRange != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: InputChip(
              avatar: const Icon(Icons.calendar_today_outlined, size: 14),
              label: Text(formatDateRange(_dateRange!.start, _dateRange!.end)),
              onDeleted: () => setState(() => _dateRange = null),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: AdminRequestFilter.values.map((filter) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(filter.label),
                  selected: widget.filter == filter,
                  onSelected: (_) => widget.onFilterChanged(filter),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'DAFTAR TRANSAKSI',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            Text(
              '${filtered.length} HASIL',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (filtered.isEmpty)
          const EmptyStateView(
            icon: Icons.assignment_outlined,
            message: 'Tidak ada transaksi peminjaman yang cocok dengan filter.',
          )
        else
          ...filtered.map(
            (record) => TransactionActionCard(
              record: record,
              onApprove: () => widget.onApprove(record),
              onReject: () => widget.onReject(record),
              onHandOver: () => widget.onHandOver(record),
              onCancelApproved: () => widget.onCancelApproved(record),
              onReturn: () => widget.onReturn(record),
              onMarkFinePaid: widget.onMarkFinePaid != null
                  ? () => widget.onMarkFinePaid!(record)
                  : null,
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Menampilkan ${widget.allBorrowings.length} transaksi terakhir',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        if (widget.hasMore) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: widget.onLoadMore,
            icon: const Icon(Icons.expand_more),
            label: const Text('Muat Lebih Banyak'),
          ),
        ],
      ],
    );
  }
}
