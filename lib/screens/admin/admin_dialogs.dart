import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';

import '../../models/borrow_model.dart';
import '../../models/item_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/borrow_rules.dart';
import '../../utils/image_codec.dart';
import '../../utils/report_exporter.dart';
import '../../widgets/status_badge.dart';

/// Kumpulan dialog operasional admin bergaya Olive & Honey.
Future<String?> showDecisionDialog(
  BuildContext context,
  BorrowingRecord record, {
  required bool approve,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NotePromptDialog(
      title: approve ? 'Setujui Peminjaman' : 'Tolak Peminjaman',
      message:
          '${record.namaPeminjam} mengajukan ${record.jumlah} unit ${record.namaAlat}.',
      labelText: approve ? 'Catatan Admin (opsional)' : 'Alasan Penolakan',
      hintText: approve
          ? 'Contoh: Ambil di sekretariat mulai pukul 09.00'
          : 'Contoh: Alat digunakan untuk agenda wajib himpunan',
      confirmLabel: approve ? 'Setujui' : 'Tolak',
    ),
  );
}

Future<String?> showHandOverDialog(
  BuildContext context,
  BorrowingRecord record,
) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NotePromptDialog(
      title: 'Konfirmasi Serah Terima',
      message:
          'Serahkan ${record.jumlah} unit ${record.namaAlat} kepada ${record.namaPeminjam}? '
          'Stok tersedia akan berkurang otomatis sesuai jumlah pinjaman.',
      labelText: 'Catatan Serah Terima (opsional)',
      confirmLabel: 'Serahkan Alat',
    ),
  );
}

Future<String?> showCancelApprovedDialog(
  BuildContext context,
  BorrowingRecord record,
) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NotePromptDialog(
      title: 'Batalkan Peminjaman Disetujui?',
      message:
          'Batalkan persetujuan ${record.jumlah} unit ${record.namaAlat} '
          'atas nama ${record.namaPeminjam} (mis. peminjam tidak datang mengambil)?',
      labelText: 'Alasan Pembatalan',
      hintText: 'Contoh: Peminjam tidak mengambil alat sesuai jadwal',
      confirmLabel: 'Batalkan',
      cancelLabel: 'Kembali',
      destructive: true,
    ),
  );
}

class ReturnDialogResult {
  const ReturnDialogResult({
    required this.kondisi,
    required this.note,
    required this.dendaTerlambat,
    required this.dendaKerusakan,
    required this.dendaLunas,
  });

  final String kondisi;
  final String note;
  final int dendaTerlambat;
  final int dendaKerusakan;
  final bool dendaLunas;

  int get totalDenda => dendaTerlambat + dendaKerusakan;
}

Future<ReturnDialogResult?> showReturnDialog(
  BuildContext context,
  BorrowingRecord record,
) {
  return showDialog<ReturnDialogResult>(
    context: context,
    builder: (_) => _ReturnDialog(record: record),
  );
}

