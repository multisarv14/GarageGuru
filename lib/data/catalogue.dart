import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'session.dart';
import 'settings.dart';

part 'catalogue_data.dart';

/// Which kind of vehicle a catalogue entry — or a stock item — belongs to.
enum VehicleCategory {
  twoWheeler('TWO_WHEELER', '2 Wheeler'),
  fourWheeler('FOUR_WHEELER', '4 Wheeler'),
  both('BOTH', 'Both');

  const VehicleCategory(this.stored, this.label);

  final String stored;
  final String label;

  static VehicleCategory from(String? raw) {
    for (final c in values) {
      if (raw != null && c.stored.toLowerCase() == raw.toLowerCase()) return c;
    }
    return both;
  }
}

/// A priced entry in one of the master catalogues.
@immutable
class CatalogueEntry {
  final String title;
  final double price;
  final VehicleCategory category;

  const CatalogueEntry(this.title, this.price, this.category);
}

/// Vehicle type → brand → model → variants.
class VehicleTypeSpec {
  final String name;
  final VehicleCategory category;
  final Map<String, Map<String, List<String>>> brands;

  const VehicleTypeSpec(this.name, this.category, this.brands);
}

/// The bundled vehicle, service, spare and lubricant masters.
///
/// The workshop's [ServicingType] is the single filter applied to all of them, so choosing
/// "2 Wheeler" removes car makes, car services and car parts everywhere at once.
class VehicleCatalogue {
  VehicleCatalogue._();

  static bool matches(ServicingType type, VehicleCategory category) => switch (category) {
        VehicleCategory.both => true,
        VehicleCategory.twoWheeler => type.servicesTwoWheeler,
        VehicleCategory.fourWheeler => type.servicesFourWheeler,
      };

  static final List<VehicleTypeSpec> _allTypes = [..._twoWheelerTypes, ..._fourWheelerTypes];

  static VehicleTypeSpec? _specFor(String vehicleType) {
    for (final s in _allTypes) {
      if (s.name.toLowerCase() == vehicleType.toLowerCase()) return s;
    }
    return null;
  }

  static List<String> vehicleTypes(ServicingType type) =>
      _allTypes.where((s) => matches(type, s.category)).map((s) => s.name).toList();

  static VehicleCategory categoryOfVehicleType(String vehicleType) =>
      _specFor(vehicleType)?.category ?? VehicleCategory.both;

  static List<String> brandsFor(String vehicleType) =>
      (_specFor(vehicleType)?.brands.keys.toList() ?? <String>[])..sort();

  static List<String> modelsFor(String vehicleType, String brand) =>
      _specFor(vehicleType)?.brands[brand]?.keys.toList() ?? const [];

  static List<String> variantsFor(String vehicleType, String brand, String model) =>
      _specFor(vehicleType)?.brands[brand]?[model] ?? const [];

  static final List<CatalogueEntry> _allServices = [..._twoWheelerServices, ..._fourWheelerServices];

  static List<CatalogueEntry> defaultServicesFor(ServicingType type) =>
      _allServices.where((e) => matches(type, e.category)).toList();

  static List<CatalogueEntry> services(ServicingType type) => defaultServicesFor(type);

  static List<CatalogueEntry> spares(ServicingType type) =>
      _allSpares.where((e) => matches(type, e.category)).toList();

  static List<CatalogueEntry> lubes(ServicingType type) =>
      _allLubes.where((e) => matches(type, e.category)).toList();

  /// Reduces a title to letters and digits so punctuation cannot decide a price.
  static String _normalize(String title) => title.toLowerCase().replaceAll(_nonAlnum, '');

  static final _nonAlnum = RegExp(r'[^\p{L}\p{N}]', unicode: true);

  static final _trailingPrice = RegExp(r'\s-\s*₹?\s*[\d.,]+\s*$', caseSensitive: false);

