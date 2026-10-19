import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'data/local_db.dart';
import 'data/session.dart';
import 'data/settings.dart';
import 'firebase_options.dart';
import 'i18n/strings.dart';
import 'state/garage_store.dart';
import 'ui/app_root.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Anything that escapes a handler is logged instead of taking the app down silently.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('Unhandled Flutter error: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Unhandled async error: $error\n$stack');
    return true;
  };

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Firestore keeps its own offline cache and write queue; unlimited so a busy workshop's history
  // is never evicted while the network is down.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  await GarageSession.init();
  await GarageSettings.init();
  Strings.language.value = GarageSession.appLanguage;

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  final store = GarageStore(LocalDb());
  unawaited(store.loadAll());

  runApp(ChangeNotifierProvider.value(value: store, child: const GarageGuruApp()));
}

class GarageGuruApp extends StatelessWidget {
  const GarageGuruApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Garage Guru',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      // Keep text readable on small phones without letting huge system font sizes break layouts.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final scale = mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.25);
        return MediaQuery(data: mq.copyWith(textScaler: scale), child: child!);
      },
      home: const AppRoot(),
    );
  }
}
