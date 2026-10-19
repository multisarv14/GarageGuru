import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase configuration for the `multisarv-mobileapps` project.
///
/// The Android values are the ones in `android/app/google-services.json` — the same Firebase
/// Android app the Kotlin build used, so existing accounts and data carry straight over.
///
/// iOS has not been registered in the Firebase console yet. To ship on iOS, add an iOS app for
/// bundle id `com.multisarv.garageguru`, then run `flutterfire configure` (or drop the downloaded
/// `GoogleService-Info.plist` into `ios/Runner`) and fill in [ios] below.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) throw UnsupportedError('Garage Guru is not configured for web.');
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS => ios,
      _ => throw UnsupportedError('Garage Guru is configured for Android and iOS only.'),
    };
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCjodhNA-w07k72T_tpyMZ8YT99veKOngg',
    appId: '1:1085525087237:android:50c035bcffd8254459786c',
    messagingSenderId: '1085525087237',
    projectId: 'multisarv-mobileapps',
    storageBucket: 'multisarv-mobileapps.firebasestorage.app',
  );

  static FirebaseOptions get ios => throw UnsupportedError(
        'iOS is not registered in Firebase yet. Run `flutterfire configure` to add it.',
      );
}
