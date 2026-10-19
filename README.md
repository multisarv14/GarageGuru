# Garage Guru (Flutter)

Garage Guru is a workshop management app built with Flutter and Firebase. It replaces the earlier
Kotlin / Jetpack Compose app, which has been removed from this repo. It uses the same Firebase
project (`multisarv-mobileapps`) and the same Android application id (`com.multisarv.garageguru`),
so it installs as an upgrade over the old Kotlin build.

## What carries over on upgrade

- **Login session**: same application id, so the Firebase Auth session survives the update.
- **Local data**: the app opens the same SQLite file the Kotlin app's Room database used
  (`garage_guru_db`, schema v9). It uses the same tables and columns, so offline job cards, stock
  and cash entries are still there.
- **Cloud data**: the Firestore collections, document ids (`{garageId}_{id}`) and field names are
  unchanged, so both builds can run side by side against the same garage.

## Layout

```
lib/                 Flutter app code
  core/      theme, money/date formatting
  data/      models, local DB, Firestore sync, auth, settings, catalogue, invoice + PDF
  i18n/      English / Hindi / Marathi strings
  state/     GarageStore (provider) — every screen reads and writes through it
  ui/        app root, shell, screens and shared widgets
android/, ios/       platform projects
assets/              fonts and branding (launcher icon source + generator script)
test/                unit tests
functions/           Firebase Cloud Functions (deploy with `firebase deploy --only functions`)
firestore.rules, firestore.indexes.json, firebase.json   Firestore configuration
FIRESTORE_SCHEMA.md  Firestore collections and fields
```

## Run

```sh
flutter pub get
flutter run
flutter test
```

## Release signing (Android)

`android/app/build.gradle.kts` reads `keystore.properties` from the **repository root**, the same
file the old Kotlin app used. It needs `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. The
environment variables `KEYSTORE_PATH`, `STORE_PASSWORD`, `KEY_ALIAS` and `KEY_PASSWORD`
take priority over the file.

> **Use the same keystore as the Kotlin release.** Play Store only accepts an update signed with the
> original key. Without a keystore, the release build falls back to debug signing. That build is
> fine for testing but cannot be uploaded.

```sh
flutter build appbundle --release
```

## iOS

The Firebase options for iOS are not generated yet. `lib/firebase_options.dart` throws on iOS until
you run:

```sh
dart pub global activate flutterfire_cli
flutterfire configure --project=multisarv-mobileapps
```

That command adds `ios/Runner/GoogleService-Info.plist` and fills in the iOS options. The bundle id
is already `com.multisarv.garageguru`. Set a development team in Xcode before building.
