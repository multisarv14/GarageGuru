import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/auth_service.dart';
import '../data/session.dart';
import '../i18n/strings.dart';
import '../state/garage_store.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'widgets/common.dart';

/// Chooses between the login screen and the workshop.
///
/// Firebase keeps the session across restarts, so a returning owner skips the login form. Also
/// redraws the whole tree when the app language changes, without losing any open screen.
class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  bool _loggedIn = AuthService.isSignedIn;

  @override
  void initState() {
    super.initState();
    Strings.language.addListener(_onLanguage);
  }

  @override
  void dispose() {
    Strings.language.removeListener(_onLanguage);
    super.dispose();
  }

  void _onLanguage() {
    // Translated text is looked up during build, so every element is marked dirty once.
    void rebuild(Element el) {
      el.markNeedsBuild();
      el.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
    setState(() {});
  }

  Future<void> _logout() async {
    final store = context.read<GarageStore>();
    await AuthService.signOut();
    await store.clearLocalData();
    if (!mounted) return;
    setState(() => _loggedIn = false);
    showToast(context, 'Logged out of garage successfully');
  }

  @override
  Widget build(BuildContext context) {
    if (!_loggedIn) {
      return AuthScreen(onLoggedIn: () => setState(() => _loggedIn = true));
    }
    return HomeShell(key: ValueKey(GarageSession.uid), onLogout: _logout);
  }
}
