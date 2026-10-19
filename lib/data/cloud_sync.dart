import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'models.dart';
import 'session.dart';

/// Mirrors the local tables into Cloud Firestore and back.
///
/// Documents live in root collections and are keyed `{garageId}_{localId}` so two workshops can
/// never collide on autoincrement ids. Every document carries a `garageId` field, which is what
/// the security rules enforce and what [pullAll] filters on.
///
/// Writes are fire-and-forget: Firestore's own offline queue holds them until the network is back,
/// so the UI never waits on the cloud.
class CloudSync {
  CloudSync._();

  static const jobCards = 'jobCards';
  static const cashItems = 'cashItems';
  static const inventoryItems = 'inventoryItems';
  static const memberships = 'memberships';
  static const customers = 'customers';
  static const serviceAlerts = 'serviceAlerts';
  static const teamMembers = 'teamMembers';
  static const stockIssues = 'stockIssues';
  static const teams = 'teams';
  static const roles = 'roles';

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static String _docId(int id) => '${GarageSession.garageId}_$id';

  static void write(String collection, Map<String, Object?> data) {
    if (!GarageSession.isReady) return;
    final id = data['id'] as int;
    final payload = <String, Object?>{
      ...data,
      'garageId': GarageSession.garageId,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    _db.collection(collection).doc(_docId(id)).set(payload, SetOptions(merge: true)).catchError((Object e) {
      debugPrint('Error saving $collection/${_docId(id)}: $e');
    });
  }

  static void remove(String collection, int id) {
    if (!GarageSession.isReady) return;
    _db.collection(collection).doc(_docId(id)).delete().catchError((Object e) {
      debugPrint('Error deleting $collection/${_docId(id)}: $e');
    });
  }

  static Future<List<Map<String, dynamic>>> _fetch(String collection) async {
    try {
      final snap = await _db.collection(collection).where('garageId', isEqualTo: GarageSession.garageId).get();
      return snap.docs.map((d) => d.data()).toList();
    } catch (e) {
      debugPrint('Failed pulling $collection: $e');
      return const [];
    }
  }

  /// Reads every collection this workshop owns. Returns an empty snapshot if not signed in.
  static Future<GarageSnapshot> pullAll() async {
    if (!GarageSession.isReady) return const GarageSnapshot();
    final results = await Future.wait([
      _fetch(jobCards),
      _fetch(cashItems),
      _fetch(inventoryItems),
      _fetch(memberships),
      _fetch(customers),
      _fetch(serviceAlerts),
      _fetch(teamMembers),
      _fetch(stockIssues),
      _fetch(teams),
      _fetch(roles),
    ]);
    return GarageSnapshot(
      jobCards: results[0].map(JobCard.fromMap).where((x) => x.id > 0).toList(),
      cashItems: results[1].map(CashItem.fromMap).where((x) => x.id > 0).toList(),
      inventoryItems:
          results[2].map(InventoryItem.fromMap).where((x) => x.id > 0 && x.name.trim().isNotEmpty).toList(),
      memberships: results[3].map(ServiceMembership.fromMap).where((x) => x.id > 0).toList(),
      customers: results[4].map(CustomerProfile.fromMap).where((x) => x.id > 0).toList(),
      serviceAlerts: results[5].map(ServiceAlert.fromMap).where((x) => x.id > 0).toList(),
      teamMembers: results[6].map(TeamMember.fromMap).where((x) => x.id > 0 && x.name.trim().isNotEmpty).toList(),
      stockIssues: results[7].map(StockIssue.fromMap).where((x) => x.id > 0 && x.itemName.trim().isNotEmpty).toList(),
      teams: results[8].map(Team.fromMap).where((x) => x.id > 0 && x.name.trim().isNotEmpty).toList(),
      roles: results[9].map(Role.fromMap).where((x) => x.id > 0 && x.name.trim().isNotEmpty).toList(),
    );
  }

  /// Pushes the whole local database up.
  static void pushAll(GarageSnapshot s) {
    if (!GarageSession.isReady) return;
    for (final x in s.jobCards) {
      write(jobCards, x.toMap());
    }
    for (final x in s.cashItems) {
      write(cashItems, x.toMap());
    }
    for (final x in s.inventoryItems) {
      write(inventoryItems, x.toMap());
    }
    for (final x in s.memberships) {
      write(memberships, x.toMap());
    }
    for (final x in s.customers) {
      write(customers, x.toMap());
    }
    for (final x in s.serviceAlerts) {
      write(serviceAlerts, x.toMap());
    }
    for (final x in s.teamMembers) {
      write(teamMembers, x.toMap());
    }
    for (final x in s.stockIssues) {
      write(stockIssues, x.toMap());
    }
    for (final x in s.teams) {
      write(teams, x.toMap());
    }
    for (final x in s.roles) {
      write(roles, x.toMap());
    }
  }
}
