import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session.dart';

/// What the workshop actually services. It decides which vehicle types, services, spares and
/// lubricants the rest of the app offers at all.
enum ServicingType {
  twoWheeler('TWO_WHEELER', '2 Wheeler'),
  fourWheeler('FOUR_WHEELER', '4 Wheeler'),
  both('BOTH', 'Both 2 Wheeler & 4 Wheeler');

  const ServicingType(this.stored, this.label);

  final String stored;
  final String label;

  bool get servicesTwoWheeler => this == twoWheeler || this == both;
  bool get servicesFourWheeler => this == fourWheeler || this == both;

  static ServicingType from(String? raw) {
    for (final t in values) {
      if (raw != null && t.stored.toLowerCase() == raw.toLowerCase()) return t;
    }
    return both;
  }
}

/// One snapshot of the whole workshop configuration.
@immutable
class SettingsSnapshot {
  final String clientId;
  final ServicingType servicingType;
  final bool servicingTypeChosen;
  final String address;
  final String gstin;

  /// "GST Applicable — Yes / No". When No, nothing tax-shaped reaches an invoice.
  final bool gstApplicable;
  final double cgstPercent;
  final double sgstPercent;
  final String invoicePrefix;
  final int invoiceStartNumber;

  /// Next invoice serial to hand out; 0 until the first one is allocated.
  final int invoiceNextNumber;
  final bool stockValidationEnabled;
  final bool showVehicleOnInvoice;
  final bool setupCompleted;

  const SettingsSnapshot({
    this.clientId = '',
    this.servicingType = ServicingType.both,
    this.servicingTypeChosen = false,
    this.address = '',
    this.gstin = '',
    this.gstApplicable = true,
    this.cgstPercent = 9,
    this.sgstPercent = 9,
    this.invoicePrefix = '',
    this.invoiceStartNumber = 1001,
    this.invoiceNextNumber = 0,
    this.stockValidationEnabled = true,
    this.showVehicleOnInvoice = true,
    this.setupCompleted = false,
  });

  /// Total GST rate. CGST and SGST are stored apart but always charged together.
  double get gstRatePercent => cgstPercent + sgstPercent;

  double cgstOn(double subtotal) => gstApplicable ? subtotal * (cgstPercent / 100.0) : 0;
  double sgstOn(double subtotal) => gstApplicable ? subtotal * (sgstPercent / 100.0) : 0;
  double taxOn(double subtotal) => cgstOn(subtotal) + sgstOn(subtotal);

  /// What the owner still has to fill in before the workshop is properly configured.
  List<String> get pendingSetup {
    final out = <String>[];
    if (!servicingTypeChosen) out.add('Garage servicing type');
    if (address.trim().isEmpty) out.add('Garage address');
    if (gstApplicable) {
      if (gstin.trim().isEmpty) {
        out.add('GSTIN');
      } else if (!GarageSettings.isValidGstin(gstin)) {
        out.add('Valid GSTIN');
      }
      if (gstRatePercent <= 0) out.add('CGST / SGST rates');
    }
    if (invoicePrefix.trim().isEmpty) out.add('Invoice prefix code');
    if (invoiceStartNumber <= 0) out.add('Invoice start number');
    return out;
  }

  bool get isFullyConfigured => pendingSetup.isEmpty;
}

/// Everything the owner configures about their workshop: address, GST position, invoice
/// numbering and the stock rules.
///
/// Mirrored into SharedPreferences (so a cold start bills correctly offline) and into
/// `garages/{garageId}` (so a reinstall or a second device inherits it).
class GarageSettings {
  GarageSettings._();

  static const _p = 'settings.';
  static const firstClientSerial = 101;

  /// Every workshop registered through this app is also registered with the app operator.
  static const appAdminEmail = 'ceomultisarv@gmail.com';

  static SharedPreferences? _prefs;
  static final ValueNotifier<SettingsSnapshot> state = ValueNotifier(const SettingsSnapshot());

