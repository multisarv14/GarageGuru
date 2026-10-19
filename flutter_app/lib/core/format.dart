import 'package:intl/intl.dart';

final _whole = NumberFormat.decimalPattern('en_IN')..maximumFractionDigits = 0;
final _paise = NumberFormat.decimalPatternDigits(locale: 'en_IN', decimalDigits: 2);

/// `₹12,34,567` — Indian digit grouping, no paise. Used on cards and lists.
String money(num value) => '₹${_whole.format(value.round())}';

/// `₹12,34,567.50` — used where paise matter (GST lines, balances).
String money2(num value) => '₹${_paise.format(value)}';

/// Whole number without a currency sign, e.g. for an input's initial text.
String plainAmount(double value) => value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(2);

String dateTimeLabel(int millis) => DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.fromMillisecondsSinceEpoch(millis));

String dateLabel(int millis) => DateFormat('dd MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(millis));

String shortDate(int millis) => DateFormat('d MMM').format(DateTime.fromMillisecondsSinceEpoch(millis));

String digitsOnly(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

/// Two-letter initials for avatars: "Ravi Kumar" → RK, "Ravi" → RA.
String initials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return 'GG';
  if (words.length == 1) return words[0].substring(0, words[0].length >= 2 ? 2 : 1).toUpperCase();
  return (words[0][0] + words[1][0]).toUpperCase();
}
