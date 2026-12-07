import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/borrow_model.dart';
import 'borrow_rules.dart';
import 'date_formatter.dart';

/// Mengamankan teks untuk format CSV sesuai RFC-4180.
String csvEscape(String value) {
  final needsQuotes = value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuotes) return value;
  final escaped = value.replaceAll('"', '""');
  return '"$escaped"';
}

/// Menghasilkan string CSV (dengan UTF-8 BOM) dari daftar transaksi peminjaman.
String buildBorrowingsCsv(List<BorrowingRecord> records) {
  final buffer = StringBuffer('\uFEFF');
  buffer.writeln(
    'ID,Tanggal Pengajuan,Nama Peminjam,NIM,Nama Alat,Jumlah,'
    'Tanggal Pinjam,Tanggal Kembali,Tanggal Dikembalikan,Status,'
    'Kondisi Kembali,Total Denda,Status Denda,Alasan,Catatan Admin',
  );

  for (final r in records) {
    final notes = r.stageNotes.map((n) => '${n.label}: ${n.text}').join(' | ');
    final statusText = r.isOverdue
        ? '${r.status.label} (Terlambat ${r.overdueDays} hari)'
        : r.status.label;
    final fineText = r.hasFine ? formatRupiah(r.totalDenda) : 'Rp0';
    final fineStatus =
        r.hasFine ? (r.dendaLunas ? 'Lunas' : 'Belum Lunas') : '-';
    final row = [
      r.id,
      formatDate(r.createdAt),
      r.namaPeminjam,
      r.nim,
      r.namaAlat,
      '${r.jumlah}',
      formatDate(r.tanggalPinjam),
      formatDate(r.tanggalKembali),
      r.tanggalDikembalikan != null ? formatDate(r.tanggalDikembalikan!) : '-',
      statusText,
      r.kondisiKembali ?? '-',
      fineText,
      fineStatus,
      r.alasan,
      notes.isEmpty ? '-' : notes,
    ].map(csvEscape).join(',');
    buffer.writeln(row);
  }

  return buffer.toString();
}

/// Menghasilkan dokumen PDF laporan peminjaman bergaya Olive & Honey.
Future<Uint8List> buildBorrowingsPdf({
  required List<BorrowingRecord> records,
  required String generatedBy,
  String filterLabel = 'Semua',
  DateTime? generatedAt,
}) async {
  final doc = pw.Document();
  final timestamp = generatedAt ?? DateTime.now();

  const deepOlive = PdfColor.fromInt(0xFF666B45);
  const honeyGold = PdfColor.fromInt(0xFFD8AD52);
  const warmLinen = PdfColor.fromInt(0xFFF0EBDD);
  const sandBeige = PdfColor.fromInt(0xFFE5D7B9);
  const charcoal = PdfColor.fromInt(0xFF34372C);
  const mutedText = PdfColor.fromInt(0xFF5D6053);
  const onPrimary = PdfColor.fromInt(0xFFFCFEED);

  final pendingCount =
      records.where((r) => r.status == BorrowingStatus.pending).length;
  final approvedCount =
      records.where((r) => r.status == BorrowingStatus.approved).length;
  final borrowedCount =
      records.where((r) => r.status == BorrowingStatus.borrowed).length;
  final returnedCount =
      records.where((r) => r.status == BorrowingStatus.returned).length;
  final overdueCount = records.where((r) => r.isOverdue).length;
  final totalFines = records.fold<int>(0, (sum, r) => sum + r.totalDenda);

  final rows = records.map((r) {
    final notes = r.stageNotes.map((n) => '${n.label}: ${n.text}').join('; ');
    final statusLabel =
        r.isOverdue ? '${r.status.label} (+${r.overdueDays}h)' : r.status.label;
    final fineLabel = r.hasFine
        ? '${formatRupiah(r.totalDenda)} (${r.dendaLunas ? 'Lunas' : 'Belum'})'
        : '-';
    return [
      r.namaPeminjam,
      r.nim,
      r.namaAlat,
      '${r.jumlah}',
      formatDateRange(r.tanggalPinjam, r.tanggalKembali),
      statusLabel,
      r.kondisiKembali ?? '-',
      fineLabel,
      notes.isEmpty ? '-' : notes,
    ];
  }).toList();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(24),
      build: (context) => [
        pw.Container(
          padding: const pw.EdgeInsets.all(16),
          decoration: pw.BoxDecoration(
            color: deepOlive,
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'LAPORAN PEMINJAMAN INVENTARIS SIMIKRO',
                    style: pw.TextStyle(
                      color: onPrimary,
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'HMP Mikroptik · Filter: $filterLabel · Dicetak oleh: $generatedBy',
                    style: const pw.TextStyle(color: onPrimary, fontSize: 10),
                  ),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: pw.BoxDecoration(
                  color: honeyGold,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  formatDate(timestamp),
                  style: pw.TextStyle(
                    color: charcoal,
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 12),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: pw.BoxDecoration(
            color: warmLinen,
            border: pw.Border.all(color: sandBeige),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              _pdfMetric('Total', '${records.length}', charcoal, mutedText),
              _pdfMetric('Menunggu', '$pendingCount', charcoal, mutedText),
              _pdfMetric('Disetujui', '$approvedCount', charcoal, mutedText),
              _pdfMetric('Dipinjam', '$borrowedCount', charcoal, mutedText),
              _pdfMetric('Selesai', '$returnedCount', charcoal, mutedText),
              _pdfMetric('Terlambat', '$overdueCount', charcoal, mutedText),
              _pdfMetric('Total Denda', formatRupiah(totalFines), charcoal, mutedText),
            ],
          ),
        ),
        pw.SizedBox(height: 14),
        if (rows.isEmpty)
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(20),
            decoration: pw.BoxDecoration(
              color: warmLinen,
              border: pw.Border.all(color: sandBeige),
            ),
            child: pw.Text(
              'Tidak ada data transaksi peminjaman pada filter ini.',
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(color: mutedText, fontSize: 11),
            ),
          )
        else
          pw.TableHelper.fromTextArray(
            headers: const [
              'Peminjam',
              'NIM',
              'Alat',
              'Jml',
              'Jadwal',
              'Status',
              'Kondisi',
              'Denda',
              'Catatan',
            ],
            data: rows,
            headerStyle: pw.TextStyle(
              color: onPrimary,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            headerDecoration: const pw.BoxDecoration(color: deepOlive),
            cellStyle: const pw.TextStyle(color: charcoal, fontSize: 8.5),
            oddRowDecoration: const pw.BoxDecoration(color: warmLinen),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            border: pw.TableBorder.all(color: sandBeige, width: 0.7),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.8),
              1: pw.FlexColumnWidth(1.1),
              2: pw.FlexColumnWidth(2.0),
              3: pw.FlexColumnWidth(0.6),
              4: pw.FlexColumnWidth(2.0),
              5: pw.FlexColumnWidth(1.4),
              6: pw.FlexColumnWidth(1.1),
              7: pw.FlexColumnWidth(1.6),
              8: pw.FlexColumnWidth(2.1),
            },
          ),
      ],
    ),
  );

  return doc.save();
}

pw.Widget _pdfMetric(
  String label,
  String value,
  PdfColor valueColor,
  PdfColor labelColor,
) {
  return pw.Column(
    children: [
      pw.Text(
        value,
        style: pw.TextStyle(
          color: valueColor,
          fontSize: 13,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      pw.Text(
        label,
        style: pw.TextStyle(color: labelColor, fontSize: 8.5),
      ),
    ],
  );
}