  static SettingsSnapshot get current => state.value;

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Future<void> init() async {
    if (_prefs != null) return;
    final p = await SharedPreferences.getInstance();
    _prefs = p;
    state.value = SettingsSnapshot(
      clientId: p.getString('${_p}clientId') ?? '',
      servicingType: ServicingType.from(p.getString('${_p}servicingType')),
      servicingTypeChosen: p.getBool('${_p}servicingTypeChosen') ?? false,
      address: p.getString('${_p}address') ?? '',
      gstin: p.getString('${_p}gstin') ?? '',
      gstApplicable: p.getBool('${_p}gstApplicable') ?? true,
      cgstPercent: p.getDouble('${_p}cgstPercent') ?? 9,
      sgstPercent: p.getDouble('${_p}sgstPercent') ?? 9,
      invoicePrefix: p.getString('${_p}invoicePrefix') ?? '',
      invoiceStartNumber: p.getInt('${_p}invoiceStartNumber') ?? 1001,
      invoiceNextNumber: p.getInt('${_p}invoiceNextNumber') ?? 0,
      stockValidationEnabled: p.getBool('${_p}stockValidationEnabled') ?? true,
      showVehicleOnInvoice: p.getBool('${_p}showVehicleOnInvoice') ?? true,
      setupCompleted: p.getBool('${_p}setupCompleted') ?? false,
    );
  }

  /// Applies a partial change. Unnamed arguments keep their current value, so a screen that only
  /// flips the GST switch cannot accidentally blank out the address.
  static void update({
    String? clientId,
    ServicingType? servicingType,
    bool? servicingTypeChosen,
    String? address,
    String? gstin,
    bool? gstApplicable,
    double? cgstPercent,
    double? sgstPercent,
    String? invoicePrefix,
    int? invoiceStartNumber,
    int? invoiceNextNumber,
    bool? stockValidationEnabled,
    bool? showVehicleOnInvoice,
    bool? setupCompleted,
    bool syncToCloud = true,
  }) {
    final now = state.value;
    final next = SettingsSnapshot(
      // A Client ID is issued once and then never moves — a printed invoice must stay traceable.
      clientId: now.clientId.isNotEmpty ? now.clientId : (clientId ?? ''),
      servicingType: servicingType ?? now.servicingType,
      servicingTypeChosen: servicingTypeChosen ?? now.servicingTypeChosen,
      address: address ?? now.address,
      gstin: gstin ?? now.gstin,
      gstApplicable: gstApplicable ?? now.gstApplicable,
      cgstPercent: cgstPercent ?? now.cgstPercent,
      sgstPercent: sgstPercent ?? now.sgstPercent,
      invoicePrefix: invoicePrefix ?? now.invoicePrefix,
      invoiceStartNumber: invoiceStartNumber ?? now.invoiceStartNumber,
      invoiceNextNumber: invoiceNextNumber ?? now.invoiceNextNumber,
      stockValidationEnabled: stockValidationEnabled ?? now.stockValidationEnabled,
      showVehicleOnInvoice: showVehicleOnInvoice ?? now.showVehicleOnInvoice,
      setupCompleted: setupCompleted ?? now.setupCompleted,
    );
    state.value = next;

    final p = _prefs;
    if (p != null) {
      p.setString('${_p}clientId', next.clientId);
      p.setString('${_p}servicingType', next.servicingType.stored);
      p.setBool('${_p}servicingTypeChosen', next.servicingTypeChosen);
      p.setString('${_p}address', next.address);
      p.setString('${_p}gstin', next.gstin);
      p.setBool('${_p}gstApplicable', next.gstApplicable);
      p.setDouble('${_p}cgstPercent', next.cgstPercent);
      p.setDouble('${_p}sgstPercent', next.sgstPercent);
      p.setString('${_p}invoicePrefix', next.invoicePrefix);
      p.setInt('${_p}invoiceStartNumber', next.invoiceStartNumber);
      p.setInt('${_p}invoiceNextNumber', next.invoiceNextNumber);
      p.setBool('${_p}stockValidationEnabled', next.stockValidationEnabled);
      p.setBool('${_p}showVehicleOnInvoice', next.showVehicleOnInvoice);
      p.setBool('${_p}setupCompleted', next.setupCompleted);
    }

    if (syncToCloud) _pushToCloud(next);
  }

