import 'package:intl/intl.dart';

import 'catalogue.dart';
import 'models.dart';
import 'settings.dart';

/// One line on an invoice, parsed from the job card's `tasks` or `materials` string.
class InvoiceRowItem {
  final int id;
  final String description;
  final int qty;
  final double price;
  final bool isService;

  /// Position of this row inside its own source list. Editing and deleting use it rather than
  /// the description, which would hit the wrong line when a bill lists the same part twice.
  final int sourceIndex;

  const InvoiceRowItem(this.id, this.description, this.qty, this.price, this.isService, [this.sourceIndex = 0]);

  double get total => qty * price;
}

/// Renders one line into the stored form `Name (qty) @ ₹unitPrice`.
///
/// Commas separate entries and parentheses carry the quantity, so neither can appear in a name.
/// The `@` marks a *unit* price; the legacy ` - ` marker meant a line total and is still read.
String formatInvoiceItem(String description, int qty, double price) {
  final safeName = description.replaceAll(',', ' ').replaceAll('(', '[').replaceAll(')', ']').trim();
  return '$safeName ($qty) @ ₹${price.toStringAsFixed(2)}';
}

double getPriceForService(String title) => VehicleCatalogue.servicePrice(title) ?? 100.0;

double getPriceForMaterial(String title) => VehicleCatalogue.materialPrice(title) ?? 150.0;

final _qtySuffix = RegExp(r'\((\d+)\)\s*$');

/// Splits one stored entry into name, quantity and unit price. Accepts a bare name, the legacy
/// `Name (2) - ₹300` (line total) and the current `Name (2) @ ₹150` (unit price).
(String, int, double)? _parseEntry(String raw, bool isService, double Function(String) fallbackPrice) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  var name = trimmed;
  var qty = 1;
  var price = 0.0;
  var pricedExplicitly = false;
  var priceIsPerUnit = false;

  bool readPriceAfter(String marker, bool perUnit) {
    // The *last* marker wins, so a hyphenated name still parses.
    final at = trimmed.lastIndexOf(marker);
    if (at <= 0) return false;
    final figure =
        trimmed.substring(at + marker.length).replaceAll(r'$', '').replaceAll('₹', '').replaceAll(',', '').trim();
    final parsed = double.tryParse(figure);
    if (parsed == null) return false;
    price = parsed;
    pricedExplicitly = true;
    priceIsPerUnit = perUnit;
    name = trimmed.substring(0, at).trim();
    return true;
  }

  if (!readPriceAfter(' @ ', true)) readPriceAfter(' - ', false);

  final m = _qtySuffix.firstMatch(name);
  if (m != null) {
    final q = int.tryParse(m.group(1) ?? '') ?? 1;
    qty = q < 1 ? 1 : q;
    name = name.substring(0, m.start).trim();
  }

  if (!pricedExplicitly) price = fallbackPrice(name);
  // Legacy material entries carried the line total; everything else is already per unit.
  final unitPrice = (!isService && pricedExplicitly && !priceIsPerUnit && qty > 1) ? price / qty : price;
  return (name.isEmpty ? trimmed : name, qty, unitPrice);
}

List<InvoiceRowItem> parseInvoiceItems(String tasks, String materials) {
  final rows = <InvoiceRowItem>[];
  var index = 1;
  if (tasks.trim().isNotEmpty) {
    final parts = tasks.split(',');
    for (var i = 0; i < parts.length; i++) {
      final e = _parseEntry(parts[i], true, getPriceForService);
      if (e != null) rows.add(InvoiceRowItem(index++, e.$1, e.$2, e.$3, true, i));
    }
  }
  if (materials.trim().isNotEmpty) {
    final parts = materials.split(',');
    for (var i = 0; i < parts.length; i++) {
      final e = _parseEntry(parts[i], false, getPriceForMaterial);
      if (e != null) rows.add(InvoiceRowItem(index++, e.$1, e.$2, e.$3, false, i));
    }
  }
  return rows;
}

/// The one place a bill is totalled: subtotals from the rows, GST from the workshop settings
/// (zero when switched off), then the discount — which can zero a bill but never refund it.
JobCard recalculatedJob(JobCard job, {String? tasks, String? materials, double? discount}) {
  final t = tasks ?? job.tasks;
  final m = materials ?? job.materials;
  final rows = parseInvoiceItems(t, m);
  final service = rows.where((r) => r.isService).fold<double>(0, (s, r) => s + r.total);
  final parts = rows.where((r) => !r.isService).fold<double>(0, (s, r) => s + r.total);
  final tax = GarageSettings.current.taxOn(service + parts);
  final gross = service + parts + tax;
  final wanted = discount ?? job.discount;
  final applied = wanted < 0 ? 0.0 : (wanted > gross ? gross : wanted);
  return job.copyWith(
    tasks: t,
    materials: m,
    serviceCharges: service,
    partsCharges: parts,
    taxes: tax,
    discount: applied,
    totalAmount: gross - applied,
  );
}

const _units = [
  '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', //
  'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen',
];
const _tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];

/// Indian numbering (Hundred, Thousand, Lakh) + " Rupees Only".
String convertAmountToWords(double amount) {
  final value = amount.toInt();
  if (value == 0) return 'Zero';
  String helper(int n) {
    if (n < 20) return _units[n];
    if (n < 100) return _tens[n ~/ 10] + (n % 10 != 0 ? ' ${_units[n % 10]}' : '');
    if (n < 1000) return '${_units[n ~/ 100]} Hundred${n % 100 != 0 ? ' ${helper(n % 100)}' : ''}';
    if (n < 100000) return '${helper(n ~/ 1000)} Thousand${n % 1000 != 0 ? ' ${helper(n % 1000)}' : ''}';
    return '${helper(n ~/ 100000)} Lakh${n % 100000 != 0 ? ' ${helper(n % 100000)}' : ''}';
  }

  final result = helper(value.abs()).trim().replaceAll(RegExp(r'\s+'), ' ');
  return result.isEmpty ? 'Zero Rupees Only' : '$result Rupees Only';
}

/// Workshops quote a three-month interval, so the invoice carries the next due date.
String nextServiceDueDate(int fromMillis) {
  final d = DateTime.fromMillisecondsSinceEpoch(fromMillis);
  final due = DateTime(d.year, d.month + 3, d.day);
  // Like Calendar.add(MONTH), clamp 31 Jan + 3 months to the last day of April, not 1 May.
  final lastDay = DateTime(d.year, d.month + 4, 0).day;
  final fixed = due.month != ((d.month + 2) % 12) + 1 ? DateTime(d.year, d.month + 3, lastDay) : due;
  return DateFormat('dd-MM-yyyy').format(fixed);
}

/// The workshop's own bill number, falling back to the internal id on older job cards.
String invoiceRef(JobCard job) => job.invoiceNumber.isNotEmpty ? job.invoiceNumber : 'GG-INV-${job.id}';

/// `9.0` prints as `9`; a fractional rate keeps its decimals.
String trimmedPercent(double value) => value == value.roundToDouble() ? value.toInt().toString() : value.toString();