  /// Best catalogue match for a bill line: exact first, then the *longest* containment.
  static double? _lookupPrice(String title, List<CatalogueEntry> pool) {
    final needle = _normalize(title.replaceAll(_trailingPrice, ''));
    if (needle.isEmpty) return null;
    for (final e in pool) {
      if (_normalize(e.title) == needle) return e.price;
    }
    CatalogueEntry? best;
    var bestLen = -1;
    for (final e in pool) {
      final entry = _normalize(e.title);
      if (entry.length > 3 && (needle.contains(entry) || entry.contains(needle)) && entry.length > bestLen) {
        best = e;
        bestLen = entry.length;
      }
    }
    return best?.price;
  }

  /// Catalogue rate for a service, used when a bill line carries no price of its own.
  static double? servicePrice(String title) => _lookupPrice(title, _allServices);

  /// Catalogue rate for a part or lubricant, used when a bill line carries no price.
  static double? materialPrice(String title) => _lookupPrice(title, [..._allSpares, ..._allLubes]);

  /// Guesses the category of a stock item added before categories existed.
  static VehicleCategory inferCategory(String name) {
    final lower = name.toLowerCase();
    const two = ['chain', 'sprocket', 'fork', 'clutch cable', 'brake shoe', 'speedometer', 'carburett'];
    const four = ['cabin', 'wiper', 'radiator', 'coolant', 'shock absorber', 'brake pad', 'rotor', '3.5l', '4l'];
    if (four.any(lower.contains)) return VehicleCategory.fourWheeler;
    if (two.any(lower.contains)) return VehicleCategory.twoWheeler;
    return VehicleCategory.both;
  }
}

/// Units a stock quantity can be counted in. A Service has no quantity, so it has no units.
class StockUnits {
  StockUnits._();

  static const spare = ['Piece', 'Pair', 'Set', 'Kit', 'Box', 'Pack', 'Meter', 'Kg', 'Litre', 'Other'];
  static const lube = ['ml', 'Litre', 'Bottle', 'Can', 'Tube', 'Pack', 'Box', 'Spray Can', 'NOS', 'Other'];

  static List<String> forStockType(String stockType) => switch (stockType.toLowerCase()) {
        'lube' => lube,
        'spare' => spare,
        _ => const [],
      };

  static String defaultFor(String stockType) {
    final list = forStockType(stockType);
    return list.isEmpty ? '' : list.first;
  }
}

/// The default service rate card published to Firestore (`serviceMaster`), with the bundled list
/// standing in until it arrives. This is only what a workshop imports from, never its own list.
class ServiceMasterStore {
  ServiceMasterStore._();

  static final ValueNotifier<List<CatalogueEntry>> entries = ValueNotifier(const []);

  static List<CatalogueEntry> defaultsFor(ServicingType type) {
    final cloud = entries.value;
    if (cloud.isEmpty) return VehicleCatalogue.defaultServicesFor(type);
    return cloud.where((e) => VehicleCatalogue.matches(type, e.category)).toList();
  }

  /// Failure is silent: the bundled list already covers the user.
  static Future<int> refresh() async {
    if (!GarageSession.isReady) return 0;
    try {
      final snap = await FirebaseFirestore.instance.collection('serviceMaster').get();
      final loaded = <CatalogueEntry>[];
      for (final doc in snap.docs) {
        if (doc.id == '_meta') continue;
        final d = doc.data();
        final name = d['name'];
        final price = d['price'];
        if (name is! String || name.trim().isEmpty || price is! num) continue;
        loaded.add(CatalogueEntry(name, price.toDouble(), VehicleCategory.from(d['category'] as String?)));
      }
      loaded.sort((a, b) => a.title.compareTo(b.title));
      if (loaded.isNotEmpty) entries.value = loaded;
      return loaded.length;
    } catch (e) {
      debugPrint('Could not read service master; using the bundled list: $e');
      return 0;
    }
  }