  static void _pushToCloud(SettingsSnapshot s) {
    if (!GarageSession.isReady) return;
    _db.collection('garages').doc(GarageSession.garageId).set({
      'clientId': s.clientId,
      'servicingType': s.servicingType.stored,
      'servicingTypeChosen': s.servicingTypeChosen,
      'address': s.address,
      'gstNumber': s.gstin,
      'gstApplicable': s.gstApplicable,
      'cgstPercent': s.cgstPercent,
      'sgstPercent': s.sgstPercent,
      'taxRatePercent': s.gstRatePercent,
      'invoicePrefix': s.invoicePrefix,
      'invoiceStartNumber': s.invoiceStartNumber,
      'invoiceNextNumber': s.invoiceNextNumber,
      'stockValidationEnabled': s.stockValidationEnabled,
      'showVehicleOnInvoice': s.showVehicleOnInvoice,
      'setupCompleted': s.setupCompleted,
      'appAdminEmail': appAdminEmail,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)).catchError((Object e) {
      debugPrint('Could not push garage settings: $e');
    });
  }

  /// Applies whatever the `garages/{id}` document holds, without echoing it straight back up.
  static void applyFromCloud(Map<String, dynamic> doc) {
    final now = state.value;
    String? str(String k) => doc[k] is String ? doc[k] as String : null;
    bool? boolean(String k) => doc[k] is bool ? doc[k] as bool : null;
    double? dbl(String k) => doc[k] is num ? (doc[k] as num).toDouble() : null;
    int? integer(String k) => doc[k] is num ? (doc[k] as num).toInt() : null;

    final cloudClient = str('clientId');
    final cloudType = str('servicingType');
    update(
      clientId: (cloudClient != null && cloudClient.isNotEmpty) ? cloudClient : now.clientId,
      servicingType: cloudType != null ? ServicingType.from(cloudType) : now.servicingType,
      servicingTypeChosen: boolean('servicingTypeChosen'),
      address: str('address'),
      gstin: str('gstNumber'),
      gstApplicable: boolean('gstApplicable'),
      cgstPercent: dbl('cgstPercent'),
      sgstPercent: dbl('sgstPercent'),
      invoicePrefix: str('invoicePrefix'),
      invoiceStartNumber: integer('invoiceStartNumber'),
      // The higher of the two wins, so a stale device can never re-issue a used invoice number.
      invoiceNextNumber: (integer('invoiceNextNumber') ?? 0) > now.invoiceNextNumber
          ? integer('invoiceNextNumber')
          : now.invoiceNextNumber,
      stockValidationEnabled: boolean('stockValidationEnabled'),
      showVehicleOnInvoice: boolean('showVehicleOnInvoice'),
      setupCompleted: boolean('setupCompleted'),
      syncToCloud: false,
    );
  }

  static void clear() {
    state.value = const SettingsSnapshot();
    final p = _prefs;
    if (p != null) {
      for (final k in p.getKeys().where((k) => k.startsWith(_p)).toList()) {
        p.remove(k);
      }
    }
  }

  // ------------------------------------------------------------------
  // Client ID
  // ------------------------------------------------------------------

