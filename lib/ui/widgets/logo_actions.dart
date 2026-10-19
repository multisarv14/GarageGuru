import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/logo_store.dart';
import 'common.dart';

/// Picks an image from the gallery and uploads it as the garage logo, reporting the outcome.
Future<void> pickAndUploadLogo(BuildContext context, {String successPrefix = 'Garage Logo uploaded to cloud'}) async {
  final XFile? picked;
  try {
    picked = await ImagePicker().pickImage(source: ImageSource.gallery);
  } catch (e) {
    if (context.mounted) showToast(context, 'Could not open the gallery: $e', long: true);
    return;
  }
  if (picked == null) return;
  try {
    final bytes = await picked.readAsBytes();
    final size = await GarageLogoStore.upload(bytes, picked.name);
    if (context.mounted) showToast(context, '$successPrefix (${size ~/ 1024} KB)', long: true);
  } catch (e) {
    if (context.mounted) showToast(context, _message(e, 'Logo upload failed'), long: true);
  }
}

Future<void> removeLogo(BuildContext context) async {
  try {
    await GarageLogoStore.remove();
    if (context.mounted) showToast(context, 'Logo removed — the default Garage Guru logo is now used', long: true);
  } catch (e) {
    if (context.mounted) showToast(context, _message(e, 'Could not remove logo'), long: true);
  }
}

String _message(Object e, String fallback) {
  final text = switch (e) {
    StateError(:final message) => message,
    ArgumentError(:final message) => '$message',
    _ => '',
  };
  return text.isEmpty ? fallback : text;
}
