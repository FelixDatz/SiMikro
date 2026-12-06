import 'package:flutter/material.dart';

import '../models/borrow_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
import '../theme/app_theme.dart';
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
    final student = widget.user;

    return Scaffold(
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
                padding: EdgeInsets.all(AppSpacing.lg),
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
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Contextual Header Frame
                      _FormHeader(
                        itemName: item.namaAlat.toUpperCase(),
                        onBack: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // 2. Selected Item Summary Frame
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.sandBeige.withValues(alpha: 0.30),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.outlineVariant),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.warmLinen,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                                border: Border.all(
                                  color: AppColors.outlineVariant
                                      .withValues(alpha: 0.60),
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                                child: item.imageUrl != null &&
                                        item.imageUrl!.trim().isNotEmpty
                                    ? Image.network(
                                        item.imageUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Center(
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
                                    '${item.kategori} · Maksimal ${item.stokTersedia} unit tersedia',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // 3. Borrowing Form Frame
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: AppColors.warmLinen,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.outlineVariant),
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Peminjam ringkas
                              Text(
                                'PEMINJAM: ${student.nama.toUpperCase()} (${student.nim})',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),

                              // Pilih Alat
                              DropdownButtonFormField<String>(
                                key: ValueKey('item-${item.id}'),
                                initialValue: item.id,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: 'Alat Inventaris',
                                  border: OutlineInputBorder(
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.sm),
                                  ),
                                ),
                                items: items
                                    .map(
                                      (option) => DropdownMenuItem<String>(
                                        value: option.id,
                                        child: Text(
                                          '${option.namaAlat} (${option.stokTersedia}/${option.stokTotal})',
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
                              const SizedBox(height: AppSpacing.md),

                              // Jumlah Unit Stepper
                              Text(
                                'Jumlah Unit',
                                style: theme.textTheme.labelLarge,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      color: AppColors.warmLinen,
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.sm),
                                      border: Border.all(
                                        color: AppColors.outlineVariant,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: _jumlah > 1
                                              ? () => setState(() => _jumlah--)
                                              : null,
                                          child: Container(
                                            width: 40,
                                            height: 40,
                                            decoration: const BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color:
                                                      AppColors.outlineVariant,
                                                ),
                                              ),
                                            ),
                                            child: Icon(
                                              Icons.remove,
                                              size: 18,
                                              color: _jumlah > 1
                                                  ? AppColors.charcoalOlive
                                                  : AppColors.outlineVariant,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 56,
                                          child: Text(
                                            '$_jumlah',
                                            textAlign: TextAlign.center,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                              fontFamily: 'monospace',
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: _jumlah < maxStepper
                                              ? () => setState(() => _jumlah++)
                                              : null,
                                          child: Container(
                                            width: 40,
                                            height: 40,
                                            decoration: const BoxDecoration(
                                              border: Border(
                                                left: BorderSide(
                                                  color:
                                                      AppColors.outlineVariant,
                                                ),
                                              ),
                                            ),
                                            child: Icon(
                                              Icons.add,
                                              size: 18,
                                              color: _jumlah < maxStepper
                                                  ? AppColors.charcoalOlive
                                                  : AppColors.outlineVariant,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    'Stok: $maxStepper unit',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontFamily: 'monospace',
                                      color: AppColors.onSurfaceVariant,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),

                              // Tanggal Mulai & Tanggal Kembali
                              Row(
                                children: [
                                  Expanded(
                                    child: _DateFieldCard(
                                      label: 'Tanggal Mulai',
                                      value: formatDate(_tanggalPinjam),
                                      onTap: () => _pickDate(isStart: true),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: _DateFieldCard(
                                      label: 'Tanggal Kembali',
                                      value: formatDate(_tanggalKembali),
                                      onTap: () => _pickDate(isStart: false),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),

                              // Availability Banner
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
                              const SizedBox(height: AppSpacing.md),

                              // Keperluan Peminjaman
                              Text(
                                'Keperluan Peminjaman',
                                style: theme.textTheme.labelLarge,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              TextFormField(
                                controller: _reasonController,
                                maxLines: 3,
                                textInputAction: TextInputAction.newline,
                                decoration: InputDecoration(
                                  hintText:
                                      'Contoh: Rapat Kerja Himpunan atau praktikum HMP Mikroptik',
                                  border: OutlineInputBorder(
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.sm),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null ||
                                      value.trim().length < 5) {
                                    return 'Jelaskan alasan peminjaman minimal 5 karakter.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.lg),

                              // Submit Button
                              FilledButton(
                                onPressed: (scheduleCheck.isValid ||
                                            scheduleSnap.hasError) &&
                                        !_submitting &&
                                        maxStepper > 0
                                    ? _submit
                                    : null,
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.lg,
                                    vertical: AppSpacing.md,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.sm),
                                  ),
                                ),
                                child: _submitting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.onPrimary,
                                        ),
                                      )
                                    : Text(
                                        'Kirim Pengajuan',
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                          color: AppColors.onPrimary,
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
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

class _FormHeader extends StatelessWidget {
  const _FormHeader({required this.itemName, required this.onBack});

  final String itemName;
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
                  'Formulir Peminjaman',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppColors.onPrimary,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  itemName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.onPrimary,
                  ),
                ),
              ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: onTap,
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
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.charcoalOlive,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: AppColors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ScheduleStatusBanner extends StatelessWidget {
  const _ScheduleStatusBanner({required this.result});

  final ScheduleCheckResult result;

  @override
  Widget build(BuildContext context) {
    final isValid = result.isValid;
    final bgColor = isValid
        ? AppColors.primaryContainer.withValues(alpha: 0.60)
        : AppColors.error.withValues(alpha: 0.10);
    final dotColor = isValid ? AppColors.deepOlive : AppColors.error;
    final textColor =
        isValid ? AppColors.onPrimaryContainer : AppColors.error;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: isValid ? AppColors.outlineVariant : AppColors.error,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              result.message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: textColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
