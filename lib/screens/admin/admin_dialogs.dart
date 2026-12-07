import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../../models/borrow_model.dart';
import '../../models/item_model.dart';
import '../../services/item_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/report_exporter.dart';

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

Future<({String kondisi, String note})?> showReturnDialog(
  BuildContext context,
  BorrowingRecord record,
) {
  return showDialog<({String kondisi, String note})>(
    context: context,
    builder: (_) => _ReturnDialog(record: record),
  );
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

Future<InventoryFormResult?> showInventoryFormDialog(
  BuildContext context, {
  InventoryItem? existing,
}) {
  return showDialog<InventoryFormResult>(
    context: context,
    builder: (_) => _InventoryFormDialog(existing: existing),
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
  final _noteController = TextEditingController();
  String _selectedCondition = 'Baik';

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.warmLinen,
      title: const Text('Catat Pengembalian Alat'),
      content: SingleChildScrollView(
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
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: kItemConditions.map((option) {
                return ChoiceChip(
                  label: Text(option),
                  selected: _selectedCondition == option,
                  onSelected: (_) =>
                      setState(() => _selectedCondition = option),
                );
              }).toList(),
            ),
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
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            kondisi: _selectedCondition,
            note: _noteController.text,
          )),
          child: const Text('Selesaikan'),
        ),
      ],
    );
  }
}

class _InventoryFormDialog extends StatefulWidget {
  const _InventoryFormDialog({this.existing});

  final InventoryItem? existing;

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
  late final TextEditingController _imageController = TextEditingController(
    text: widget.existing?.imageUrl ?? '',
  );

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
    _imageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      backgroundColor: AppColors.warmLinen,
      title: Text(existing == null ? 'Tambah Alat Baru' : 'Edit Alat'),
      content: SingleChildScrollView(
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
              Text(
                'Kategori',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: kItemCategories.map((cat) {
                  return ChoiceChip(
                    label: Text(cat),
                    selected: _selectedCategory == cat,
                    onSelected: (_) => setState(() => _selectedCategory = cat),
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
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _imageController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL / Aset Gambar (opsional)',
                  hintText: 'https://... atau assets/images/...',
                ),
                validator: (v) {
                  if (!ItemService.isValidImageUrl(v)) {
                    return 'Gunakan URL http(s):// atau path assets/ yang valid.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Kondisi Alat',
                style: Theme.of(context).textTheme.labelLarge,
              ),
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
                  imageUrl: _imageController.text.trim(),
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