Future<bool> showMarkFinePaidDialog(
  BuildContext context,
  BorrowingRecord record,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.warmLinen,
      icon: const Icon(Icons.payments_outlined, color: AppColors.deepOlive),
      title: const Text('Konfirmasi Pelunasan Denda'),
      content: Text(
        'Tandai denda sebesar ${formatRupiah(record.totalDenda)} untuk peminjaman '
        '${record.namaAlat} oleh ${record.namaPeminjam} sebagai sudah lunas?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Tandai Lunas'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

Future<bool> showDeleteItemDialog(
  BuildContext context,
  InventoryItem item,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.warmLinen,
      icon: const Icon(Icons.delete_outline, color: AppColors.error),
      title: const Text('Hapus / Arsipkan Alat?'),
      content: Text(
        '"${item.namaAlat}" akan dihapus permanen bila belum pernah dipinjam, '
        'atau diarsipkan bila memiliki riwayat transaksi selesai. '
        'Ditolak jika masih ada pengajuan menunggu, disetujui, atau dipinjam.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class InventoryFormResult {
  const InventoryFormResult({
    required this.namaAlat,
    required this.kategori,
    required this.deskripsi,
    required this.stokTotal,
    required this.stokRusak,
    required this.kondisi,
    required this.imageUrl,
  });

  final String namaAlat;
  final String kategori;
  final String deskripsi;
  final int stokTotal;
  final int stokRusak;
  final String kondisi;
  final String imageUrl;
}

typedef InventoryImagePicker = Future<String?> Function(ImageSource source);

Future<InventoryFormResult?> showInventoryFormDialog(
  BuildContext context, {
  InventoryItem? existing,
  InventoryImagePicker? onPickImage,
}) {
  return showDialog<InventoryFormResult>(
    context: context,
    builder: (_) => _InventoryFormDialog(
      existing: existing,
      onPickImage: onPickImage,
    ),
  );
}

Future<void> showExportReportDialog(
  BuildContext context, {
  required List<BorrowingRecord> records,
  required String adminName,
  required String filterLabel,
  required void Function(String message, {bool error}) onFeedback,
}) async {
  final choice = await showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: AppColors.warmLinen,
        title: const Text('Ekspor Laporan Peminjaman'),
        content: Text(
          'Ekspor ${records.length} transaksi ($filterLabel) ke format PDF atau salin sebagai CSV.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop('csv'),
            icon: const Icon(Icons.table_chart_outlined, size: 18),
            label: const Text('Salin CSV'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop('pdf'),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Cetak / PDF'),
          ),
        ],
      );
    },
  );

  if (choice == null) return;

  if (choice == 'csv') {
    final csv = buildBorrowingsCsv(records);
    await Clipboard.setData(ClipboardData(text: csv));
    onFeedback('CSV (${records.length} transaksi) disalin ke clipboard.');
    return;
  }

  try {
    await Printing.layoutPdf(
      name: 'laporan_simikro.pdf',
      onLayout: (_) => buildBorrowingsPdf(
        records: records,
        generatedBy: adminName,
        filterLabel: filterLabel,
      ),
    );
  } catch (e) {
    onFeedback('Gagal membuat PDF: $e', error: true);
  }
}

class _NotePromptDialog extends StatefulWidget {
  const _NotePromptDialog({
    required this.title,
    required this.message,
    required this.labelText,
    required this.confirmLabel,
    this.hintText,
    this.cancelLabel = 'Batal',
    this.destructive = false,
  });

  final String title;
  final String message;
  final String labelText;
  final String confirmLabel;
  final String? hintText;
  final String cancelLabel;
  final bool destructive;

  @override
  State<_NotePromptDialog> createState() => _NotePromptDialogState();
}

class _NotePromptDialogState extends State<_NotePromptDialog> {
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.warmLinen,
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.message),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _noteController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: widget.labelText,
                hintText: widget.hintText,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(backgroundColor: AppColors.error)
              : null,
          onPressed: () => Navigator.of(context).pop(_noteController.text),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _ReturnDialog extends StatefulWidget {
  const _ReturnDialog({required this.record});

  final BorrowingRecord record;

  @override
  State<_ReturnDialog> createState() => _ReturnDialogState();
}