  /// Owner-only; the Cloud Function enforces that too.
  static Future<(bool, String)> publish() async {
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('publishServiceMaster').call();
      final written = (result.data is Map && result.data['written'] is num) ? (result.data['written'] as num).toInt() : 0;
      await refresh();
      return (true, 'Published $written services to the cloud');
    } on FirebaseFunctionsException catch (e) {
      return (false, e.message ?? 'Could not publish the service master');
    } catch (e) {
      return (false, 'Could not publish the service master');
    }
  }

  static void clear() => entries.value = const [];
}

/// One published model and the variants it comes in.
@immutable
class VehicleMasterEntry {
  final String type;
  final String brand;
  final String model;
  final List<String> variants;

  const VehicleMasterEntry(this.type, this.brand, this.model, this.variants);
}

/// The vehicle master behind the job card's Type → Brand → Model → Variant chain, read from
/// Firestore (`vehicleMaster`) and falling back to the bundled catalogue.
class VehicleMasterStore {
  VehicleMasterStore._();

  static final ValueNotifier<List<VehicleMasterEntry>> entries = ValueNotifier(const []);

  static bool _eq(String a, String b) => a.toLowerCase() == b.toLowerCase();

  /// Cloud types first, then anything only the bundled catalogue knows (the four-wheeler side).
  static List<String> vehicleTypes(ServicingType type) {
    final bundled = VehicleCatalogue.vehicleTypes(type);
    if (entries.value.isEmpty || !type.servicesTwoWheeler) return bundled;
    final out = <String>[];
    for (final t in [...entries.value.map((e) => e.type), ...bundled]) {
      if (!out.contains(t)) out.add(t);
    }
    return out;
  }

  static List<String> brandsFor(String vehicleType) {
    final cloud = entries.value.where((e) => _eq(e.type, vehicleType)).map((e) => e.brand).toSet().toList()..sort();
    return cloud.isNotEmpty ? cloud : VehicleCatalogue.brandsFor(vehicleType);
  }

  static List<String> modelsFor(String vehicleType, String brand) {
    final out = <String>[];
    for (final e in entries.value) {
      if (_eq(e.type, vehicleType) && _eq(e.brand, brand) && !out.contains(e.model)) out.add(e.model);
    }
    return out.isNotEmpty ? out : VehicleCatalogue.modelsFor(vehicleType, brand);
  }

  static List<String> variantsFor(String vehicleType, String brand, String model) {
    for (final e in entries.value) {
      if (_eq(e.type, vehicleType) && _eq(e.brand, brand) && _eq(e.model, model) && e.variants.isNotEmpty) {
        return e.variants;
      }
    }
    return VehicleCatalogue.variantsFor(vehicleType, brand, model);
  }

  static Future<int> refresh() async {
    if (!GarageSession.isReady) return 0;
    try {
      final snap = await FirebaseFirestore.instance.collection('vehicleMaster').get();
      final loaded = <VehicleMasterEntry>[];
      for (final doc in snap.docs) {
        if (doc.id == '_meta') continue;
        final d = doc.data();
        final type = d['type'], brand = d['brand'], model = d['model'];
        if (type is! String || type.isEmpty || brand is! String || brand.isEmpty || model is! String || model.isEmpty) {
          continue;
        }
        final variants = (d['variants'] is List) ? (d['variants'] as List).whereType<String>().toList() : <String>[];
        loaded.add(VehicleMasterEntry(type, brand, model, variants.isEmpty ? const ['Standard'] : variants));
      }
      if (loaded.isNotEmpty) entries.value = loaded;
      return loaded.length;
    } catch (e) {
      debugPrint('Could not read vehicle master; using the bundled catalogue: $e');
      return 0;
    }
  }

  static Future<(bool, String)> publish() async {
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('publishVehicleMaster').call();
      final written = (result.data is Map && result.data['written'] is num) ? (result.data['written'] as num).toInt() : 0;
      await refresh();
      return (true, 'Published $written vehicle models to the cloud');
    } on FirebaseFunctionsException catch (e) {
      return (false, e.message ?? 'Could not publish the vehicle master');
    } catch (e) {
      return (false, 'Could not publish the vehicle master');
    }
  }

  static void clear() => entries.value = const [];
}
