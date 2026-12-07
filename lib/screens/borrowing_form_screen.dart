import 'package:flutter/material.dart';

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
    this.itemService,
    this.borrowService,
  });

  final UserModel user;
  final String? initialItemId;
  final ItemService? itemService;
  final BorrowService? borrowService;

  @override
  State<BorrowingFormScreen> createState() => _BorrowingFormScreenState();
}

class _BorrowingFormScreenState extends State<BorrowingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  late final ItemService _itemService = widget.itemService ?? ItemService();
  late final BorrowService _borrowService =
      widget.borrowService ?? BorrowService();
  late Stream<List<InventoryItem>> _itemsStream = _itemService.itemsStream();
  late Stream<int> _pendingCountStream =
      _borrowService.userPendingCountStream(widget.user.id);

  String? _selectedItemId;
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
    _selectedItemId = widget.initialItemId;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _retry() {
    setState(() {
      _itemsStream = _itemService.itemsStream();
      _pendingCountStream =
          _borrowService.userPendingCountStream(widget.user.id);
    });
  }

  void _scheduleSelectedItemSync(String itemId) {
    if (_selectedItemId == itemId) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selectedItemId != itemId) {
        setState(() {
          _selectedItemId = itemId;
          _jumlah = 1;
        });
      }
    });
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

  Future<void> _submit({
    required String itemId,
    required int jumlah,
  }) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);
    try {
      await _borrowService.createBorrowing(
        user: widget.user,
        itemId: itemId,
        jumlah: jumlah,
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
              return ErrorStateView(error: itemSnap.error, onRetry: _retry);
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

            InventoryItem? matched;
            for (final candidate in items) {
              if (candidate.id == _selectedItemId) {
                matched = candidate;
                break;
              }
            }
            final item =
                matched ??
                items.firstWhere(
                  (candidate) => candidate.canBorrow,
                  orElse: () => items.first,
                );
            if (matched == null) {
              _scheduleSelectedItemSync(item.id);
            }

            final maxStepper = item.stokLayak;
            final effectiveJumlah =
                maxStepper > 0 ? _jumlah.clamp(1, maxStepper) : 1;

            final scheduleCheck = evaluateBorrowRequest(
              stokTotal: item.stokTotal,
              stokTersedia: item.stokTersedia,
              stokRusak: item.stokRusak,
              kondisi: item.kondisi,
              jumlah: effectiveJumlah,
              tanggalPinjam: _tanggalPinjam,
              tanggalKembali: _tanggalKembali,
              existing: item.activeSchedules.values.map(
                (s) => s.toReservedRange(),
              ),
            );

            return StreamBuilder<int>(
              stream: _pendingCountStream,
              builder: (context, pendingSnap) {
                final quota = evaluatePendingQuota(pendingSnap.data ?? 0);
                final canSubmit =
                    scheduleCheck.isValid &&
                    quota.isAllowed &&
                    !_submitting &&
                    maxStepper > 0;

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
                            color: item.hasImage
                                ? Colors.white
                                : AppColors.warmLinen,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(
                              color: AppColors.outlineVariant.withValues(
                                alpha: 0.60,
                              ),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            child: ItemPhotoView(
                              kategori: item.kategori,
                              imageUrl: item.resolvedImageUrl,
                              fit: (item.resolvedImageUrl ?? '')
                                      .startsWith('assets/')
                                  ? BoxFit.contain
                                  : BoxFit.cover,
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
                                '${item.kategori} · ${item.stokTersedia}/${item.stokLayak} unit siap hari ini',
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
                          const SizedBox(height: AppSpacing.sm),
                          _QuotaBanner(quota: quota),
                          const SizedBox(height: AppSpacing.md),

                          // Pilih Alat
                          DropdownButtonFormField<String>(
                            key: ValueKey('item-${item.id}'),
                            initialValue: item.id,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'Alat Inventaris',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                            ),
                            items: items
                                .map(
                                  (option) => DropdownMenuItem<String>(
                                    value: option.id,
                                    child: Text(
                                      '${option.namaAlat} (${option.stokTersedia}/${option.stokLayak})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() {
                                _selectedItemId = value;
                                _jumlah = 1;
                              });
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
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: AppColors.warmLinen,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.sm,
                                  ),
                                  border: Border.all(
                                    color: AppColors.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: effectiveJumlah > 1
                                          ? () => setState(
                                                () => _jumlah =
                                                    effectiveJumlah - 1,
                                              )
                                          : null,
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: const BoxDecoration(
                                          border: Border(
                                            right: BorderSide(
                                              color: AppColors.outlineVariant,
                                            ),
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.remove,
                                          size: 18,
                                          color: effectiveJumlah > 1
                                              ? AppColors.charcoalOlive
                                              : AppColors.outlineVariant,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 56,
                                      child: Text(
                                        '$effectiveJumlah',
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
                                      onTap: effectiveJumlah < maxStepper
                                          ? () => setState(
                                                () => _jumlah =
                                                    effectiveJumlah + 1,
                                              )
                                          : null,
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: const BoxDecoration(
                                          border: Border(
                                            left: BorderSide(
                                              color: AppColors.outlineVariant,
                                            ),
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.add,
                                          size: 18,
                                          color: effectiveJumlah < maxStepper
                                              ? AppColors.charcoalOlive
                                              : AppColors.outlineVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'Layak pakai: $maxStepper unit',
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
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().length < 5) {
                                return 'Jelaskan alasan peminjaman minimal 5 karakter.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),

                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.sandBeige.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(
                                color: AppColors.outlineVariant,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.payments_outlined,
                                  size: 16,
                                  color: AppColors.deepOlive,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    'Ketentuan denda: keterlambatan ${formatRupiah(kLateFinePerDayPerUnit)}/hari/unit; '
                                    'kerusakan ${formatRupiah(kMinorDamageFinePerUnit)} (Rusak Ringan) atau '
                                    '${formatRupiah(kMajorDamageFinePerUnit)} (Rusak) per unit.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.charcoalOlive,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          // Submit Button
                          FilledButton(
                            onPressed: canSubmit
                                ? () => _submit(
                                      itemId: item.id,
                                      jumlah: effectiveJumlah,
                                    )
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
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: canSubmit
                                          ? AppColors.onPrimary
                                          : AppColors.onSurfaceVariant,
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

class _QuotaBanner extends StatelessWidget {
  const _QuotaBanner({required this.quota});

  final PendingQuotaResult quota;

  @override
  Widget build(BuildContext context) {
    final allowed = quota.isAllowed;
    final color = allowed ? AppColors.deepOlive : AppColors.error;
    final bgColor = allowed
        ? AppColors.sandBeige.withValues(alpha: 0.35)
        : AppColors.error.withValues(alpha: 0.10);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: allowed ? AppColors.outlineVariant : AppColors.error,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            allowed ? Icons.rule_folder_outlined : Icons.block,
            size: 16,
            color: color,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              quota.message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: allowed ? AppColors.charcoalOlive : AppColors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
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
            decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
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
