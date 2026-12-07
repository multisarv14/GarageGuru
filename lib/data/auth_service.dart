import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'catalogue.dart';
import 'logo_store.dart';
import 'models.dart';
import 'permissions.dart';
import 'session.dart';
import 'settings.dart';

/// What an attempted sign-up collides with, if anything.
class RegistrationConflict {
  final bool phoneTaken;
  final bool emailTaken;

  const RegistrationConflict(this.phoneTaken, this.emailTaken);

  bool get hasConflict => phoneTaken || emailTaken;

  String get message {
    if (phoneTaken && emailTaken) return 'This mobile number and email address are already registered.';
    if (phoneTaken) return 'This mobile number is already registered.';
    if (emailTaken) return 'This email address is already registered.';
    return '';
  }
}

/// Where a mobile number is already in use, and whether that user can still log in.
class UserConflict {
  final String garageName;
  final bool active;

  const UserConflict(this.garageName, this.active);
}

/// The outcome of an auth call: success flag plus the message to show.
class AuthResult {
  final bool ok;
  final String message;

  const AuthResult(this.ok, [this.message = '']);
}

enum Registration { registered, notRegistered, unknown }

/// Firebase Auth plus the workshop documents that hang off an account.
///
/// Workshops sign in with email/password against a synthetic `user_<digits>@garageguru.local`
/// identity derived from the mobile number, exactly as the Kotlin app did, so every existing
/// account keeps working unchanged.
class AuthService {
  AuthService._();

  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static FirebaseFunctions get _functions => FirebaseFunctions.instance;

  /// The app operator account (`GarageSettings.appAdminEmail`) — only it may publish master data.
  static bool get isOperator => _auth.currentUser?.email?.toLowerCase() == GarageSettings.appAdminEmail;

  static const _registry = 'registry';
  static const _legacyOwnerPermissions = [
    'jobCards',
    'cashItems',
    'inventoryItems',
    'memberships',
    'customers',
    'serviceAlerts',
  ];

  /// Anything containing '@' is used verbatim (console-provisioned accounts); everything else is
  /// mapped onto the synthetic phone identity.
  static String identityToEmail(String identity) {
    final trimmed = identity.trim();
    if (trimmed.contains('@')) return trimmed;
    return 'user_${_digits(trimmed)}@garageguru.local';
  }

  static String _digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

  static String _sha256(String value) => sha256.convert(utf8.encode(value)).toString();

  static String _phoneHash(String phone) => _sha256('phone:${_digits(phone)}');
  static String _emailHash(String email) => _sha256('email:${email.trim().toLowerCase()}');

  /// Users live under their own hash prefix so they never collide with garage registrations.
  static String _userPhoneHash(String phone) => _sha256('user:${_digits(phone)}');

  static bool get isSignedIn => _auth.currentUser != null;