class _ReturnDialogState extends State<_ReturnDialog> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  final _damageFineController = TextEditingController(text: '0');
  String _selectedCondition = 'Baik';
  bool _dendaLunas = false;

  late final FineCalculation _lateCalc = calculateReturnFine(
    tanggalKembali: widget.record.tanggalKembali,
    jumlah: widget.record.jumlah,
    kondisiKembali: 'Baik',
  );

  int get _damageFine {
    final parsed = int.tryParse(_damageFineController.text.trim()) ?? 0;
    return parsed < 0 ? 0 : parsed;
  }

  @override
  void dispose() {
    _noteController.dispose();
    _damageFineController.dispose();
    super.dispose();
  }

  void _selectCondition(String option) {
    setState(() {
      _selectedCondition = option;
      final defaultFine = defaultDamageFine(option, widget.record.jumlah);
      _damageFineController.text = '$defaultFine';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lateFine = _lateCalc.lateFine;
    final damageFine = _damageFine;
    final totalFine = lateFine + damageFine;

    return AlertDialog(
      backgroundColor: AppColors.warmLinen,
      title: const Text('Catat Pengembalian Alat'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Terima kembali ${widget.record.jumlah} unit ${widget.record.namaAlat} dari ${widget.record.namaPeminjam}.',
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Kondisi Alat Saat Dikembalikan',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: kItemConditions.map((option) {
                    return ChoiceChip(
                      label: Text(option),
                      selected: _selectedCondition == option,
                      onSelected: (_) => _selectCondition(option),
                    );
                  }).toList(),
                ),
                if (_selectedCondition != 'Baik') ...[
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _damageFineController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Denda Kerusakan (Rp)',
                      helperText:
                          'Otomatis sesuai kondisi, dapat disesuaikan admin.',
                    ),
                    validator: (v) {
                      final parsed = int.tryParse(v?.trim() ?? '');
                      if (parsed == null || parsed < 0) {
                        return 'Masukkan nominal denda valid (>= 0).';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: totalFine > 0
                        ? AppColors.error.withValues(alpha: 0.08)
                        : AppColors.sandBeige.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(
                      color: totalFine > 0
                          ? AppColors.error.withValues(alpha: 0.35)
                          : AppColors.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'RINCIAN DENDA',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: totalFine > 0
                              ? AppColors.error
                              : AppColors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _lateCalc.overdueDays > 0
                            ? 'Keterlambatan (${_lateCalc.overdueDays} hr × ${widget.record.jumlah} unit): ${formatRupiah(lateFine)}'
                            : 'Keterlambatan: Rp0 (tepat waktu)',
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        'Kerusakan ($_selectedCondition): ${formatRupiah(damageFine)}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const Divider(height: 12),
                      Text(
                        'Total Denda: ${formatRupiah(totalFine)}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: totalFine > 0
                              ? AppColors.error
                              : AppColors.charcoalOlive,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (totalFine > 0) ...[
                  const SizedBox(height: AppSpacing.xs),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _dendaLunas,
                    onChanged: (value) =>
                        setState(() => _dendaLunas = value ?? false),
                    title: const Text(
                      'Denda sudah dibayar lunas saat pengembalian',
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _noteController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan Pengembalian (opsional)',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(
                ReturnDialogResult(
                  kondisi: _selectedCondition,
                  note: _noteController.text,
                  dendaTerlambat: lateFine,
                  dendaKerusakan: damageFine,
                  dendaLunas: totalFine == 0 ? true : _dendaLunas,
                ),
              );
            }
          },
          child: const Text('Selesaikan'),
        ),
      ],
    );
  }
}

class _InventoryFormDialog extends StatefulWidget {
  const _InventoryFormDialog({
    this.existing,
    this.onPickImage,
  });

  final InventoryItem? existing;
  final InventoryImagePicker? onPickImage;

  @override
  State<_InventoryFormDialog> createState() => _InventoryFormDialogState();
}

