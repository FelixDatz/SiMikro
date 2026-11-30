import 'package:flutter/material.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
import '../utils/borrow_rules.dart';
import '../utils/date_formatter.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';

class BorrowingFormScreen extends StatefulWidget {
  const BorrowingFormScreen({
    super.key,
    required this.user,
    this.initialItemId,
  });

  final UserModel user;
  final String? initialItemId;

  @override
  State<BorrowingFormScreen> createState() => _BorrowingFormScreenState();
}

class _BorrowingFormScreenState extends State<BorrowingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  final _borrowService = BorrowService();
  late final Stream<List<InventoryItem>> _itemsStream =
      ItemService().itemsStream();

  String? _selectedItemId;
  Stream<List<BorrowingRecord>>? _scheduleStream;
  int _jumlah = 1;
  late DateTime _tanggalPinjam;
  late DateTime _tanggalKembali;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final today = dateOnly(DateTime.now());
    _tanggalPinjam = today;
    _tanggalKembali = today.add(const Duration(days: 1));
    if (widget.initialItemId != null) _selectItem(widget.initialItemId!);
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _selectItem(String itemId) {
    _selectedItemId = itemId;
    _scheduleStream = _borrowService.activeScheduleStream(itemId);
    _jumlah = 1;
  }

  Future<void> _pickDate({required bool isStart}) async {
    final today = dateOnly(DateTime.now());
    final firstDate = isStart ? today : _tanggalPinjam;
    final initialDate = isStart ? _tanggalPinjam : _tanggalKembali;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate.isBefore(firstDate) ? firstDate : initialDate,
      firstDate: firstDate,
      lastDate: today.add(const Duration(days: 180)),
    );
    if (!mounted || picked == null) return;

    setState(() {
      if (isStart) {
        _tanggalPinjam = dateOnly(picked);
        if (_tanggalKembali.isBefore(_tanggalPinjam)) {
          _tanggalKembali = _tanggalPinjam;
        }
      } else {
        _tanggalKembali = dateOnly(picked);
      }
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final itemId = _selectedItemId;
    if (itemId == null) {
      showAppSnack(context, 'Pilih alat terlebih dahulu.', error: true);
      return;
    }

    setState(() => _submitting = true);
    try {
      await _borrowService.createBorrowing(
        user: widget.user,
        itemId: itemId,
        jumlah: _jumlah,
        tanggalPinjam: _tanggalPinjam,
        tanggalKembali: _tanggalKembali,
        alasan: _reasonController.text,
      );
      if (!mounted) return;
      showAppSnack(
        context,
        'Pengajuan peminjaman berhasil dikirim dan menunggu persetujuan admin.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final student = widget.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Form Peminjaman')),
      body: SafeArea(
        child: StreamBuilder<List<InventoryItem>>(
          stream: _itemsStream,
          builder: (context, itemSnap) {
            if (itemSnap.hasError) {
              return ErrorStateView(error: itemSnap.error);
            }
            if (itemSnap.connectionState == ConnectionState.waiting) {
              return const LoadingView(message: 'Memuat daftar alat...');
            }
            final items = itemSnap.data ?? const <InventoryItem>[];
            if (items.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: EmptyStateView(
                  icon: Icons.inventory_2_outlined,
                  message: 'Belum ada alat yang dapat dipinjam.',
                ),
              );
            }

            InventoryItem? selectedItem;
            for (final item in items) {
              if (item.id == _selectedItemId) selectedItem = item;
            }
            if (selectedItem == null) {
              final fallback = items.firstWhere(
                (item) => item.isAvailable,
                orElse: () => items.first,
              );
              _selectItem(fallback.id);
              selectedItem = fallback;
            }
            final item = selectedItem;
            final maxStepper = item.stokTersedia;
            if (maxStepper > 0 && _jumlah > maxStepper) _jumlah = maxStepper;

            return StreamBuilder<List<BorrowingRecord>>(
              stream: _scheduleStream,
              builder: (context, scheduleSnap) {
                final schedule = scheduleSnap.data ?? const <BorrowingRecord>[];
                final scheduleCheck = evaluateBorrowRequest(
                  stokTotal: item.stokTotal,
                  stokTersedia: item.stokTersedia,
                  jumlah: _jumlah,
                  tanggalPinjam: _tanggalPinjam,
                  tanggalKembali: _tanggalKembali,
                  existing: schedule.map(
                    (b) => ReservedRange(
                      start: b.tanggalPinjam,
                      end: b.tanggalKembali,
                      jumlah: b.jumlah,
                    ),
                  ),
                );
                final scheduleLoading =
                    scheduleSnap.connectionState == ConnectionState.waiting;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      elevation: 0,
                      color: colorScheme.surfaceContainerLow,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: colorScheme.primaryContainer,
                          foregroundColor: colorScheme.onPrimaryContainer,
                          child: const Icon(Icons.person_outline),
                        ),
                        title: Text(student.nama),
                        subtitle: Text('NIM ${student.nim} • ${student.email}'),
                      ),
                    ),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      key: ValueKey('item-${item.id}'),
                      initialValue: item.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pilih Alat Inventaris',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.inventory_2_outlined),
                      ),
                      items: items
                          .map(
                            (option) => DropdownMenuItem<String>(
                              value: option.id,
                              child: Text(
                                '${option.namaAlat} (Tersedia ${option.stokTersedia}/${option.stokTotal})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _selectItem(value));
                      },
                    ),
                    const SizedBox(height: 12),
                    _SelectedItemInfo(item: item),
                    const SizedBox(height: 18),
                    Text(
                      'Jumlah Peminjaman',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: _jumlah > 1
                                ? () => setState(() => _jumlah--)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                            tooltip: 'Kurangi jumlah',
                          ),
                          Expanded(
                            child: Text(
                              '$_jumlah unit',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _jumlah < maxStepper
                                ? () => setState(() => _jumlah++)
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                            tooltip: 'Tambah jumlah',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      maxStepper > 0
                          ? 'Batas 1 - $maxStepper unit (stok tersedia).'
                          : 'Stok alat ini sedang habis.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Jadwal Peminjaman',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _DateFieldCard(
                            label: 'Tanggal Pinjam',
                            value: formatDate(_tanggalPinjam),
                            onTap: () => _pickDate(isStart: true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DateFieldCard(
                            label: 'Tanggal Kembali',
                            value: formatDate(_tanggalKembali),
                            onTap: () => _pickDate(isStart: false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (scheduleLoading)
                      const LinearProgressIndicator()
                    else if (scheduleSnap.hasError)
                      _ScheduleStatusBanner(
                        result: ScheduleCheckResult(
                          isValid: true,
                          message:
                              'Jadwal lain belum dapat dimuat. Validasi bentrok tetap dilakukan saat pengajuan dikirim.',
                          reservedOnRange: 0,
                          maxAvailableForRange: item.stokTersedia,
                        ),
                      )
                    else
                      _ScheduleStatusBanner(result: scheduleCheck),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _reasonController,
                      maxLines: 3,
                      textInputAction: TextInputAction.newline,
                      decoration: const InputDecoration(
                        labelText: 'Alasan / Tujuan Peminjaman',
                        hintText:
                            'Contoh: Digunakan untuk seminar atau praktikum HMP Mikroptik',
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().length < 5) {
                          return 'Jelaskan alasan peminjaman minimal 5 karakter.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: (scheduleCheck.isValid ||
                                  scheduleSnap.hasError) &&
                              !_submitting &&
                              maxStepper > 0
                          ? _submit
                          : null,
                      icon: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_outlined),
                      label: Text(
                        _submitting ? 'Mengirim...' : 'Ajukan Peminjaman',
                      ),
                    ),
                  ],
                ),
              ),
            );
              },
            );
          },
        ),
      ),
    );
  }
}

class _SelectedItemInfo extends StatelessWidget {
  const _SelectedItemInfo({required this.item});

  final InventoryItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          const SizedBox(height: 8),
          Text(
            '${item.kategori} • ${item.deskripsi}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _DateFieldCard extends StatelessWidget {
  const _DateFieldCard({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(value, style: theme.textTheme.bodyMedium),
      ),
    );
  }
}

class _ScheduleStatusBanner extends StatelessWidget {
  const _ScheduleStatusBanner({required this.result});

  final ScheduleCheckResult result;

  @override
  Widget build(BuildContext context) {
    final color =
        result.isValid ? Colors.green.shade700 : Colors.red.shade700;
    final icon =
        result.isValid ? Icons.event_available : Icons.event_busy_outlined;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              result.message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
