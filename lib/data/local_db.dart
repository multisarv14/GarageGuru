import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// The offline copy of one workshop's data.
///
/// The file name, table names, column names and version deliberately match the Room database
/// the Kotlin app shipped (`garage_guru_db`, v9). Installed as an update over that app, this
/// opens the very same file, so nothing typed offline before the upgrade is lost.
class LocalDb {
  static const _name = 'garage_guru_db';
  static const _version = 9;

  static const jobCards = 'job_cards';
  static const cashLedger = 'cash_ledger';
  static const inventory = 'inventory';
  static const stockIssues = 'stock_issues';
  static const memberships = 'service_memberships';
  static const customers = 'customer_profiles';
  static const teams = 'teams';
  static const roles = 'roles';
  static const teamMembers = 'team_members';
  static const serviceAlerts = 'service_alerts';

  static const _allTables = [
    jobCards,
    cashLedger,
    inventory,
    stockIssues,
    memberships,
    customers,
    teams,
    roles,
    teamMembers,
    serviceAlerts,
  ];

  // Column name → SQL type, in Room's order. Every column is NOT NULL, as Room declared them.
  static const Map<String, Map<String, String>> _schema = {
    jobCards: {
      'invoiceNumber': 'TEXT',
      'customerName': 'TEXT',
      'customerPhone': 'TEXT',
      'vehicleName': 'TEXT',
      'vehiclePlate': 'TEXT',
      'symptoms': 'TEXT',
      'diagnosis': 'TEXT',
      'status': 'TEXT',
      'tasks': 'TEXT',
      'materials': 'TEXT',
      'serviceCharges': 'REAL',
      'partsCharges': 'REAL',
      'taxes': 'REAL',
      'discount': 'REAL',
      'totalAmount': 'REAL',
      'vehicleType': 'TEXT',
      'vehicleMake': 'TEXT',
      'vehicleModel': 'TEXT',
      'vehicleVariant': 'TEXT',
      'vehicleKm': 'TEXT',
      'vehicleFuel': 'TEXT',
      'customerSerial': 'TEXT',
      'mechanicName': 'TEXT',
      'expectedDelivery': 'INTEGER',
      'customerRemarks': 'TEXT',
      'creationTime': 'INTEGER',
    },
    cashLedger: {
      'type': 'TEXT',
      'amount': 'REAL',
      'category': 'TEXT',
      'paymentMode': 'TEXT',
      'description': 'TEXT',
      'timestamp': 'INTEGER',
    },
    inventory: {
      'name': 'TEXT',
      'stockType': 'TEXT',
      'vehicleCategory': 'TEXT',
      'companyName': 'TEXT',
      'partCode': 'TEXT',
      'quantity': 'INTEGER',
      'unit': 'TEXT',
      'purchasePrice': 'REAL',
      'minStockAlert': 'INTEGER',
      'unitPrice': 'REAL',
    },
    stockIssues: {
      'inventoryItemId': 'INTEGER',
      'itemName': 'TEXT',
      'quantity': 'INTEGER',
      'unitPrice': 'REAL',
      'issuedTo': 'TEXT',
      'jobCardId': 'INTEGER',
      'reason': 'TEXT',
      'timestamp': 'INTEGER',
    },
    memberships: {
      'customerName': 'TEXT',
      'customerPhone': 'TEXT',
      'membershipType': 'TEXT',
      'monthlyWashLimit': 'INTEGER',
      'washesUsed': 'INTEGER',
      'renewalDate': 'TEXT',
      'pendingBalance': 'REAL',
    },
    customers: {
      'clientId': 'TEXT',
      'name': 'TEXT',
      'phone': 'TEXT',
      'email': 'TEXT',
      'vehicleName': 'TEXT',
      'vehiclePlate': 'TEXT',
      'address': 'TEXT',
      'notes': 'TEXT',
      'creationTime': 'INTEGER',
    },
    teams: {
      'name': 'TEXT',
      'description': 'TEXT',
      'isActive': 'INTEGER',
      'creationTime': 'INTEGER',
    },
    roles: {
      'name': 'TEXT',
      'description': 'TEXT',
      'permissionsJson': 'TEXT',
      'isSystem': 'INTEGER',
      'creationTime': 'INTEGER',
    },
    teamMembers: {
      'name': 'TEXT',
      'role': 'TEXT',
      'phone': 'TEXT',
      'password': 'TEXT',
      'isOwner': 'INTEGER',
      'teamId': 'INTEGER',
      'roleId': 'INTEGER',
      'isActive': 'INTEGER',
      'authUid': 'TEXT',
      'email': 'TEXT',
      'creationTime': 'INTEGER',
    },
    serviceAlerts: {
      'customerName': 'TEXT',
      'customerPhone': 'TEXT',
      'vehiclePlate': 'TEXT',
      'serviceType': 'TEXT',
      'intervalKm': 'INTEGER',
      'dueDaysLeft': 'INTEGER',
      'dueDateString': 'TEXT',
      'dueTimestamp': 'INTEGER',
      'status': 'TEXT',
      'reminderNotes': 'TEXT',
    },
  };

  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), _name);
    return openDatabase(
      path,
      version: _version,
      onCreate: (db, _) => _createAll(db),
      // Room was configured with fallbackToDestructiveMigration; an older file is rebuilt the
      // same way. The cloud copy is the source of truth and is pulled straight back down.
      onUpgrade: (db, _, _) async {
        for (final t in _allTables) {
          await db.execute('DROP TABLE IF EXISTS `$t`');
        }
        await _createAll(db);
      },
      onDowngrade: onDatabaseDowngradeDelete,
      // A file left behind by Room may be missing a table if it was created by an older build;
      // creating any that are absent keeps every query below safe.
      onOpen: _createAll,
    );
  }

  static Future<void> _createAll(Database db) async {
    for (final entry in _schema.entries) {
      final cols = entry.value.entries.map((c) => '`${c.key}` ${c.value} NOT NULL').join(', ');
      await db.execute(
        'CREATE TABLE IF NOT EXISTS `${entry.key}` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, $cols)',
      );
    }
  }

  /// Booleans become 0/1 and a zero id is dropped so SQLite assigns the next one.
  static Map<String, Object?> _row(Map<String, Object?> map) {
    final out = <String, Object?>{};
    map.forEach((k, v) {
      if (k == 'id' && v == 0) return;
      out[k] = v is bool ? (v ? 1 : 0) : v;
    });
    return out;
  }

  /// Insert-or-replace, returning the row id — Room's `OnConflictStrategy.REPLACE`.
  Future<int> upsert(String table, Map<String, Object?> map) async {
    final d = await db;
    return d.insert(table, _row(map), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteById(String table, int id) async {
    final d = await db;
    await d.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, Object?>>> _query(String table, String orderBy) async {
    final d = await db;
    return d.query(table, orderBy: orderBy);
  }

  Future<List<JobCard>> allJobCards() async =>
      (await _query(jobCards, 'creationTime DESC')).map(JobCard.fromMap).toList();
  Future<List<CashItem>> allCashItems() async =>
      (await _query(cashLedger, 'timestamp DESC')).map(CashItem.fromMap).toList();
  Future<List<InventoryItem>> allInventory() async =>
      (await _query(inventory, 'name ASC')).map(InventoryItem.fromMap).toList();
  Future<List<StockIssue>> allStockIssues() async =>
      (await _query(stockIssues, 'timestamp DESC')).map(StockIssue.fromMap).toList();
  Future<List<ServiceMembership>> allMemberships() async =>
      (await _query(memberships, 'customerName ASC')).map(ServiceMembership.fromMap).toList();
  Future<List<CustomerProfile>> allCustomers() async =>
      (await _query(customers, 'name ASC')).map(CustomerProfile.fromMap).toList();
  Future<List<ServiceAlert>> allServiceAlerts() async =>
      (await _query(serviceAlerts, 'dueTimestamp ASC')).map(ServiceAlert.fromMap).toList();
  Future<List<TeamMember>> allTeamMembers() async =>
      (await _query(teamMembers, 'isOwner DESC, name ASC')).map(TeamMember.fromMap).toList();
  Future<List<Team>> allTeams() async => (await _query(teams, 'name ASC')).map(Team.fromMap).toList();
  Future<List<Role>> allRoles() async => (await _query(roles, 'name ASC')).map(Role.fromMap).toList();

  Future<void> updateServiceAlertStatus(int id, String status) async {
    final d = await db;
    await d.update(serviceAlerts, {'status': status}, where: 'id = ?', whereArgs: [id]);
  }

  /// Writes everything the cloud returned. Ids match, so REPLACE keeps rows in step.
  Future<void> applySnapshot(GarageSnapshot s) async {
    final d = await db;
    final batch = d.batch();
    void put(String table, Map<String, Object?> m) =>
        batch.insert(table, _row(m), conflictAlgorithm: ConflictAlgorithm.replace);
    for (final x in s.jobCards) {
      put(jobCards, x.toMap());
    }
    for (final x in s.cashItems) {
      put(cashLedger, x.toMap());
    }
    for (final x in s.inventoryItems) {
      put(inventory, x.toMap());
    }
    for (final x in s.memberships) {
      put(memberships, x.toMap());
    }
    for (final x in s.customers) {
      put(customers, x.toMap());
    }
    for (final x in s.serviceAlerts) {
      put(serviceAlerts, x.toMap());
    }
    for (final x in s.teamMembers) {
      put(teamMembers, x.toMap());
    }
    for (final x in s.stockIssues) {
      put(stockIssues, x.toMap());
    }
    for (final x in s.teams) {
      put(teams, x.toMap());
    }
    for (final x in s.roles) {
      put(roles, x.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<GarageSnapshot> snapshot() async => GarageSnapshot(
        jobCards: await allJobCards(),
        cashItems: await allCashItems(),
        inventoryItems: await allInventory(),
        memberships: await allMemberships(),
        customers: await allCustomers(),
        serviceAlerts: await allServiceAlerts(),
        teamMembers: await allTeamMembers(),
        stockIssues: await allStockIssues(),
        teams: await allTeams(),
        roles: await allRoles(),
      );

  /// Wipes every table and resets the id counters, so the next workshop starts at id 1.
  Future<void> clearAll() async {
    final d = await db;
    await d.transaction((txn) async {
      for (final t in _allTables) {
        await txn.delete(t);
      }
      final names = _allTables.map((t) => "'$t'").join(',');
      try {
        await txn.execute('DELETE FROM sqlite_sequence WHERE name IN ($names)');
      } catch (_) {
        // sqlite_sequence only exists once an AUTOINCREMENT row was ever inserted.
      }
    });
  }
}
