import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/auth_service.dart';
import '../../data/logo_store.dart';
import '../../data/models.dart';
import '../../data/permissions.dart';
import '../../data/session.dart';
import '../../data/settings.dart';
import '../../i18n/strings.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';
import '../widgets/language_dialog.dart';
import '../widgets/logo.dart';
import 'account_screen.dart';
import 'cashbook_screen.dart';
import 'customers_screen.dart';
import 'dashboard_screen.dart';
import 'invoice_screen.dart';
import 'jobs_screen.dart';
import 'new_job_screen.dart';
import 'reports_screen.dart';
import 'service_alerts_screen.dart';
import 'setup_wizard.dart';
import 'stock_screen.dart';
import 'team_screen.dart';

/// The first tab a user may actually open, so a role without Dashboard never lands on a refusal.
String defaultTabFor(SignedInUser user) {
  for (final m in AppModule.values) {
    if (m.tabKey != null && user.canView(m)) return m.tabKey!;
  }
  return 'account';
}

/// Navigation actions every tab can reach, so screens never need to know about each other.
class ShellActions {
  ShellActions({
    required this.goTab,
    required this.newJob,
    required this.openInvoice,
    required this.openTeam,
    required this.openAlerts,
    required this.logout,
  });

  /// Switches tab; a key may carry a filter after a colon, e.g. `jobs:Completed`.
  final void Function(String tab) goTab;
  final void Function([JobCard? prefill]) newJob;
  final void Function(JobCard job) openInvoice;
  final VoidCallback openTeam;
  final VoidCallback openAlerts;
  final Future<void> Function() logout;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.onLogout});

  final Future<void> Function() onLogout;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  String _tab = 'dashboard';
  String _search = '';
  final _searchController = TextEditingController();
  bool _profileLoaded = false;
  bool _wizardShown = false;

  late final ShellActions _actions = ShellActions(
    goTab: _goTab,
    newJob: _newJob,
    openInvoice: _openInvoice,
    openTeam: _openTeam,
    openAlerts: _openAlerts,
    logout: widget.onLogout,
  );

  String get _activeTab => _tab.split(':').first;
  String get _tabFilter => _tab.contains(':') ? _tab.substring(_tab.indexOf(':') + 1) : '';

  @override
  void initState() {
    super.initState();
    final store = context.read<GarageStore>();
    store.startNetworkMonitoring();
    store.addListener(_maybeShowWizard);
    GarageSession.signedInUser.addListener(_guardTab);
    _bootstrap();
  }

  @override
  void dispose() {
    context.read<GarageStore>().removeListener(_maybeShowWizard);
    GarageSession.signedInUser.removeListener(_guardTab);
    _searchController.dispose();
    super.dispose();
  }

  /// Rehydrates the Firebase session, then pulls this workshop's cloud data down.
  Future<void> _bootstrap() async {
    final store = context.read<GarageStore>();
    final ok = await AuthService.restoreSession();
    if (ok) GarageLogoStore.refreshFromCloud(GarageSession.logoUpdatedAt);
    if (!mounted) return;
    setState(() => _profileLoaded = true);
    _guardTab();
    await store.syncWithCloud();
  }

  /// A user whose role excludes the current tab is moved to one they may open.
  void _guardTab() {
    final user = GarageSession.currentUser;
    final module = AppModule.forTab(_activeTab);
    if (module != null && !user.canView(module) && mounted) {
      setState(() => _tab = defaultTabFor(user));
    }
  }

  /// First-run setup, held back until the cloud pull has finished so a returning owner on a new
  /// device is never asked to configure a workshop that is already configured.
  void _maybeShowWizard() {
    final store = context.read<GarageStore>();
    if (_wizardShown || !_profileLoaded || store.isSyncing) return;
    if (GarageSettings.current.setupCompleted || !GarageSession.currentUser.isOwner) return;
    _wizardShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const SetupWizard()));
      // Finishing hands the owner to Account Settings, where anything outstanding is visible.
      if (mounted) _goTab('account');
    });
  }

  void _goTab(String tab) {
    setState(() {
      if (tab.split(':').first != _activeTab) {
        _search = '';
        _searchController.clear();
      }
      _tab = tab;
    });
  }

  Future<void> _newJob([JobCard? prefill]) async {
    final user = GarageSession.currentUser;
    if (!user.can(AppModule.jobCards, PermissionAction.create)) {
      showToast(context, 'Your ${user.roleName} role cannot create job cards.');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => NewJobScreen(initialJob: prefill)));
  }

  void _openInvoice(JobCard job) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => InvoiceScreen(jobId: job.id, onPaidAndClosed: () => _goTab('jobs:Closed')),
    ));
  }

  void _openTeam() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeamScreen()));

  void _openAlerts() => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ServiceAlertsScreen(onCreateJob: (job) {
          Navigator.of(context).pop();
          _newJob(job);
        }),
      ));

  void _onStockTap() {
    final user = GarageSession.currentUser;
    if (!user.canView(AppModule.inventory)) {
      showToast(context, 'Your ${user.roleName} role does not have access to Stock.');
      return;
    }
    _goTab('system');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    return PopScope(
      canPop: _activeTab == 'dashboard',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTab('dashboard');
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          backgroundColor: AppColors.canvas,
          body: Column(children: [
            _TopBar(
              tab: _activeTab,
              searchController: _searchController,
              onSearch: (v) => setState(() => _search = v),
              pendingAlerts: store.pendingAlertCount,
              onAlerts: _openAlerts,
              onProfile: () => _goTab('account'),
              onLogo: () => _goTab('dashboard'),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              child: store.isOffline ? const _OfflineBanner() : const SizedBox(width: double.infinity),
            ),
            Expanded(child: _body(store)),
          ]),
          bottomNavigationBar: _BottomBar(
            tab: _activeTab,
            onTab: _goTab,
            onStock: _onStockTap,
            onCreate: () => _newJob(),
          ),
        ),
      ),
    );
  }

  Widget _body(GarageStore store) {
    final user = GarageSession.currentUser;
    final module = AppModule.forTab(_activeTab);
    if (module != null && !user.canView(module)) {
      return _ModuleAccessDenied(
        moduleLabel: module.label,
        roleName: user.roleName,
        onBack: () => _goTab(defaultTabFor(user)),
      );
    }
    final child = switch (_activeTab) {
      'jobs' => JobsScreen(
          key: ValueKey('jobs-$_tabFilter'),
          actions: _actions,
          search: _search,
          initialFilter: _tabFilter.isEmpty ? 'Open' : _tabFilter,
        ),
      'customers' => CustomersScreen(actions: _actions, search: _search),
      'reports' => ReportsScreen(actions: _actions),
      'cashbook' => CashbookScreen(actions: _actions, search: _search),
      'system' => StockScreen(actions: _actions, search: _search),
      'account' => AccountScreen(actions: _actions),
      _ => DashboardScreen(actions: _actions),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOut,
      child: KeyedSubtree(key: ValueKey(_activeTab), child: child),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.red,
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 16),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 16),
        const SizedBox(width: 8),
        Text(t('offline.banner'), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.tab,
    required this.searchController,
    required this.onSearch,
    required this.pendingAlerts,
    required this.onAlerts,
    required this.onProfile,
    required this.onLogo,
  });

  final String tab;
  final TextEditingController searchController;
  final ValueChanged<String> onSearch;
  final int pendingAlerts;
  final VoidCallback onAlerts;
  final VoidCallback onProfile;
  final VoidCallback onLogo;

  @override
  Widget build(BuildContext context) {
    final showSearch = tab != 'account' && tab != 'reports' && tab != 'dashboard';
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x0D0F172A), blurRadius: 12, offset: Offset(0, 3))],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 10),
          child: Column(children: [
            Row(children: [
              GestureDetector(onTap: onLogo, child: const GarageLogoMark(size: 40)),
              const SizedBox(width: 10),
              Expanded(
                child: ValueListenableBuilder<int>(
                  valueListenable: GarageSession.revision,
                  builder: (_, _, _) => ValueListenableBuilder<SignedInUser>(
                    valueListenable: GarageSession.signedInUser,
                    builder: (_, user, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        GarageSession.garageName.isEmpty ? 'Garage Guru' : GarageSession.garageName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.ink),
                      ),
                      Text('Workshop • ${user.roleName}',
                          style: const TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
              const LanguagePill(),
              const SizedBox(width: 2),
              IconButton(
                tooltip: 'Service alerts',
                onPressed: onAlerts,
                icon: Badge(
                  isLabelVisible: pendingAlerts > 0,
                  label: Text('$pendingAlerts'),
                  child: const Icon(Icons.notifications_none_rounded, color: AppColors.charcoal),
                ),
              ),
              GestureDetector(
                onTap: onProfile,
                child: ValueListenableBuilder<SignedInUser>(
                  valueListenable: GarageSession.signedInUser,
                  builder: (_, user, _) => InitialsAvatar(initials(user.name), size: 34),
                ),
              ),
            ]),
            if (showSearch) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 44,
                child: TextField(
                  controller: searchController,
                  onChanged: onSearch,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: searchPlaceholder(tab),
                    contentPadding: EdgeInsets.zero,
                    fillColor: AppColors.canvas,
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.faint),
                    suffixIcon: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: searchController,
                      builder: (_, v, _) => v.text.isEmpty
                          ? const SizedBox.shrink()
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                searchController.clear();
                                onSearch('');
                              },
                            ),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: const BorderSide(color: AppColors.indigo),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.tab, required this.onTab, required this.onStock, required this.onCreate});

  final String tab;
  final ValueChanged<String> onTab;
  final VoidCallback onStock;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, IconData activeIcon, String label, bool active, VoidCallback onTap) {
      final color = active ? AppColors.indigo : AppColors.faint;
      return Expanded(
        child: InkResponse(
          onTap: onTap,
          radius: 36,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: active ? AppColors.indigoSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(active ? activeIcon : icon, color: color, size: 23),
            ),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: active ? FontWeight.w800 : FontWeight.w600, color: color)),
          ]),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x140F172A), blurRadius: 18, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(children: [
            item(Icons.home_outlined, Icons.home_rounded, t('nav.home'), tab == 'dashboard', () => onTab('dashboard')),
            item(Icons.assignment_outlined, Icons.assignment_rounded, t('nav.jobs'), tab == 'jobs', () => onTab('jobs')),
            Expanded(
              child: Center(
                child: GestureDetector(
                  onTap: onCreate,
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      shape: BoxShape.circle,
                      boxShadow: const [BoxShadow(color: Color(0x664F46E5), blurRadius: 16, offset: Offset(0, 6))],
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
                  ),
                ),
              ),
            ),
            item(Icons.inventory_2_outlined, Icons.inventory_2_rounded, t('nav.stock'), tab == 'system', onStock),
            item(Icons.grid_view_outlined, Icons.grid_view_rounded, t('nav.more'), tab == 'account', () => onTab('account')),
          ]),
        ),
      ),
    );
  }
}

class _ModuleAccessDenied extends StatelessWidget {
  const _ModuleAccessDenied({required this.moduleLabel, required this.roleName, required this.onBack});

  final String moduleLabel;
  final String roleName;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: EmptyState(
        icon: Icons.lock_rounded,
        title: '$moduleLabel is not available',
        subtitle: 'Your $roleName role does not have access to this module. Ask your garage admin if you need it.',
        action: FilledButton(onPressed: onBack, child: const Text('Go back')),
      ),
    );
  }
}
