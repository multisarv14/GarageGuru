import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import 'common.dart';

/// Indian numbers are stored as 10 digits; WhatsApp needs the country code.
String _waNumber(String phone) {
  final d = digitsOnly(phone);
  return d.length == 10 ? '91$d' : d;
}

/// Opens a WhatsApp chat with [text] prefilled. Without WhatsApp, the text is copied instead.
Future<void> openWhatsApp(BuildContext context, String phone, String text, {String copiedPrefix = 'Copied: '}) async {
  final uri = Uri.parse('https://wa.me/${_waNumber(phone)}?text=${Uri.encodeComponent(text)}');
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (ok) return;
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showToast(context, '$copiedPrefix$text', long: true);
}

Future<void> callPhone(BuildContext context, String phone) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri(scheme: 'tel', path: digitsOnly(phone)));
  } catch (_) {}
  if (!ok && context.mounted) showToast(context, 'Could not open the dialer');
}