  static String _friendlyAuthError(Object e, String fallback) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
        case 'invalid-email':
          return 'Incorrect mobile number or password.';
        case 'user-disabled':
          return 'This account has been deactivated. Contact your garage admin.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a moment and try again.';
        case 'network-request-failed':
          return 'No internet connection. Check your network and try again.';
        case 'weak-password':
          return 'Password must be at least 6 characters.';
      }
      return e.message ?? fallback;
    }
    if (e is FirebaseException) return e.message ?? fallback;
    return fallback;
  }

  // ------------------------------------------------------------------
  // Duplicate registration guard
  // ------------------------------------------------------------------

  /// Looks up both identifiers before anything is created. A lookup failure returns "no
  /// conflict": Firebase still refuses a duplicate number at account creation.
  static Future<RegistrationConflict> checkExistingRegistration(String phone, String contactEmail) async {
    final digits = _digits(phone);
    if (digits.isEmpty) return const RegistrationConflict(false, false);

    bool phoneTaken;
    try {
      final result = await _functions.httpsCallable('isPhoneRegistered').call({'phone': digits});
      phoneTaken = result.data is Map && result.data['registered'] == true;
    } catch (_) {
      try {
        phoneTaken = (await _db.collection(_registry).doc(_phoneHash(phone)).get()).exists;
      } catch (_) {
        return const RegistrationConflict(false, false);
      }
    }

    if (contactEmail.trim().isEmpty) return RegistrationConflict(phoneTaken, false);
    try {
      final snap =
          await _db.collection(_registry).where('emailHash', isEqualTo: _emailHash(contactEmail)).limit(1).get();
      return RegistrationConflict(phoneTaken, snap.docs.isNotEmpty);
    } catch (e) {
      debugPrint('Email registry lookup failed: $e');
      return RegistrationConflict(phoneTaken, false);
    }
  }

  static void _recordRegistration(String phone, String contactEmail, String garageId, String uid) {
    _db.collection(_registry).doc(_phoneHash(phone)).set({
      'phoneHash': _phoneHash(phone),
      'emailHash': contactEmail.trim().isEmpty ? '' : _emailHash(contactEmail),
      'garageId': garageId,
      'uid': uid,
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)).catchError((Object e) => debugPrint('Could not record registration: $e'));
  }

  // ------------------------------------------------------------------
  // Sign up / sign in / restore
  // ------------------------------------------------------------------

  static Future<AuthResult> signUp({
    required String garageName,
    required String ownerName,
    required String phone,
    required String password,
    String city = '',
    String contactEmail = '',
  }) async {
    // Nothing is created until both identifiers are known to be free.
    final conflict = await checkExistingRegistration(phone, contactEmail);
    if (conflict.hasConflict) return AuthResult(false, conflict.message);

    final email = identityToEmail(phone);
    UserCredential cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      // The login identity is derived from the number, so "email already in use" means the number.
      if (e.code == 'email-already-in-use') return const AuthResult(false, 'This mobile number is already registered.');
      return AuthResult(false, _friendlyAuthError(e, 'Sign up failed'));
    } catch (e) {
      return AuthResult(false, _friendlyAuthError(e, 'Sign up failed'));
    }

    final uid = cred.user?.uid;
    if (uid == null) return const AuthResult(false, 'Signup succeeded but user UID missing');
    final garageId = GarageSession.garageIdFor(uid);

    final batch = _db.batch();
    batch.set(_db.collection('garages').doc(garageId), {
      'id': garageId,
      'name': garageName,
      'ownerUid': uid,
      'ownerName': ownerName,
      'ownerEmail': email,
      'contactEmail': contactEmail,
      'appAdminEmail': GarageSettings.appAdminEmail,
      'phone': phone,
      'address': city,
      'city': city,
      'state': '',
      'country': 'India',
      'gstNumber': '',
      'gstApplicable': true,
      'cgstPercent': 9,
      'sgstPercent': 9,
      'currency': 'INR',
      'currencySymbol': '₹',
      'taxRatePercent': 18,
      'invoicePrefix': GarageSettings.garageCodeFor(garageName),
      'invoiceStartNumber': 1001,
      'stockValidationEnabled': true,
      'showVehicleOnInvoice': true,
      'setupCompleted': false,
      'timezone': 'Asia/Kolkata',
      'workingHours': '09:00 - 20:00',
      'active': true,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    batch.set(_db.collection('admin').doc(uid), {
      'uid': uid,
      'name': ownerName,
      'email': email,
      'contactEmail': contactEmail,
      'appAdminEmail': GarageSettings.appAdminEmail,
      'phone': phone,
      'garageId': garageId,
      'role': 'Owner',
      'permissions': _legacyOwnerPermissions,
      'active': true,
      'createdAt': FieldValue.serverTimestamp(),
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    void openLocalSession() {
      GarageSession.update(
        uid: uid,
        garageId: garageId,
        garageName: garageName,
        ownerName: ownerName,
        ownerPhone: phone,
        ownerEmail: email,
        ownerContactEmail: contactEmail,
      );
      GarageSession.updateSignedInUser(SignedInUser(name: ownerName));
      // A fresh workshop is walked through the setup wizard on first entry; the invoice prefix
      // starts from the garage initials.
      GarageSettings.update(
        address: city,
        invoicePrefix: GarageSettings.garageCodeFor(garageName),
        invoiceStartNumber: 1001,
        setupCompleted: false,
        syncToCloud: false,
      );
    }

    try {
      await batch.commit();
      openLocalSession();
      // The Client ID serial comes from a shared counter, issued once the garage doc exists.
      GarageSettings.ensureClientId(garageName);
      _recordRegistration(phone, contactEmail, garageId, uid);
      return const AuthResult(true, 'Signed up and registered garage');
    } catch (e) {
      // The auth account exists, so keep the user moving with a local session.
      openLocalSession();
      return AuthResult(false, 'Signed up but failed to register garage: $e');
    }
  }

  /// Signs in and loads the workshop profile. The message, when set, is a non-fatal warning.
  static Future<AuthResult> signIn(String phone, String password) async {
    final email = identityToEmail(phone);
    UserCredential cred;
    try {
      cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
    } catch (e) {
      return AuthResult(false, _friendlyAuthError(e, 'Sign in failed'));
    }
    final uid = cred.user?.uid;
    if (uid == null) return const AuthResult(false, 'Sign in succeeded but UID missing');
    final warning = await _loadProfile(uid, fallbackPhone: phone, fallbackEmail: email);
    _db
        .collection('admin')
        .doc(uid)
        .set({'lastLoginAt': FieldValue.serverTimestamp()}, SetOptions(merge: true))
        .catchError((Object _) {});
    return AuthResult(true, warning ?? '');
  }

  /// Re-hydrates the workshop identity for an already-authenticated user on cold start.
  static Future<bool> restoreSession() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await _loadProfile(user.uid, fallbackPhone: GarageSession.ownerPhone, fallbackEmail: user.email ?? '');
    return true;
  }

  /// Reads admin/{uid} then garages/{garageId}, self-healing the admin doc when it is absent.
  /// Returns a warning when part of the profile could not be fetched.
  static Future<String?> _loadProfile(String uid, {required String fallbackPhone, required String fallbackEmail}) async {
    DocumentSnapshot<Map<String, dynamic>> adminSnap;
    try {
      adminSnap = await _db.collection('admin').doc(uid).get();
    } catch (e) {
      GarageSession.update(
        uid: uid,
        garageId: GarageSession.garageIdFor(uid),
        ownerPhone: fallbackPhone,
        ownerEmail: fallbackEmail,
      );
      return 'Signed in but failed to fetch profile: $e';
    }

    String garageId;
    String ownerName;
    String ownerPhone;
    String ownerEmail;
    var contactEmail = '';
    String? nonBlank(Object? v) => (v is String && v.trim().isNotEmpty) ? v : null;

    final admin = adminSnap.data();
    if (adminSnap.exists && admin != null) {
      garageId = nonBlank(admin['garageId']) ?? GarageSession.garageIdFor(uid);
      ownerName = nonBlank(admin['name']) ?? 'Owner';
      ownerPhone = nonBlank(admin['phone']) ?? fallbackPhone;
      ownerEmail = nonBlank(admin['email']) ?? fallbackEmail;
      contactEmail = (admin['contactEmail'] as String?) ?? '';

      // An owner keeps full access; a team member gets exactly what their role grants, read from
      // the same document the security rules enforce against.
      final role = nonBlank(admin['role']) ?? 'Owner';
      final isOwnerAccount = role.toLowerCase() == 'owner' || admin['ownerUid'] == uid;
      final tokens = (admin['permissions'] is List) ? (admin['permissions'] as List).whereType<String>() : <String>[];
      GarageSession.updateSignedInUser(SignedInUser(
        name: ownerName,
        roleName: role,
        isOwner: isOwnerAccount,
        isActive: admin['active'] is bool ? admin['active'] as bool : true,
        permissions: PermissionSet.fromTokens(tokens),
      ));
    } else {
      garageId = GarageSession.garageIdFor(uid);
      ownerName = 'Owner';
      ownerPhone = fallbackPhone;
      ownerEmail = fallbackEmail;
      _db.collection('admin').doc(uid).set({
        'uid': uid,
        'clientId': GarageSettings.current.clientId,
        'name': ownerName,
        'email': ownerEmail,
        'appAdminEmail': GarageSettings.appAdminEmail,
        'phone': ownerPhone,
        'garageId': garageId,
        'role': 'Owner',
        'permissions': _legacyOwnerPermissions,
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLoginAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).catchError((Object _) {});
    }

    DocumentSnapshot<Map<String, dynamic>> garageSnap;
    try {
      garageSnap = await _db.collection('garages').doc(garageId).get();
    } catch (e) {
      GarageSession.update(
        uid: uid,
        garageId: garageId,
        ownerName: ownerName,
        ownerPhone: ownerPhone,
        ownerEmail: ownerEmail,
      );
      return 'Signed in but failed to fetch garage data: $e';
    }

    final garage = garageSnap.data() ?? const <String, dynamic>{};
    final garageName = nonBlank(garage['name']) ?? 'Garage Guru';
    final stamp = garage['logoUpdatedAt'];
    GarageSession.logoUpdatedAt = stamp is num ? stamp.toInt() : 0;

    // The session must point at this garage before anything below writes to it.
    GarageSession.update(
      uid: uid,
      garageId: garageId,
      garageName: garageName,
      ownerName: ownerName,
      ownerPhone: ownerPhone,
      ownerEmail: ownerEmail,
      ownerContactEmail: contactEmail.isNotEmpty ? contactEmail : ((garage['contactEmail'] as String?) ?? ''),
    );

    // Billing and stock preferences travel with the workshop.
    GarageSettings.applyFromCloud(garage);
    // A workshop that registered before Client IDs existed picks one up here.
    GarageSettings.ensureClientId(garageName);

    if (!garageSnap.exists) {
      _db.collection('garages').doc(garageId).set({
        'id': garageId,
        'clientId': GarageSettings.current.clientId,
        'name': garageName,
        'ownerUid': uid,
        'ownerName': ownerName,
        'ownerEmail': ownerEmail,
        'appAdminEmail': GarageSettings.appAdminEmail,
        'phone': ownerPhone,
        'currency': 'INR',
        'currencySymbol': '₹',
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).catchError((Object _) {});
    }
    return null;
  }

  /// Renames the workshop everywhere it is shown: the session, the garage doc and the invoices.
  static Future<void> renameGarage(String name) async {
    GarageSession.update(garageName: name);
    if (!GarageSession.isReady) return;
    await _db.collection('garages').doc(GarageSession.garageId).set({
      'name': name,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> signOut() async {
    await _auth.signOut();
    GarageSession.clear();
    GarageSettings.clear();
    GarageLogoStore.clear();
    ServiceMasterStore.clear();
    VehicleMasterStore.clear();
  }

  // ------------------------------------------------------------------
  // Forgot password — mobile number + OTP
  // ------------------------------------------------------------------

  /// Confirms the number belongs to a registered workshop before any SMS is sent. Only the Cloud
  /// Function can deny; the registry can confirm but its silence proves nothing.
  static Future<Registration> isRegistered(String phone) async {
    final digits = _digits(phone);
    if (digits.length < 10) return Registration.notRegistered;
    try {
      final result = await _functions.httpsCallable('isPhoneRegistered').call({'phone': digits});
      return (result.data is Map && result.data['registered'] == true)
          ? Registration.registered
          : Registration.notRegistered;
    } catch (e) {
      debugPrint('Registration lookup failed; falling back to the registry: $e');
      try {
        final snap = await _db.collection(_registry).doc(_phoneHash(phone)).get();
        return snap.exists ? Registration.registered : Registration.unknown;
      } catch (_) {
        return Registration.unknown;
      }
    }
  }

  /// Emails a password-reset link to the garage's registered email, through Multisarv core.
  ///
  /// Login identities are synthetic `@garageguru.local` addresses Firebase cannot mail, so core
  /// looks the account up by number, generates the reset link and sends it to `contactEmail`.
  /// Core is a separate Firebase project, so its callable is reached over plain HTTPS.
  static Future<AuthResult> sendResetEmail(String phone) async {
    final digits = _digits(phone);
    if (digits.length < 10) return const AuthResult(false, 'Enter a valid 10-digit mobile number.');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.postUrl(Uri.parse(_coreResetUrl));
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({'data': {'phone': digits}}));
      final response = await request.close().timeout(const Duration(seconds: 30));
      final body = jsonDecode(await response.transform(utf8.decoder).join());
      final result = body is Map ? body['result'] : null;
      if (result is Map) return AuthResult(true, 'Reset link sent to ${result['email']}. Open it to set a new password.');
      final key = (body is Map && body['error'] is Map ? body['error']['message'] : '').toString().split('.').last;
      return AuthResult(false, switch (key) {
        'notRegistered' => 'No garage is registered against this mobile number.',
        'noEmail' => 'No email address is saved for this garage. Reset with an SMS OTP instead.',
        'disabled' => 'This account has been deactivated. Contact your garage admin.',
        'tooSoon' => 'A link was just sent. Please wait a minute before trying again.',
        _ => 'Could not send the reset email. Please try again.',
      });
    } on SocketException {
      return const AuthResult(false, 'No internet connection. Check your network and try again.');
    } catch (e) {
      debugPrint('Reset email failed: $e');
      return const AuthResult(false, 'Could not send the reset email. Please try again.');
    } finally {
      client.close();
    }
  }

  static const _coreResetUrl = 'https://asia-south1-multisarv-core.cloudfunctions.net/garageguruResetLink';

  // ------------------------------------------------------------------
  // Team users
  // ------------------------------------------------------------------

  /// Checks whether a mobile number already belongs to a user anywhere in the system.
  static Future<UserConflict?> findExistingUser(String phone) async {
    if (_digits(phone).length < 10) return null;
    try {
      final snap = await _db.collection(_registry).doc(_userPhoneHash(phone)).get();
      if (!snap.exists) return null;
      final d = snap.data() ?? const {};
      final name = (d['garageName'] as String?)?.trim() ?? '';
      return UserConflict(name.isEmpty ? 'another garage' : name, d['active'] is bool ? d['active'] as bool : true);
    } catch (e) {
      // Fail open on the lookup, closed on creation: the Cloud Function checks again.
      return null;
    }
  }

  /// Creates a login for a team member through a Cloud Function, so the admin is not signed out.
  static Future<(bool, String, String)> createTeamUser({
    required String name,
    required String phone,
    required String password,
    required int roleId,
    required String roleName,
    required int teamId,
    required List<String> permissionTokens,
  }) async {
    try {
      final result = await _functions.httpsCallable('createTeamUser').call({
        'name': name,
        'phone': _digits(phone),
        'password': password,
        'roleId': roleId,
        'roleName': roleName,
        'teamId': teamId,
        'permissions': permissionTokens,
        'garageId': GarageSession.garageId,
        'garageName': GarageSession.garageName,
        'phoneHash': _userPhoneHash(phone),
      });
      final uid = (result.data is Map ? result.data['uid'] : null) as String? ?? '';
      return (true, uid, 'User created');
    } on FirebaseFunctionsException catch (e) {
      return (false, '', e.message ?? 'Could not create the user.');
    } catch (e) {
      return (false, '', 'Could not create the user.');
    }
  }

  /// Pushes a user's permissions onto their `admin` document, which the security rules read.
  static void syncUserPermissions(TeamMember member, Role role) {
    if (member.authUid.isEmpty) return;
    _db.collection('admin').doc(member.authUid).set({
      'roleId': role.id,
      'role': role.name,
      'permissions': PermissionSet.fromJson(role.permissionsJson).toTokens(),
      'active': member.isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)).catchError((Object e) => debugPrint('Could not sync permissions: $e'));
  }

  /// Enables or disables a team member's login, server side.
  static Future<(bool, String)> setTeamUserActive(TeamMember member, bool active) async {
    if (member.authUid.isEmpty) return (true, '');
    try {
      await _functions.httpsCallable('setTeamUserActive').call({
        'uid': member.authUid,
        'active': active,
        'phoneHash': _userPhoneHash(member.phone),
      });
      return (true, '');
    } on FirebaseFunctionsException catch (e) {
      return (false, e.message ?? "Could not change the user's status.");
    } catch (_) {
      return (false, "Could not change the user's status.");
    }
  }
}

/// OTP-based password reset: confirm the number, send and check an SMS code, then set the new
/// password through the `resetPasswordAfterOtp` Cloud Function.
///
/// Verifying an OTP signs the caller in as a separate phone-identity user, so the function uses
/// the Admin SDK to set the password on the account the number actually belongs to. The temporary
/// phone sign-in is always signed out again.
class PasswordReset {
  static const otpTimeoutSeconds = 60;

  String? _verificationId;
  int? _resendToken;

  void reset() {
    _verificationId = null;
    _resendToken = null;
  }

  /// Sends the OTP. [onVerified] fires when Android auto-retrieves the code.
  Future<void> sendOtp(
    String phone, {
    required VoidCallback onCodeSent,
    required void Function(PhoneAuthCredential) onVerified,
    required void Function(String) onError,
  }) async {
    final trimmed = phone.trim();
    final e164 = trimmed.startsWith('+') ? trimmed : '+91${AuthService._digits(trimmed)}';
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: e164,
      timeout: const Duration(seconds: otpTimeoutSeconds),
      forceResendingToken: _resendToken,
      verificationCompleted: onVerified,
      verificationFailed: (e) {
        onError(switch (e.code) {
          'invalid-phone-number' => 'That mobile number is not valid.',
          'too-many-requests' => 'Too many attempts from this device. Try again later.',
          _ => e.message ?? 'Could not send the OTP.',
        });
      },
      codeSent: (id, token) {
        _verificationId = id;
        _resendToken = token;
        onCodeSent();
      },
      codeAutoRetrievalTimeout: (id) => _verificationId = id,
    );
  }

  Future<AuthResult> completeReset(String code, String newPassword) async {
    if (newPassword.length < 6) return const AuthResult(false, 'Password must be at least 6 characters.');
    final id = _verificationId;
    if (id == null) return const AuthResult(false, 'Request a new OTP first.');
    if (code.length < 6) return const AuthResult(false, 'Enter the 6-digit OTP.');
    return finishWithCredential(PhoneAuthProvider.credential(verificationId: id, smsCode: code), newPassword);
  }

  Future<AuthResult> finishWithCredential(PhoneAuthCredential credential, String newPassword) async {
    final auth = FirebaseAuth.instance;
    try {
      await auth.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      return AuthResult(
        false,
        e.code == 'invalid-verification-code'
            ? 'That OTP is incorrect. Check the code and try again.'
            : 'That OTP has expired or is incorrect. Request a new one.',
      );
    } catch (_) {
      return const AuthResult(false, 'That OTP has expired or is incorrect. Request a new one.');
    }
    try {
      await FirebaseFunctions.instance.httpsCallable('resetPasswordAfterOtp').call({'newPassword': newPassword});
      await auth.signOut();
      reset();
      return const AuthResult(true, 'Password updated. Log in with your new password.');
    } on FirebaseFunctionsException catch (e) {
      await auth.signOut();
      return AuthResult(false, e.message ?? 'Could not update the password. Please try again.');
    } catch (_) {
      await auth.signOut();
      return const AuthResult(false, 'Could not update the password. Please try again.');
    }
  }
}