class _InventoryFormDialogState extends State<_InventoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController = TextEditingController(
    text: widget.existing?.namaAlat ?? '',
  );
  late final TextEditingController _descController = TextEditingController(
    text: widget.existing?.deskripsi ?? '',
  );
  late final TextEditingController _totalController = TextEditingController(
    text: widget.existing != null ? '${widget.existing!.stokTotal}' : '1',
  );
  late final TextEditingController _damagedController = TextEditingController(
    text: widget.existing != null ? '${widget.existing!.stokRusak}' : '0',
  );

  late String? _selectedImage = widget.existing?.resolvedImageUrl;
  String? _imageError;
  bool _pickingImage = false;

  late String _selectedCategory =
      kItemCategories.contains(widget.existing?.kategori)
          ? widget.existing!.kategori
          : kItemCategories.first;
  late String _selectedCondition =
      kItemConditions.contains(widget.existing?.kondisi)
          ? widget.existing!.kondisi
          : kItemConditions.first;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _totalController.dispose();
    _damagedController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_pickingImage) return;
    setState(() {
      _pickingImage = true;
      _imageError = null;
    });

    try {
      if (widget.onPickImage != null) {
        final pickedUri = await widget.onPickImage!(source);
        if (!mounted || pickedUri == null || pickedUri.trim().isEmpty) return;
        final trimmed = pickedUri.trim();
        if (isDataImageUri(trimmed)) {
          final bytes = decodeImageDataUri(trimmed);
          if (bytes == null || bytes.length > kMaxEncodedImageBytes) {
            setState(() {
              _imageError =
                  'Foto tidak valid atau melebihi batas ukuran (maks 450 KB).';
            });
            return;
          }
        }
        setState(() => _selectedImage = trimmed);
        return;
      }

      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 640,
        maxHeight: 640,
        imageQuality: 65,
      );
      if (!mounted || picked == null) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() => _imageError = 'File gambar kosong.');
        return;
      }
      if (bytes.length > kMaxEncodedImageBytes) {
        setState(() {
          _imageError =
              'Ukuran gambar melebihi 450 KB. Pilih foto yang lebih kecil.';
        });
        return;
      }

      final encoded = encodeImageDataUri(
        bytes,
        mimeType: guessImageMimeType(picked.name),
      );
      setState(() => _selectedImage = encoded);
    } catch (e) {
      if (mounted) {
        setState(() => _imageError = 'Gagal memilih gambar: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _pickingImage = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final theme = Theme.of(context);
    final hasImage = _selectedImage != null && _selectedImage!.trim().isNotEmpty;
    final canUseCamera = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    return AlertDialog(
      backgroundColor: AppColors.warmLinen,
      title: Text(existing == null ? 'Tambah Alat Baru' : 'Edit Alat'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nama Alat'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Nama alat wajib diisi.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Kategori', style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: kItemCategories.map((cat) {
                    return ChoiceChip(
                      label: Text(cat),
                      selected: _selectedCategory == cat,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _descController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi Alat',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Deskripsi wajib diisi.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _totalController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Stok Total',
                        ),
                        validator: (v) {
                          final parsed = int.tryParse(v?.trim() ?? '');
                          if (parsed == null || parsed <= 0) {
                            return 'Minimal 1';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _damagedController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Unit Rusak',
                        ),
                        validator: (v) {
                          final damaged = int.tryParse(v?.trim() ?? '');
                          final total =
                              int.tryParse(_totalController.text.trim()) ?? 0;
                          if (damaged == null || damaged < 0) {
                            return 'Minimal 0';
                          }
                          if (total > 0 && damaged > total) {
                            return 'Maks $total';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                if (existing != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Saat ini ${existing.stokTersedia}/${existing.stokLayak} layak tersedia, '
                    '${existing.stokRusak} rusak, ${existing.stokDipinjam} unit dipinjam.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Foto Barang (opsional)',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Container(
                  height: 148,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.sandBeige.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: _imageError != null
                          ? AppColors.error
                          : AppColors.outlineVariant,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md - 1),
                    child: _pickingImage
                        ? const Center(child: CircularProgressIndicator())
                        : hasImage
                            ? ItemPhotoView(
                                kategori: _selectedCategory,
                                imageUrl: _selectedImage,
                                fit: BoxFit.cover,
                                fallbackRadius: 28,
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 36,
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Belum ada foto dipilih',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickingImage
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Pilih Galeri'),
                    ),
                    if (canUseCamera)
                      OutlinedButton.icon(
                        onPressed: _pickingImage
                            ? null
                            : () => _pickImage(ImageSource.camera),
                        icon:
                            const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Kamera'),
                      ),
                    if (hasImage)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.error,
                        ),
                        onPressed: _pickingImage
                            ? null
                            : () => setState(() {
                                  _selectedImage = null;
                                  _imageError = null;
                                }),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Hapus'),
                      ),
                  ],
                ),
                if (_imageError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _imageError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  'Atau pilih foto bawaan:',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: kDefaultItemImages.values.map((assetPath) {
                    final selected = _selectedImage == assetPath;
                    return InkWell(
                      onTap: _pickingImage
                          ? null
                          : () => setState(() {
                                _selectedImage = assetPath;
                                _imageError = null;
                              }),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? AppColors.deepOlive
                                : AppColors.outlineVariant,
                            width: selected ? 2.2 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(assetPath, fit: BoxFit.cover),
                              if (selected)
                                Container(
                                  color: AppColors.deepOlive.withValues(
                                    alpha: 0.28,
                                  ),
                                  alignment: Alignment.topRight,
                                  padding: const EdgeInsets.all(2),
                                  child: const Icon(
                                    Icons.check_circle,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Kondisi Alat', style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: kItemConditions.map((cond) {
                    return ChoiceChip(
                      label: Text(cond),
                      selected: _selectedCondition == cond,
                      onSelected: (_) =>
                          setState(() => _selectedCondition = cond),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(
                InventoryFormResult(
                  namaAlat: _nameController.text.trim(),
                  kategori: _selectedCategory,
                  deskripsi: _descController.text.trim(),
                  stokTotal: int.tryParse(_totalController.text.trim()) ?? 0,
                  stokRusak: int.tryParse(_damagedController.text.trim()) ?? 0,
                  kondisi: _selectedCondition,
                  imageUrl: _selectedImage ?? '',
                ),
              );
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
