import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'invoice.dart';
import 'logo_store.dart';
import 'models.dart';
import 'session.dart';
import 'settings.dart';

/// Renders the A4 tax invoice / estimate.
///
/// Uses the same parser as the on-screen invoice so the paper and the screen always agree, and
/// flows onto extra pages when a bill has more lines than one page holds.
class InvoicePdf {
  InvoicePdf._();

  static const _primary = PdfColor.fromInt(0xFF5B4DFF);
  static const _ink = PdfColor.fromInt(0xFF0F172A);
  static const _body = PdfColor.fromInt(0xFF1E293B);
  static const _muted = PdfColor.fromInt(0xFF64748B);
  static const _soft = PdfColor.fromInt(0xFF94A3B8);
  static const _line = PdfColor.fromInt(0xFFCBD5E1);
  static const _panel = PdfColor.fromInt(0xFFF8FAFC);
  static const _tint = PdfColor.fromInt(0xFFEEF2FF);

  static pw.ThemeData? _theme;

  static Future<pw.ThemeData> _loadTheme() async {
    if (_theme != null) return _theme!;
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Bold.ttf'));
    final deva = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSansDevanagari-Regular.ttf'));
    return _theme = pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: [deva]);
  }

  static String _amt0(double v) => '₹${v.toStringAsFixed(0)}';
  static String _amt2(double v) => '₹${v.toStringAsFixed(2)}';

  static String fileNameFor(JobCard job) {
    final ref = invoiceRef(job).replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return 'Invoice_${ref}_${job.vehiclePlate.replaceAll(' ', '_')}.pdf';
  }

  static Future<Uint8List> build(JobCard job, {String clientCode = ''}) async {
    final theme = await _loadTheme();
    final settings = GarageSettings.current;
    final logoBytes = GarageLogoStore.logo.value;
    final logo = (logoBytes != null && logoBytes.isNotEmpty) ? pw.MemoryImage(logoBytes) : null;
    final rows = parseInvoiceItems(job.tasks, job.materials);
    final isEstimate = job.status.toUpperCase() == 'ESTIMATE';
    final statusColor = switch (job.status.toUpperCase()) {
      'PAID' || 'CLOSED' => const PdfColor.fromInt(0xFF10B981),
      'ESTIMATE' => const PdfColor.fromInt(0xFFF59E0B),
      _ => const PdfColor.fromInt(0xFF3B82F6),
    };
    final vehicle = [job.vehicleMake, job.vehicleModel, job.vehicleVariant].where((s) => s.trim().isNotEmpty).join(' ');
    final extras = <String>[
      if (settings.showVehicleOnInvoice && job.vehicleKm.isNotEmpty) 'Odometer: ${job.vehicleKm} km',
      if (settings.showVehicleOnInvoice && job.vehicleFuel.isNotEmpty) 'Fuel: ${job.vehicleFuel}%',
    ];

    pw.TextStyle st(double size, {bool bold = false, PdfColor color = _body}) =>
        pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color);

    pw.Widget summaryRow(String label, String value, {PdfColor color = const PdfColor.fromInt(0xFF475569), bool bold = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
          child: pw.Row(children: [
            pw.Expanded(child: pw.Text(label, style: st(9, bold: bold, color: color))),
            pw.Text(value, style: st(9, bold: bold, color: color)),
          ]),
        );

    final doc = pw.Document(theme: theme, title: 'Invoice ${invoiceRef(job)}', author: GarageSession.garageName);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 30),
        header: (ctx) => ctx.pageNumber == 1
            ? pw.SizedBox()
            : pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text('${GarageSession.garageName} • ${invoiceRef(job)} (continued)', style: st(8, color: _muted)),
              ),
        footer: (ctx) => pw.Column(children: [
          if (ctx.pageNumber == ctx.pagesCount) ...[
            pw.Divider(color: _line, thickness: 0.6),
            pw.Align(
              alignment: pw.Alignment.centerLeft,
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text('TERMS & CONDITIONS:', style: st(8, bold: true, color: _muted)),
                pw.SizedBox(height: 3),
                pw.Text('1. Goods once sold or fitted will not be returned/exchanged.', style: st(7.5, color: _soft)),
                pw.Text('2. Warranty on spare parts as per OEM manufacturer terms only.', style: st(7.5, color: _soft)),
                pw.Text(
                  '3. Next service due on ${nextServiceDueDate(job.creationTime)} (3 months from this service).',
                  style: st(7.5, bold: true, color: _primary),
                ),
              ]),
            ),
            pw.SizedBox(height: 28),
            pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
              _signature('Customer Signature'),
              _signature('Authorized Signatory'),
            ]),
          ],
          if (ctx.pagesCount > 1)
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: st(7, color: _soft)),
            ),
        ]),
        build: (ctx) => [
          pw.Container(height: 6, color: _primary),
          pw.SizedBox(height: 10),
          // Header: workshop on the left, document identity on the right.
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            if (logo != null) ...[
              pw.Container(width: 44, height: 44, child: pw.Image(logo, fit: pw.BoxFit.contain)),
              pw.SizedBox(width: 10),
            ],
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text(
                  (GarageSession.garageName.isEmpty ? 'Garage Guru' : GarageSession.garageName).toUpperCase(),
                  style: st(18, bold: true, color: _ink),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  settings.address.isEmpty ? 'Automotive Repair, Servicing & Spare Parts Center' : settings.address,
                  style: st(9, color: _muted),
                ),
                if (GarageSession.ownerPhone.isNotEmpty) pw.Text('Tel: ${GarageSession.ownerPhone}', style: st(9, color: _muted)),
                if (settings.gstApplicable && settings.gstin.isNotEmpty)
                  pw.Text('GSTIN: ${settings.gstin}', style: st(9, bold: true, color: _muted)),
                if (settings.clientId.isNotEmpty) pw.Text('Client ID: ${settings.clientId}', style: st(9, color: _muted)),
              ]),
            ),
            pw.SizedBox(width: 12),
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
              pw.Text(isEstimate ? 'ESTIMATE QUOTE' : 'TAX INVOICE', style: st(16, bold: true, color: _primary)),
              pw.SizedBox(height: 4),
              pw.Text('Invoice #: ${invoiceRef(job)}', style: st(10, bold: true)),
              pw.Text(
                'Date: ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.fromMillisecondsSinceEpoch(job.creationTime))}',
                style: st(9, color: _muted),
              ),
              pw.SizedBox(height: 6),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: statusColor),
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Text(job.status.toUpperCase(), style: st(8, bold: true, color: statusColor)),
              ),
            ]),
          ]),
          pw.SizedBox(height: 16),
          // Customer & vehicle box.
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(color: _panel, border: pw.Border.all(color: _line, width: 0.8)),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text('BILL TO (CUSTOMER):', style: st(9, bold: true, color: _primary)),
                  pw.SizedBox(height: 4),
                  pw.Text(job.customerName.isEmpty ? 'Walk-in Customer' : job.customerName, style: st(11, bold: true, color: _ink)),
                  pw.Text('Phone: ${job.customerPhone.isEmpty ? 'N/A' : job.customerPhone}', style: st(9, color: const PdfColor.fromInt(0xFF475569))),
                  if (clientCode.isNotEmpty)
                    pw.Text('Client ID: $clientCode', style: st(9, bold: true, color: const PdfColor.fromInt(0xFF475569))),
                ]),
              ),
              pw.Container(width: 0.8, height: 52, color: _line, margin: const pw.EdgeInsets.symmetric(horizontal: 12)),
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text('VEHICLE DETAILS:', style: st(9, bold: true, color: _primary)),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    vehicle.isNotEmpty ? vehicle : (job.vehicleName.isEmpty ? 'Two Wheeler' : job.vehicleName),
                    style: st(11, bold: true, color: _ink),
                  ),
                  pw.Text('Reg Plate: ${job.vehiclePlate.isEmpty ? 'N/A' : job.vehiclePlate}',
                      style: st(9, color: const PdfColor.fromInt(0xFF475569))),
                  if (extras.isNotEmpty) pw.Text(extras.join('   •   '), style: st(9, color: const PdfColor.fromInt(0xFF475569))),
                ]),
              ),
            ]),
          ),
          pw.SizedBox(height: 16),
          // Items table.
          pw.TableHelper.fromTextArray(
            headers: ['#', 'PART / SERVICE DESCRIPTION', 'QTY', 'UNIT PRICE', 'TOTAL (₹)'],
            data: [
              for (final r in rows) ['${r.id}', r.description, '${r.qty}', _amt0(r.price), _amt0(r.total)],
            ],
            headerStyle: st(9, bold: true, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: _primary),
            cellStyle: st(9),
            oddRowDecoration: const pw.BoxDecoration(color: _panel),
            border: const pw.TableBorder(
              bottom: pw.BorderSide(color: _line, width: 0.6),
              left: pw.BorderSide(color: _line, width: 0.6),
              right: pw.BorderSide(color: _line, width: 0.6),
              horizontalInside: pw.BorderSide(color: _line, width: 0.6),
            ),
            columnWidths: {
              0: const pw.FixedColumnWidth(26),
              1: const pw.FlexColumnWidth(5),
              2: const pw.FixedColumnWidth(40),
              3: const pw.FixedColumnWidth(70),
              4: const pw.FixedColumnWidth(70),
            },
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          ),
          if (rows.isEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.all(10),
              child: pw.Text('No items on this bill yet.', style: st(9, color: _soft)),
            ),
          pw.SizedBox(height: 14),
          // Financial summary.
          pw.Row(children: [
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(right: 16),
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text('Amount in words', style: st(8, bold: true, color: _muted)),
                  pw.SizedBox(height: 2),
                  pw.Text(convertAmountToWords(job.totalAmount), style: st(9, color: _body)),
                ]),
              ),
            ),
            pw.SizedBox(
              width: 240,
              child: pw.Column(children: [
                summaryRow('Service Labor Charges:', _amt0(job.serviceCharges)),
                summaryRow('Spare Parts & Materials:', _amt0(job.partsCharges)),
                if (job.taxes > 0 && settings.gstApplicable && settings.gstRatePercent > 0) ...[
                  summaryRow('CGST (${trimmedPercent(settings.cgstPercent)}%):',
                      _amt2(settings.cgstOn(job.serviceCharges + job.partsCharges))),
                  summaryRow('SGST (${trimmedPercent(settings.sgstPercent)}%):',
                      _amt2(settings.sgstOn(job.serviceCharges + job.partsCharges))),
                ] else if (job.taxes > 0)
                  summaryRow('Taxes / GST:', _amt2(job.taxes)),
                if (job.discount > 0)
                  summaryRow('DISCOUNT:', '- ${_amt0(job.discount)}', color: const PdfColor.fromInt(0xFFDC2626), bold: true),
                pw.SizedBox(height: 4),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: pw.BoxDecoration(color: _tint, border: pw.Border.all(color: _primary, width: 1.2)),
                  child: pw.Row(children: [
                    pw.Expanded(child: pw.Text('TOTAL AMOUNT:', style: st(12, bold: true, color: _primary))),
                    pw.Text(_amt0(job.totalAmount), style: st(12, bold: true, color: _primary)),
                  ]),
                ),
              ]),
            ),
          ]),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _signature(String label) => pw.Column(children: [
        pw.Container(width: 124, height: 0.8, color: _line),
        pw.SizedBox(height: 3),
        pw.Text(label, style: const pw.TextStyle(fontSize: 7.5, color: _soft)),
      ]);

  /// Writes the PDF to the app's documents folder and returns the file.
  static Future<File> save(JobCard job, {String clientCode = ''}) async {
    final bytes = await build(job, clientCode: clientCode);
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${fileNameFor(job)}');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<void> printJob(JobCard job, {String clientCode = ''}) => Printing.layoutPdf(
        name: fileNameFor(job),
        onLayout: (_) => build(job, clientCode: clientCode),
      );

  static Future<void> share(JobCard job, {String clientCode = ''}) async {
    final file = await save(job, clientCode: clientCode);
    final garage = GarageSession.garageName.isEmpty ? 'Garage Guru' : GarageSession.garageName;
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/pdf')],
      subject: 'Invoice ${invoiceRef(job)} for Vehicle ${job.vehiclePlate}',
      text: 'Dear ${job.customerName},\n\nPlease find attached the Tax Invoice for your vehicle ${job.vehicleName} '
          '(${job.vehiclePlate}).\nTotal Amount: ₹${job.totalAmount.toStringAsFixed(0)}\n\nThank you for choosing $garage!',
    ));
  }
}
