import 'package:flutter/material.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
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
  late final Stream<InventoryItem?> _itemStream =
      ItemService().itemStream(widget.itemId);
  late final Stream<List<BorrowingRecord>> _scheduleStream =
      BorrowService().activeScheduleStream(widget.itemId);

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Barang')),
      body: SafeArea(
        child: StreamBuilder<InventoryItem?>(
          stream: _itemStream,
          builder: (context, snap) {
            if (snap.hasError) return ErrorStateView(error: snap.error);
            if (snap.connectionState == ConnectionState.waiting) {
              return const LoadingView(message: 'Memuat detail alat...');
            }
            final item = snap.data;
            if (item == null) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: EmptyStateView(
                  icon: Icons.inventory_2_outlined,
                  message: 'Alat ini sudah tidak tersedia di inventaris.',
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    ItemAvatar(
                      kategori: item.kategori,
                      imageUrl: item.imageUrl,
                      radius: 30,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.namaAlat,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            item.kategori,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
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
                  runSpacing: 6,
                  children: [
                    StockBadge(
                      tersedia: item.stokTersedia,
                      total: item.stokTotal,
                    ),
                    ConditionBadge(kondisi: item.kondisi),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Deskripsi Alat',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(item.deskripsi, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 16),
                Text(
                  'Informasi Stok',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _DetailCountBox(
                        label: 'Total Stok',
                        value: '${item.stokTotal}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DetailCountBox(
                        label: 'Tersedia',
                        value: '${item.stokTersedia}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DetailCountBox(
                        label: 'Dipinjam',
                        value: '${item.stokDipinjam}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                StreamBuilder<List<BorrowingRecord>>(
                  stream: _scheduleStream,
                  builder: (context, scheduleSnap) {
                    final schedules = scheduleSnap.data ?? const [];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Jadwal Terpakai (${schedules.length})',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (scheduleSnap.hasError)
                          Text(
                            'Jadwal tidak dapat dimuat: ${friendlyError(scheduleSnap.error!)}',
                            style: theme.textTheme.bodySmall,
                          )
                        else if (scheduleSnap.connectionState ==
                            ConnectionState.waiting)
                          const LinearProgressIndicator()
                        else if (schedules.isEmpty)
                          Text(
                            'Belum ada jadwal peminjaman aktif untuk alat ini.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          )
                        else
                          ...schedules.map(
                            (rec) => Card(
                              elevation: 0,
                              margin: const EdgeInsets.only(bottom: 8),
                              color: theme.colorScheme.surfaceContainerLow,
                              child: ListTile(
                                dense: true,
                                title: Text('${rec.jumlah} unit terpakai'),
                                subtitle: Text(
                                  formatDateRange(
                                    rec.tanggalPinjam,
                                    rec.tanggalKembali,
                                  ),
                                ),
                                trailing: BorrowingStatusBadge.fromRecord(rec),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                if (!widget.user.isAdmin)
                  FilledButton.icon(
                    onPressed:
                        item.isAvailable ? () => _openBorrowForm(item) : null,
                    icon: const Icon(Icons.assignment_add),
                    label: Text(
                      item.isAvailable
                          ? 'Ajukan Peminjaman Alat Ini'
                          : 'Stok Sedang Habis',
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DetailCountBox extends StatelessWidget {
  const _DetailCountBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
