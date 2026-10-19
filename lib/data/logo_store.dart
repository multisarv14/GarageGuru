import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session.dart';

/// Stores the garage logo as a Firestore Blob at `garages/{garageId}/assets/logo`.
///
/// The picked image is rotated upright, downscaled and JPEG-compressed until it fits well inside
/// Firestore's 1 MiB document ceiling. The garage profile only carries a `logoUpdatedAt` marker,
/// which is enough to tell whether the local cache is stale.
class GarageLogoStore {
  GarageLogoStore._();

  static const maxDimension = 512;
  static const maxUploadBytes = 400 * 1024;
  static const supportedExtensions = {'png', 'jpg', 'jpeg', 'webp'};

  /// Raw JPEG bytes of the current garage logo, or null when none is set.
  static final ValueNotifier<Uint8List?> logo = ValueNotifier(null);

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Future<File> _cacheFile() async {
    final dir = await getApplicationSupportDirectory();
    final gid = GarageSession.garageId.isEmpty ? 'pending' : GarageSession.garageId;
    return File('${dir.path}/garage_logo_$gid.jpg');
  }

  static String get _stampKey => 'logo.cachedStamp:${GarageSession.garageId}';

  static Future<int> _cachedStamp() async => (await SharedPreferences.getInstance()).getInt(_stampKey) ?? 0;

  static Future<void> _setCachedStamp(int value) async =>
      (await SharedPreferences.getInstance()).setInt(_stampKey, value);

  static Future<void> loadFromDisk() async {
    try {
      final f = await _cacheFile();
      logo.value = await f.exists() ? await f.readAsBytes() : null;
    } catch (_) {
      logo.value = null;
    }
  }

  static Future<void> _writeToDisk(Uint8List bytes) async {
    try {
      await (await _cacheFile()).writeAsBytes(bytes, flush: true);
    } catch (e) {
      debugPrint('Failed caching logo locally: $e');
    }
  }

  /// Called on sign out — drops the in-memory logo so the next account starts clean.
  static void clear() => logo.value = null;

  /// Shrinks [source] to a Firestore-safe JPEG and uploads it. Returns the stored byte count.
  static Future<int> upload(Uint8List source, String fileName) async {
    if (!GarageSession.isReady) throw StateError('No active garage session');
    final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    if (ext.isNotEmpty && !supportedExtensions.contains(ext)) {
      throw ArgumentError('Unsupported image type. Use a PNG, JPG or WEBP file.');
    }
    final bytes = await compute(_encode, source);
    if (bytes == null) {
      throw StateError(
        'Could not read that image, or it is too large to fit under ${maxUploadBytes ~/ 1024} KB. Try a smaller file.',
      );
    }

    final gid = GarageSession.garageId;
    final now = DateTime.now().millisecondsSinceEpoch;
    final garage = _db.collection('garages').doc(gid);
    await garage.collection('assets').doc('logo').set({
      'garageId': gid,
      'image': Blob(bytes),
      'mimeType': 'image/jpeg',
      'sizeBytes': bytes.length,
      'updatedAtMillis': now,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    // Lightweight marker on the profile so a cold start knows the cache is stale.
    await garage.set({'logoUpdatedAt': now}, SetOptions(merge: true));

    await _writeToDisk(bytes);
    await _setCachedStamp(now);
    GarageSession.logoUpdatedAt = now;
    logo.value = bytes;
    return bytes.length;
  }

  /// Deletes the logo everywhere. `logoUpdatedAt` is reset to 0 rather than deleted, because that
  /// is what a cold start reads to decide there is no logo to fetch.
  static Future<void> remove() async {
    if (!GarageSession.isReady) throw StateError('No active garage session');
    final garage = _db.collection('garages').doc(GarageSession.garageId);
    await garage.collection('assets').doc('logo').delete();
    await garage.set({'logoUpdatedAt': 0}, SetOptions(merge: true));
    try {
      final f = await _cacheFile();
      if (await f.exists()) await f.delete();
    } catch (_) {}
    await _setCachedStamp(0);
    GarageSession.logoUpdatedAt = 0;
    logo.value = null;
  }

  /// Decode → orient → downscale → compress until the JPEG fits under [maxUploadBytes].
  static Uint8List? _encode(Uint8List source) {
    final decoded = img.decodeImage(source);
    if (decoded == null || decoded.width <= 0 || decoded.height <= 0) return null;
    // Gallery photos carry their rotation in EXIF; without this a logo can land sideways.
    var image = img.bakeOrientation(decoded);
    final longest = image.width > image.height ? image.width : image.height;
    if (longest > maxDimension) {
      image = image.width >= image.height
          ? img.copyResize(image, width: maxDimension, interpolation: img.Interpolation.average)
          : img.copyResize(image, height: maxDimension, interpolation: img.Interpolation.average);
    }
    // JPEG has no alpha: a transparent PNG logo is flattened onto white rather than black.
    if (image.hasAlpha) {
      final bg = img.Image(width: image.width, height: image.height);
      img.fill(bg, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(bg, image);
      image = bg;
    }
    var quality = 90;
    var bytes = img.encodeJpg(image, quality: quality);
    while (bytes.length > maxUploadBytes && quality > 40) {
      quality -= 15;
      bytes = img.encodeJpg(image, quality: quality);
    }
    return bytes.length > maxUploadBytes ? null : bytes;
  }

  /// Pulls the logo down unless the cache already matches [remoteStamp]; 0 means "no logo".
  static Future<void> refreshFromCloud([int? remoteStamp]) async {
    if (!GarageSession.isReady) return;
    await loadFromDisk();
    if (remoteStamp != null && remoteStamp == await _cachedStamp() && logo.value != null) return;
    if (remoteStamp == 0) {
      logo.value = null;
      return;
    }
    try {
      final snap = await _db.collection('garages').doc(GarageSession.garageId).collection('assets').doc('logo').get();
      final blob = snap.data()?['image'];
      if (blob is! Blob) {
        logo.value = null;
        return;
      }
      final bytes = blob.bytes;
      await _writeToDisk(bytes);
      final stamp = snap.data()?['updatedAtMillis'];
      await _setCachedStamp(stamp is num ? stamp.toInt() : DateTime.now().millisecondsSinceEpoch);
      logo.value = bytes;
    } catch (e) {
      debugPrint('Logo download failed: $e');
    }
  }
}
