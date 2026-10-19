import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../data/auth_service.dart';
import '../data/catalogue.dart';
import '../data/cloud_sync.dart';
import '../data/local_db.dart';
import '../data/models.dart';
import '../data/permissions.dart';
import '../data/session.dart';
import '../data/settings.dart';

/// The app's single source of state: every list the screens show, plus every action that
/// changes one.
///
/// Each action writes the local database first (so the UI is instant and works offline), then
/// mirrors the row to Firestore. No demo data is ever inserted — a new workshop starts empty.
class GarageStore extends ChangeNotifier {
  GarageStore(this._db);

  final LocalDb _db;

  List<JobCard> jobCards = const [];
  List<CashItem> cashItems = const [];
  List<InventoryItem> inventory = const [];
  List<ServiceMembership> memberships = const [];
  List<CustomerProfile> customers = const [];
  List<ServiceAlert> serviceAlerts = const [];
  List<TeamMember> teamMembers = const [];
  List<StockIssue> stockIssues = const [];
  List<Team> teams = const [];
  List<Role> roles = const [];

  bool isOffline = false;
  bool isSyncing = false;
  String lastSyncMessage = '';

  StreamSubscription<List<ConnectivityResult>>? _connectivity;
  bool _disposed = false;

  // ------------------------------------------------------------------
  // Loading
  // ------------------------------------------------------------------

  Future<void> loadAll() async {
    final results = await Future.wait<Object>([
      _db.allJobCards(),
      _db.allCashItems(),
      _db.allInventory(),
      _db.allMemberships(),
      _db.allCustomers(),
      _db.allServiceAlerts(),
      _db.allTeamMembers(),
      _db.allStockIssues(),
      _db.allTeams(),
      _db.allRoles(),
    ]);
    jobCards = results[0] as List<JobCard>;
    cashItems = results[1] as List<CashItem>;
    inventory = results[2] as List<InventoryItem>;
    memberships = results[3] as List<ServiceMembership>;
    customers = results[4] as List<CustomerProfile>;
    serviceAlerts = results[5] as List<ServiceAlert>;
    teamMembers = results[6] as List<TeamMember>;
    stockIssues = results[7] as List<StockIssue>;
    teams = results[8] as List<Team>;
    roles = results[9] as List<Role>;
    _notify();
  }