  /// The garage code inside a Client ID: the initials of the workshop name ("Shree Garage" → SG).
  static String garageCodeFor(String garageName) {
    final words = garageName
        .trim()
        .split(RegExp(r'\s+'))
        .map((w) => w.split('').where(_isLetter).join())
        .where((w) => w.isNotEmpty)
        .toList();
    String code;
    if (words.isEmpty) {
      code = 'GG';
    } else if (words.length == 1) {
      code = words[0].length >= 2 ? words[0].substring(0, 2) : words[0];
    } else {
      code = words.take(2).map((w) => w[0]).join();
    }
    return code.toUpperCase().padRight(2, 'X');
  }

  static bool _isLetter(String c) => c.toLowerCase() != c.toUpperCase();

  /// `GG` + garage code + `-` + YY + MM + serial, e.g. `GGSG-2608101`.
  static String formatClientId(String garageName, int serial, DateTime at) {
    final yy = (at.year % 100).toString().padLeft(2, '0');
    final mm = at.month.toString().padLeft(2, '0');
    return 'GG${garageCodeFor(garageName)}-$yy$mm$serial';
  }

  /// Issues this workshop's Client ID once and then leaves it alone.
  ///
  /// Prefers an id already on this device, then one on the garage document, and only then mints
  /// a new serial from a Firestore transaction on `counters/clientId` so two workshops can never
  /// share one. Offline, nothing is issued and the next launch retries.
  static Future<String> ensureClientId(String garageName) async {
    final existing = state.value.clientId;
    if (existing.isNotEmpty) return existing;
    if (!GarageSession.isReady) return '';
    final garageRef = _db.collection('garages').doc(GarageSession.garageId);
    try {
      final snap = await garageRef.get();
      final onDoc = (snap.data()?['clientId'] as String?) ?? '';
      if (onDoc.isNotEmpty) {
        update(clientId: onDoc, syncToCloud: false);
        return onDoc;
      }
      final counterRef = _db.collection('counters').doc('clientId');
      final serial = await _db.runTransaction<int>((txn) async {
        final c = await txn.get(counterRef);
        final next = c.data()?['next'];
        final value = next is num ? next.toInt() : firstClientSerial;
        txn.set(counterRef, {'next': value + 1}, SetOptions(merge: true));
        return value;
      });
      final clientId = formatClientId(garageName, serial, DateTime.now());
      update(clientId: clientId, syncToCloud: false);
      await garageRef.set({
        'clientId': clientId,
        'clientSerial': serial,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await _db.collection('admin').doc(GarageSession.uid).set({'clientId': clientId}, SetOptions(merge: true));
      return clientId;
    } catch (e) {
      debugPrint('Client ID could not be issued yet: $e');
      return '';
    }
  }

  // ------------------------------------------------------------------
  // GSTIN
  // ------------------------------------------------------------------

  static final _gstin = RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$');

  /// Format check only — nothing in the app can confirm the number is actually registered.
  static bool isValidGstin(String gstin) => _gstin.hasMatch(gstin.trim().toUpperCase());

  // ------------------------------------------------------------------
  // Invoice numbering
  // ------------------------------------------------------------------

  /// Hands out the next invoice number, e.g. `SG1001` then `SG1002`, skipping any number a cloud
  /// restore has already brought back.
  static String allocateInvoiceNumber(Iterable<String> alreadyIssued) {
    final s = state.value;
    final prefix = s.invoicePrefix.trim();
    final start = s.invoiceStartNumber < 1 ? 1 : s.invoiceStartNumber;

    var highestUsed = 0;
    for (final n in alreadyIssued) {
      if (!n.toLowerCase().startsWith(prefix.toLowerCase())) continue;
      final v = int.tryParse(n.substring(prefix.length).trim());
      if (v != null && v > highestUsed) highestUsed = v;
    }

    var candidate = [s.invoiceNextNumber, start, highestUsed + 1].reduce((a, b) => a > b ? a : b);
    final taken = alreadyIssued.map((e) => e.toUpperCase()).toSet();
    while (taken.contains('$prefix$candidate'.toUpperCase())) {
      candidate++;
    }
    update(invoiceNextNumber: candidate + 1);
    return '$prefix$candidate';
  }
}
