import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'permissions.dart';

/// Who is signed in and what they may do.
///
/// A workshop has many logins: the owner's and one per team member. What each may see comes
/// from their assigned role, so this is read by the navigation bar, the tab router and every
/// screen that offers a destructive action.
@immutable
class SignedInUser {
  final String name;
  final String roleName;
  final bool isOwner;
  final bool isActive;
  final PermissionSet permissions;

  SignedInUser({
    this.name = 'Owner',
    this.roleName = 'Owner',
    this.isOwner = true,
    this.isActive = true,
    PermissionSet? permissions,
  }) : permissions = permissions ?? PermissionSet.all();

  /// The owner is never locked out of their own garage, whatever a role says.
  bool can(AppModule module, PermissionAction action) => isOwner || permissions.can(module, action);

  bool canView(AppModule module) => isOwner || permissions.canView(module);
}

/// Holds the signed-in workshop identity for the lifetime of the process.
///
/// Every Firestore document the app writes is tagged with [garageId], so this has to be readable
/// synchronously from anywhere. It is mirrored into SharedPreferences so a cold start already
/// knows which workshop it belongs to before the network comes back.
class GarageSession {
  GarageSession._();

  static const _p = 'session.';
  static SharedPreferences? _prefs;

  static String uid = '';
  static String garageId = '';
  static String garageName = 'Garage Guru';
  static String ownerName = 'Owner';
  static String ownerPhone = '';

  /// Synthetic login identity (`user_<digits>@garageguru.local`) — never shown to the user.
  static String ownerEmail = '';

  /// The real address the owner gave at registration. This is what the profile screen shows.
  static String ownerContactEmail = '';

  /// `logoUpdatedAt` marker from the garage profile; 0 means this garage has no logo.
  static int logoUpdatedAt = 0;

  static final ValueNotifier<SignedInUser> signedInUser = ValueNotifier(SignedInUser());

  /// Bumped on every identity change so screens showing the garage name redraw.
  static final ValueNotifier<int> revision = ValueNotifier(0);

  static SignedInUser get currentUser => signedInUser.value;

  static bool get isReady => uid.isNotEmpty && garageId.isNotEmpty;

  static Future<void> init() async {
    if (_prefs != null) return;
    final p = await SharedPreferences.getInstance();
    _prefs = p;
    uid = p.getString('${_p}uid') ?? '';
    garageId = p.getString('${_p}garageId') ?? '';
    garageName = p.getString('${_p}garageName') ?? 'Garage Guru';
    ownerName = p.getString('${_p}ownerName') ?? 'Owner';
    ownerPhone = p.getString('${_p}ownerPhone') ?? '';
    ownerEmail = p.getString('${_p}ownerEmail') ?? '';
    ownerContactEmail = p.getString('${_p}contactEmail') ?? '';
  }

  static void update({
    String? uid,
    String? garageId,
    String? garageName,
    String? ownerName,
    String? ownerPhone,
    String? ownerEmail,
    String? ownerContactEmail,
  }) {
    GarageSession.uid = uid ?? GarageSession.uid;
    GarageSession.garageId = garageId ?? GarageSession.garageId;
    GarageSession.garageName = garageName ?? GarageSession.garageName;
    GarageSession.ownerName = ownerName ?? GarageSession.ownerName;
    GarageSession.ownerPhone = ownerPhone ?? GarageSession.ownerPhone;
    GarageSession.ownerEmail = ownerEmail ?? GarageSession.ownerEmail;
    GarageSession.ownerContactEmail = ownerContactEmail ?? GarageSession.ownerContactEmail;
    final p = _prefs;
    if (p != null) {
      p.setString('${_p}uid', GarageSession.uid);
      p.setString('${_p}garageId', GarageSession.garageId);
      p.setString('${_p}garageName', GarageSession.garageName);
      p.setString('${_p}ownerName', GarageSession.ownerName);
      p.setString('${_p}ownerPhone', GarageSession.ownerPhone);
      p.setString('${_p}ownerEmail', GarageSession.ownerEmail);
      p.setString('${_p}contactEmail', GarageSession.ownerContactEmail);
    }
    revision.value++;
  }

  static void updateSignedInUser(SignedInUser user) => signedInUser.value = user;

  static void clear() {
    uid = '';
    garageId = '';
    logoUpdatedAt = 0;
    signedInUser.value = SignedInUser();
    garageName = 'Garage Guru';
    ownerName = 'Owner';
    ownerPhone = '';
    ownerEmail = '';
    ownerContactEmail = '';
    final p = _prefs;
    if (p != null) {
      for (final k in p.getKeys().where((k) => k.startsWith(_p)).toList()) {
        // The chosen language belongs to the device, not to the account that signed out.
        if (k == '${_p}appLanguage') continue;
        p.remove(k);
      }
    }
    revision.value++;
  }

  /// Deterministic workspace id for a brand new owner account.
  static String garageIdFor(String uid) => 'garage_$uid';

  /// Chosen UI language (en / hi / mr). Survives restarts so the app opens in it.
  static String get appLanguage => _prefs?.getString('${_p}appLanguage') ?? 'en';
  static set appLanguage(String value) => _prefs?.setString('${_p}appLanguage', value);

  /// The garage whose data the local database currently holds. When this stops matching
  /// [garageId] the local tables belong to somebody else and are wiped before syncing.
  static String get localDataGarageId => _prefs?.getString('${_p}localDataGarageId') ?? '';
  static set localDataGarageId(String value) => _prefs?.setString('${_p}localDataGarageId', value);
}