  Future<void> _reload(String table) async {
    switch (table) {
      case LocalDb.jobCards:
        jobCards = await _db.allJobCards();
      case LocalDb.cashLedger:
        cashItems = await _db.allCashItems();
      case LocalDb.inventory:
        inventory = await _db.allInventory();
      case LocalDb.memberships:
        memberships = await _db.allMemberships();
      case LocalDb.customers:
        customers = await _db.allCustomers();
      case LocalDb.serviceAlerts:
        serviceAlerts = await _db.allServiceAlerts();
      case LocalDb.teamMembers:
        teamMembers = await _db.allTeamMembers();
      case LocalDb.stockIssues:
        stockIssues = await _db.allStockIssues();
      case LocalDb.teams:
        teams = await _db.allTeams();
      case LocalDb.roles:
        roles = await _db.allRoles();
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Saves a row locally, mirrors it to the cloud and returns the stored id.
  Future<int> _save(String table, String collection, Map<String, Object?> map) async {
    final assigned = await _db.upsert(table, map);
    final id = (map['id'] as int) == 0 ? assigned : map['id'] as int;
    CloudSync.write(collection, {...map, 'id': id});
    await _reload(table);
    return id;
  }

  Future<void> _delete(String table, String collection, int id) async {
    await _db.deleteById(table, id);
    CloudSync.remove(collection, id);
    await _reload(table);
  }

  // ------------------------------------------------------------------
  // Connectivity
  // ------------------------------------------------------------------

  /// Follows the *default* network rather than individual ones, so a Wi-Fi/data handover never
  /// leaves the offline banner stuck on.
  void startNetworkMonitoring() {
    if (_connectivity != null) return;
    final c = Connectivity();
    void apply(List<ConnectivityResult> r) {
      final offline = r.isEmpty || r.every((x) => x == ConnectivityResult.none);
      if (offline != isOffline) {
        isOffline = offline;
        _notify();
      }
    }

    c.checkConnectivity().then(apply).catchError((Object _) {});
    _connectivity = c.onConnectivityChanged.listen(apply);
  }

  @override
  void dispose() {
    _disposed = true;
    _connectivity?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Job cards
  // ------------------------------------------------------------------

  /// Saves a job card, giving it an invoice number the first time. The number then travels with
  /// the card, so editing or reopening a bill never renumbers it.
  Future<JobCard> addJobCard(JobCard job) async {
    final numbered = job.invoiceNumber.isEmpty
        ? job.copyWith(
            invoiceNumber: GarageSettings.allocateInvoiceNumber(
              jobCards.map((j) => j.invoiceNumber).where((n) => n.isNotEmpty),
            ),
          )
        : job;
    final id = await _save(LocalDb.jobCards, CloudSync.jobCards, numbered.toMap());
    return numbered.copyWith(id: id);
  }

  Future<JobCard> saveJobCard(JobCard job) async {
    await _save(LocalDb.jobCards, CloudSync.jobCards, job.toMap());
    return job;
  }

  Future<JobCard> updateJobCardStatus(JobCard job, String status) => saveJobCard(job.copyWith(status: status));

  Future<void> deleteJobCard(int id) => _delete(LocalDb.jobCards, CloudSync.jobCards, id);

  JobCard? jobById(int id) {
    for (final j in jobCards) {
      if (j.id == id) return j;
    }
    return null;
  }

  // ------------------------------------------------------------------
  // Cash ledger
  // ------------------------------------------------------------------

  Future<void> addCashItem(CashItem item) => _save(LocalDb.cashLedger, CloudSync.cashItems, item.toMap());

  Future<void> deleteCashItem(int id) => _delete(LocalDb.cashLedger, CloudSync.cashItems, id);

  // ------------------------------------------------------------------
  // Inventory
  // ------------------------------------------------------------------

  Future<void> addInventoryItem(InventoryItem item) =>
      _save(LocalDb.inventory, CloudSync.inventoryItems, item.toMap());

  Future<void> deleteInventory(int id) => _delete(LocalDb.inventory, CloudSync.inventoryItems, id);

  InventoryItem? inventoryById(int id) {
    for (final i in inventory) {
      if (i.id == id) return i;
    }
    return null;
  }

  /// Moves [delta] units in or out of a stock row, floored at zero.
  Future<void> adjustInventoryQuantity(InventoryItem item, int delta) async {
    if (delta == 0) return;
    final fresh = inventoryById(item.id) ?? item;
    final next = fresh.quantity + delta;
    await addInventoryItem(fresh.copyWith(quantity: next < 0 ? 0 : next));
  }

  /// Copies the default service rate card into this workshop's own Service Master, skipping
  /// names it already has. Returns (added, skipped).
  Future<(int, int)> importDefaultServices() async {
    final defaults = ServiceMasterStore.defaultsFor(GarageSettings.current.servicingType);
    final existing = inventory.where((i) => i.isService).map((i) => i.name.trim().toLowerCase()).toSet();
    var added = 0;
    for (final entry in defaults) {
      if (existing.contains(entry.title.trim().toLowerCase())) continue;
      final item = InventoryItem(
        name: entry.title,
        stockType: 'Service',
        vehicleCategory: entry.category.stored,
        quantity: 0,
        minStockAlert: 0,
        unitPrice: entry.price,
      );
      final id = await _db.upsert(LocalDb.inventory, item.toMap());
      CloudSync.write(CloudSync.inventoryItems, item.copyWith(id: id).toMap());
      existing.add(entry.title.trim().toLowerCase());
      added++;
    }
    await _reload(LocalDb.inventory);
    return (added, defaults.length - added);
  }

  // ------------------------------------------------------------------
  // Stock issues
  // ------------------------------------------------------------------

  /// Records a withdrawal and deducts it from the shelf in one go, so the two never disagree.
  Future<void> issueStock(InventoryItem item, int quantity, String issuedTo, String reason, {int jobCardId = 0}) async {
    if (quantity <= 0) return;
    final fresh = inventoryById(item.id) ?? item;
    final available = fresh.quantity < 0 ? 0 : fresh.quantity;
    final issued = quantity > available ? available : quantity;
    if (issued <= 0) return;
    await addInventoryItem(fresh.copyWith(quantity: fresh.quantity - issued));
    await _save(
      LocalDb.stockIssues,
      CloudSync.stockIssues,
      StockIssue(
        inventoryItemId: fresh.id,
        itemName: fresh.name,
        quantity: issued,
        unitPrice: fresh.unitPrice,
        issuedTo: issuedTo,
        jobCardId: jobCardId,
        reason: reason,
      ).toMap(),
    );
  }

  /// Reverses an issue: the log entry goes away and the units go back on the shelf.
  Future<void> revertStockIssue(StockIssue issue) async {
    final item = inventoryById(issue.inventoryItemId);
    if (item != null) await addInventoryItem(item.copyWith(quantity: item.quantity + issue.quantity));
    await _delete(LocalDb.stockIssues, CloudSync.stockIssues, issue.id);
  }

  // ------------------------------------------------------------------
  // Memberships
  // ------------------------------------------------------------------

  Future<void> addMembership(ServiceMembership m) => _save(LocalDb.memberships, CloudSync.memberships, m.toMap());

  Future<void> recordMembershipWash(ServiceMembership m) async {
    if (m.washesUsed >= m.monthlyWashLimit) return;
    await addMembership(m.copyWith(washesUsed: m.washesUsed + 1));
  }

  Future<void> deleteMembership(int id) => _delete(LocalDb.memberships, CloudSync.memberships, id);

  // ------------------------------------------------------------------
  // Customers
  // ------------------------------------------------------------------

  /// Saves a client profile, minting a `CL-0007` style Client ID from its row id the first time.
  Future<void> addCustomerProfile(CustomerProfile c) async {
    final assigned = await _db.upsert(LocalDb.customers, c.toMap());
    var saved = c.id == 0 ? c.copyWith(id: assigned) : c;
    if (saved.clientId.isEmpty) {
      saved = saved.copyWith(clientId: 'CL-${saved.id.toString().padLeft(4, '0')}');
      await _db.upsert(LocalDb.customers, saved.toMap());
    }
    CloudSync.write(CloudSync.customers, saved.toMap());
    await _reload(LocalDb.customers);
  }

  Future<void> deleteCustomerProfile(int id) => _delete(LocalDb.customers, CloudSync.customers, id);

  // ------------------------------------------------------------------
  // Service alerts
  // ------------------------------------------------------------------

  Future<void> addServiceAlert(ServiceAlert a) => _save(LocalDb.serviceAlerts, CloudSync.serviceAlerts, a.toMap());

  Future<void> deleteServiceAlert(int id) => _delete(LocalDb.serviceAlerts, CloudSync.serviceAlerts, id);

  Future<void> updateServiceAlertStatus(int id, String status) async {
    await _db.updateServiceAlertStatus(id, status);
    for (final a in serviceAlerts) {
      if (a.id == id) CloudSync.write(CloudSync.serviceAlerts, a.copyWith(status: status).toMap());
    }
    await _reload(LocalDb.serviceAlerts);
  }

  int get pendingAlertCount => serviceAlerts.where((a) => a.status != 'SERVICED' && a.status != 'COMPLETED').length;

  // ------------------------------------------------------------------
  // Team, teams and roles
  // ------------------------------------------------------------------

  Future<void> addTeamMember(TeamMember m) => _save(LocalDb.teamMembers, CloudSync.teamMembers, m.toMap());

  /// Users are never deleted, only deactivated, so history keeps naming a real person.
  Future<void> setTeamMemberActive(TeamMember m, bool active) => addTeamMember(m.copyWith(isActive: active));

  Future<void> assignTeamMemberTeam(TeamMember m, int teamId) => addTeamMember(m.copyWith(teamId: teamId));

  Future<void> assignTeamMemberRole(TeamMember m, Role role) =>
      addTeamMember(m.copyWith(roleId: role.id, role: role.name));

  Future<void> saveTeam(Team team) => _save(LocalDb.teams, CloudSync.teams, team.toMap());

  Future<void> setTeamActive(Team team, bool active) => saveTeam(team.copyWith(isActive: active));

  /// Saves a role and pushes the change to everyone holding it, including the copy on their
  /// `admin` document that the security rules read.
  Future<void> saveRole(Role role) async {
    final id = await _save(LocalDb.roles, CloudSync.roles, role.toMap());
    final saved = role.copyWith(id: id);
    for (final member in teamMembers.where((m) => m.roleId == saved.id).toList()) {
      final renamed = member.copyWith(role: saved.name);
      await _db.upsert(LocalDb.teamMembers, renamed.toMap());
      CloudSync.write(CloudSync.teamMembers, renamed.toMap());
      AuthService.syncUserPermissions(member, saved);
    }
    await _reload(LocalDb.teamMembers);
  }

  /// A workshop always has the system Owner role, which can never be edited away.
  Future<void> ensureDefaultRoles() async {
    final existing = await _db.allRoles();
    if (existing.any((r) => r.isSystem)) return;
    await _save(
      LocalDb.roles,
      CloudSync.roles,
      Role(
        name: 'Owner',
        description: 'Full access to every module. Cannot be edited.',
        permissionsJson: PermissionSet.all().toJson(),
        isSystem: true,
      ).toMap(),
    );
  }

  /// Keeps exactly one owner row in step with the signed-in account. Runs after the cloud pull,
  /// so it never creates a second owner while the real one is still on its way down.
  Future<void> _reconcileOwnerTeamMember(String name, String phone) async {
    if (name.trim().isEmpty) return;
    final owners = (await _db.allTeamMembers()).where((m) => m.isOwner).toList();
    for (final extra in owners.skip(1)) {
      await _db.deleteById(LocalDb.teamMembers, extra.id);
      CloudSync.remove(CloudSync.teamMembers, extra.id);
    }
    final existing = owners.isEmpty ? null : owners.first;
    if (existing == null) {
      await addTeamMember(TeamMember(name: name, role: 'Owner', phone: phone, isOwner: true));
    } else if (existing.name != name || existing.phone != phone) {
      await addTeamMember(existing.copyWith(name: name, phone: phone));
    } else {
      await _reload(LocalDb.teamMembers);
    }
  }

  // ------------------------------------------------------------------
  // Cloud sync
  // ------------------------------------------------------------------

  /// Pulls this workshop's Firestore data into the local database. When the cloud is empty,
  /// local rows (offline edits, or data from before an upgrade) are uploaded instead.
  Future<void> syncWithCloud() async {
    if (isSyncing) return;
    isSyncing = true;
    _notify();
    try {
      // Rows left from a *different* account must not be shown as, or uploaded into, this one.
      // An empty marker means the rows came from this same device's previous app version (the
      // Kotlin build wiped the database on every sign-out), so they are adopted, not discarded.
      final marker = GarageSession.localDataGarageId;
      if (marker.isNotEmpty && marker != GarageSession.garageId) {
        await _db.clearAll();
      }
      GarageSession.localDataGarageId = GarageSession.garageId;

      final cloud = await CloudSync.pullAll();
      if (!cloud.isEmpty) {
        await _db.applySnapshot(cloud);
        lastSyncMessage = 'Restored ${cloud.total} records from cloud';
      } else {
        final local = await _db.snapshot();
        if (local.isEmpty) {
          lastSyncMessage = '';
        } else {
          CloudSync.pushAll(local);
          lastSyncMessage = 'Uploaded ${local.total} records to cloud';
        }
      }
      await loadAll();
      await _reconcileOwnerTeamMember(GarageSession.ownerName, GarageSession.ownerPhone);
      await ensureDefaultRoles();
      await Future.wait([ServiceMasterStore.refresh(), VehicleMasterStore.refresh()]);
    } catch (e) {
      debugPrint('Cloud sync failed: $e');
      lastSyncMessage = 'Sync failed: $e';
    } finally {
      isSyncing = false;
      _notify();
    }
  }

  /// Drops every local row. Called on sign out so the next account starts clean.
  Future<void> clearLocalData() async {
    await _db.clearAll();
    GarageSession.localDataGarageId = '';
    await loadAll();
  }

  // ------------------------------------------------------------------
  // Backup
  // ------------------------------------------------------------------

  String exportBackup() => const JsonEncoder.withIndent('    ').convert({
        'jobCards': jobCards.map((e) => e.toMap()).toList(),
        'cashItems': cashItems.map((e) => e.toMap()).toList(),
        'inventoryItems': inventory.map((e) => e.toMap()).toList(),
        'memberships': memberships.map((e) => e.toMap()).toList(),
      });

  /// Imports a backup as new rows (ids are reassigned so nothing existing is overwritten).
  Future<bool> importBackup(String json) async {
    try {
      final root = jsonDecode(json) as Map<String, dynamic>;
      Iterable<Map<String, Object?>> rows(String key) =>
          ((root[key] as List?) ?? const []).whereType<Map>().map((m) => {...m.cast<String, Object?>(), 'id': 0});
      for (final m in rows('jobCards')) {
        await _save(LocalDb.jobCards, CloudSync.jobCards, JobCard.fromMap(m).toMap());
      }
      for (final m in rows('cashItems')) {
        await _save(LocalDb.cashLedger, CloudSync.cashItems, CashItem.fromMap(m).toMap());
      }
      for (final m in rows('inventoryItems')) {
        await _save(LocalDb.inventory, CloudSync.inventoryItems, InventoryItem.fromMap(m).toMap());
      }
      for (final m in rows('memberships')) {
        await _save(LocalDb.memberships, CloudSync.memberships, ServiceMembership.fromMap(m).toMap());
      }
      return true;
    } catch (e) {
      debugPrint('Import backup failed: $e');
      return false;
    }
  }
}
