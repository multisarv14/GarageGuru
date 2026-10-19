import 'dart:convert';

/// A part of the app a role can be granted access to.
///
/// [tabKey] ties a module to the tab router, which is what lets a permission check gate
/// navigation itself rather than only hiding a menu entry.
enum AppModule {
  dashboard('dashboard', 'Dashboard', 'dashboard'),
  jobCards('jobCards', 'Job Cards', 'jobs', supportsApprove: true),
  customers('customers', 'Customers', 'customers'),
  inventory('inventory', 'Inventory / Stock', 'system'),
  cashbook('cashbook', 'Cashbook', 'cashbook', supportsApprove: true),
  reports('reports', 'Reports', 'reports'),
  team('team', 'Team & Roles', null),
  settings('settings', 'Garage Settings', null);

  const AppModule(this.key, this.label, this.tabKey, {this.supportsApprove = false});

  final String key;
  final String label;
  final String? tabKey;
  final bool supportsApprove;

  static AppModule? from(String? key) {
    if (key == null) return null;
    for (final m in values) {
      if (m.key.toLowerCase() == key.toLowerCase()) return m;
    }
    return null;
  }

  /// The module that owns a tab, so the router can ask "may this user open this?".
  static AppModule? forTab(String tab) {
    for (final m in values) {
      if (m.tabKey == tab) return m;
    }
    return null;
  }
}

/// What a role may do inside a module.
enum PermissionAction {
  view('view', 'View'),
  create('create', 'Add / Create'),
  edit('edit', 'Edit / Update'),
  delete('delete', 'Delete'),
  export('export', 'Export / Download'),
  approve('approve', 'Approve');

  const PermissionAction(this.key, this.label);

  final String key;
  final String label;

  static PermissionAction? from(String? key) {
    if (key == null) return null;
    for (final a in values) {
      if (a.key.toLowerCase() == key.trim().toLowerCase()) return a;
    }
    return null;
  }

  /// Approve only appears where it means something.
  static List<PermissionAction> availableFor(AppModule module) =>
      values.where((a) => a != approve || module.supportsApprove).toList();
}

/// What one role is allowed to do, as module → actions.
///
/// The same value answers the menu, the tab router and the permission list written onto the
/// user's `admin` document for the security rules, so all three can never disagree.
class PermissionSet {
  final Map<AppModule, Set<PermissionAction>> _grants;

  const PermissionSet([this._grants = const {}]);

  Set<PermissionAction> actionsFor(AppModule module) => _grants[module] ?? const {};

  bool can(AppModule module, PermissionAction action) => _grants[module]?.contains(action) ?? false;

  /// Whether the module should appear at all. Anything granted implies at least visibility.
  bool canView(AppModule module) => _grants[module]?.isNotEmpty ?? false;

  List<AppModule> get grantedModules => AppModule.values.where(canView).toList();

  bool get isEmpty => _grants.values.every((s) => s.isEmpty);

  PermissionSet withAction(AppModule module, PermissionAction action, bool granted) {
    final current = {...actionsFor(module)};
    if (granted) {
      current.add(action);
      // Nothing can be done to a module that cannot even be seen, so any action implies View.
      current.add(PermissionAction.view);
    } else {
      current.remove(action);
      // Taking View away takes the whole module away, for the same reason.
      if (action == PermissionAction.view) current.clear();
    }
    return PermissionSet({..._grants, module: current});
  }

  /// `jobCards.create` style tokens, which is the shape the security rules match on.
  List<String> toTokens() {
    final out = <String>[];
    _grants.forEach((m, actions) {
      for (final a in actions) {
        out.add('${m.key}.${a.key}');
      }
    });
    out.sort();
    return out;
  }

  String toJson() {
    final root = <String, String>{};
    _grants.forEach((m, actions) {
      if (actions.isNotEmpty) root[m.key] = actions.map((a) => a.key).join(',');
    });
    return jsonEncode(root);
  }

  /// Everything, for the owner.
  static PermissionSet all() => PermissionSet({
        for (final m in AppModule.values) m: PermissionAction.availableFor(m).toSet(),
      });

  /// A sensible starting point for a new role: read-only across the shop floor.
  static PermissionSet viewOnlyDefaults() => PermissionSet({
        for (final m in [AppModule.dashboard, AppModule.jobCards, AppModule.customers])
          m: {PermissionAction.view},
      });

  static PermissionSet fromJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const PermissionSet();
    try {
      final root = jsonDecode(raw);
      if (root is! Map) return const PermissionSet();
      final grants = <AppModule, Set<PermissionAction>>{};
      root.forEach((key, value) {
        final module = AppModule.from(key?.toString());
        if (module == null) return;
        final actions = (value?.toString() ?? '')
            .split(',')
            .map(PermissionAction.from)
            .whereType<PermissionAction>()
            .toSet();
        if (actions.isNotEmpty) grants[module] = actions;
      });
      return PermissionSet(grants);
    } catch (_) {
      return const PermissionSet();
    }
  }

  /// Rebuilds a set from the `module.action` tokens stored on an `admin` document.
  static PermissionSet fromTokens(Iterable<String> tokens) {
    final grants = <AppModule, Set<PermissionAction>>{};
    for (final token in tokens) {
      final parts = token.split('.');
      if (parts.length != 2) continue;
      final module = AppModule.from(parts[0]);
      final action = PermissionAction.from(parts[1]);
      if (module == null || action == null) continue;
      grants.putIfAbsent(module, () => {}).add(action);
    }
    return PermissionSet(grants);
  }
}
