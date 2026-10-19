import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/auth_service.dart';
import '../../data/models.dart';
import '../../data/permissions.dart';
import '../../data/session.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';

/// Team & Role Management.
///
/// Who the people are and what a job title may do are separate tabs. Nothing here deletes
/// anything — a user who leaves is deactivated so the job cards they raised still name them.
class TeamScreen extends StatelessWidget {
  const TeamScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final user = GarageSession.currentUser;
    final canManage = user.can(AppModule.team, PermissionAction.create) || user.can(AppModule.team, PermissionAction.edit);
    final members = store.teamMembers;
    final teams = store.teams;
    final roles = store.roles;

    String roleNameOf(TeamMember m) {
      for (final r in roles) {
        if (r.id == m.roleId) return r.name;
      }
      return m.role;
    }

    bool isAdmin(TeamMember m) => roleNameOf(m).toLowerCase() == 'admin';
    final activeOwners = members.where((m) => m.isActive && m.isOwner).length;
    final activeAdmins = members.where((m) => m.isActive && isAdmin(m)).length;
    final String? warning = switch ((activeOwners, activeAdmins)) {
      (0, 0) => 'This garage has no active Owner and no active Admin. Assign at least one of each before changing the team setup.',
      (0, _) => 'This garage has no active Owner. Assign at least one Owner.',
      (_, 0) => 'This garage has no active Admin. Assign at least one Admin.',
      _ => null,
    };

    String? blockedReason(TeamMember m, {required bool staysOwner, required bool staysAdmin}) {
      if (m.isOwner && !staysOwner && activeOwners <= 1) return '${m.name} is the only active Owner. Assign another Owner first.';
      if (isAdmin(m) && !staysAdmin && activeAdmins <= 1) return '${m.name} is the only active Admin. Assign another Admin first.';
      return null;
    }

    final ctx = _TeamContext(
      store: store,
      canManage: canManage,
      warning: warning,
      blockedReason: blockedReason,
    );

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          backgroundColor: AppColors.night,
          foregroundColor: Colors.white,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Team & Role Management', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            Text('${members.where((m) => m.isActive).length} active users • ${teams.length} teams • ${roles.length} roles',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFFC7D2FE))),
          ]),
          bottom: const TabBar(
            indicatorColor: Color(0xFF34D399),
            labelColor: Colors.white,
            unselectedLabelColor: Color(0xFFA5B4FC),
            labelStyle: TextStyle(fontWeight: FontWeight.w800),
            tabs: [Tab(text: 'Team & Users'), Tab(text: 'Roles & Permissions')],
          ),
        ),
        body: TabBarView(children: [_UsersTab(ctx: ctx), _RolesTab(ctx: ctx)]),
      ),
    );
  }
}

class _TeamContext {
  _TeamContext({required this.store, required this.canManage, required this.warning, required this.blockedReason});

  final GarageStore store;
  final bool canManage;
  final String? warning;
  final String? Function(TeamMember, {required bool staysOwner, required bool staysAdmin}) blockedReason;
}

class _UsersTab extends StatelessWidget {
  const _UsersTab({required this.ctx});

  final _TeamContext ctx;

  Future<void> _applyActive(BuildContext context, TeamMember m, bool next) async {
    final (ok, msg) = await AuthService.setTeamUserActive(m, next);
    if (!context.mounted) return;
    if (ok) {
      await ctx.store.setTeamMemberActive(m, next);
      if (context.mounted) showToast(context, next ? '${m.name} activated' : '${m.name} deactivated');
    } else {
      showToast(context, msg, long: true);
    }
  }

  Future<void> _toggle(BuildContext context, TeamMember m) async {
    if (!m.isActive) return _applyActive(context, m, true);
    final blocked = ctx.blockedReason(m, staysOwner: false, staysAdmin: false);
    if (blocked != null) {
      showToast(context, blocked, long: true);
      return;
    }
    final ok = await showDialog<bool>(context: context, builder: (_) => _DeactivateDialog(user: m));
    if (ok == true && context.mounted) await _applyActive(context, m, false);
  }

  Future<void> _assignRole(BuildContext context, TeamMember m, Role role) async {
    final blocked = ctx.blockedReason(m, staysOwner: true, staysAdmin: role.name.toLowerCase() == 'admin');
    if (blocked != null) {
      showToast(context, blocked, long: true);
      return;
    }
    await ctx.store.assignTeamMemberRole(m, role);
    AuthService.syncUserPermissions(m, role);
    if (context.mounted) showToast(context, '${m.name} is now ${role.name}');
  }

  @override
  Widget build(BuildContext context) {
    final store = ctx.store;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 32),
      children: [
        if (ctx.warning != null) ...[
          NoticeBanner(ctx.warning!, icon: Icons.warning_amber_rounded),
          const SizedBox(height: 12),
        ],
        _SectionHeader(
          title: 'Teams',
          subtitle: 'Group people by shift or function',
          actionLabel: ctx.canManage ? 'Create Team' : null,
          onAction: () => showAppSheet(context, (_) => _TeamEditor(warning: ctx.warning)),
        ),
        if (store.teams.isEmpty)
          const _Hint('No teams yet. Create one to group your users.')
        else
          for (final team in store.teams)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                child: Row(children: [
                  const IconBadge(Icons.groups_rounded, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(child: Text(team.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
                        const SizedBox(width: 6),
                        _ActivePill(team.isActive),
                      ]),
                      if (team.description.isNotEmpty)
                        Text(team.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                      Builder(builder: (_) {
                        final n = store.teamMembers.where((m) => m.teamId == team.id).length;
                        return Text('$n user${n == 1 ? '' : 's'}', style: const TextStyle(fontSize: 11.5, color: AppColors.muted));
                      }),
                    ]),
                  ),
                  if (ctx.canManage) ...[
                    IconButton(
                      onPressed: () => showAppSheet(context, (_) => _TeamEditor(team: team, warning: ctx.warning)),
                      icon: const Icon(Icons.edit_rounded, size: 18, color: AppColors.indigo),
                    ),
                    Switch(
                      value: team.isActive,
                      onChanged: (_) async {
                        await store.setTeamActive(team, !team.isActive);
                        if (context.mounted) showToast(context, team.isActive ? '${team.name} deactivated' : '${team.name} activated');
                      },
                    ),
                  ],
                ]),
              ),
            ),
        const SizedBox(height: 14),
        _SectionHeader(
          title: 'Users',
          subtitle: 'Mobile number is the login id',
          actionLabel: ctx.canManage ? 'Create User' : null,
          onAction: () => showAppSheet(context, (_) => const _UserEditor()),
        ),
        for (final m in store.teamMembers)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _UserRow(
              member: m,
              ctx: ctx,
              onToggle: () => _toggle(context, m),
              onAssignRole: (r) => _assignRole(context, m, r),
            ),
          ),
      ],
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({required this.member, required this.ctx, required this.onToggle, required this.onAssignRole});

  final TeamMember member;
  final _TeamContext ctx;
  final VoidCallback onToggle;
  final ValueChanged<Role> onAssignRole;

  @override
  Widget build(BuildContext context) {
    final store = ctx.store;
    final m = member;
    final team = store.teams.where((t) => t.id == m.teamId).firstOrNull;
    final role = store.roles.where((r) => r.id == m.roleId).firstOrNull;
    void showProfile() => showDialog<void>(context: context, builder: (_) => _ProfileDialog(user: m, team: team, role: role));
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          InitialsAvatar(initials(m.name), size: 42, color: m.isActive ? AppColors.indigo : AppColors.faint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(m.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                if (m.isOwner) const Pill('OWNER', color: AppColors.amberDark, background: AppColors.amberSoft, fontSize: 9),
                _ActivePill(m.isActive),
              ]),
              Text(m.phone.isEmpty ? 'No mobile number' : m.phone, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
              Text('${role?.name ?? m.role} • ${team?.name ?? 'No team'}',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.indigo, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        if (ctx.canManage) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (!m.isOwner) ...[
              PopupMenuButton<int>(
                onSelected: (id) => store.assignTeamMemberTeam(m, id),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 0, child: Text('No team')),
                  for (final t in store.teams.where((t) => t.isActive)) PopupMenuItem(value: t.id, child: Text(t.name)),
                ],
                child: const _SmallAction('Team', Icons.groups_rounded),
              ),
              PopupMenuButton<Role>(
                onSelected: onAssignRole,
                itemBuilder: (_) => [for (final r in store.roles) PopupMenuItem(value: r, child: Text(r.name))],
                child: const _SmallAction('Role', Icons.badge_rounded),
              ),
              _SmallAction('Edit', Icons.edit_rounded, onTap: () => showAppSheet(context, (_) => _UserEditor(user: m))),
            ],
            _SmallAction('Profile', Icons.person_rounded, onTap: showProfile),
            if (!m.isOwner)
              _SmallAction(
                m.isActive ? 'Deactivate' : 'Activate',
                m.isActive ? Icons.block_rounded : Icons.check_circle_rounded,
                color: m.isActive ? AppColors.red : AppColors.emeraldDark,
                onTap: onToggle,
              ),
          ]),
        ],
      ]),
    );
  }
}

class _RolesTab extends StatelessWidget {
  const _RolesTab({required this.ctx});

  final _TeamContext ctx;

  @override
  Widget build(BuildContext context) {
    final store = ctx.store;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 32),
      children: [
        _SectionHeader(
          title: 'Roles',
          subtitle: 'What each job title may do in the app',
          actionLabel: ctx.canManage ? 'Create Role' : null,
          onAction: () => Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const _RoleEditor())),
        ),
        if (store.roles.isEmpty) const _Hint('No roles yet. Create one to control what users can access.'),
        for (final role in store.roles)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Builder(builder: (_) {
              final perms = PermissionSet.fromJson(role.permissionsJson);
              final holders = store.teamMembers.where((m) => m.roleId == role.id).length;
              return AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const IconBadge(Icons.admin_panel_settings_rounded, size: 40, color: Color(0xFF7C3AED)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(child: Text(role.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
                          if (role.isSystem) ...[
                            const SizedBox(width: 6),
                            const Pill('SYSTEM', color: AppColors.muted, background: AppColors.lineSoft, fontSize: 9),
                          ],
                        ]),
                        if (role.description.isNotEmpty) Text(role.description, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                        Text('$holders user${holders == 1 ? '' : 's'}', style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                      ]),
                    ),
                    if (ctx.canManage && !role.isSystem)
                      IconButton(
                        onPressed: () =>
                            Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => _RoleEditor(role: role))),
                        icon: const Icon(Icons.edit_rounded, size: 18, color: AppColors.indigo),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  if (perms.isEmpty)
                    const Text('No modules granted', style: TextStyle(fontSize: 11.5, color: AppColors.faint))
                  else
                    for (final module in perms.grantedModules)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(
                            width: 120,
                            child: Text(module.label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.inkSoft)),
                          ),
                          Expanded(child: Text(_actionsLabel(perms, module), style: const TextStyle(fontSize: 11.5, color: AppColors.muted))),
                        ]),
                      ),
                ]),
              );
            }),
          ),
      ],
    );
  }
}

String _actionsLabel(PermissionSet perms, AppModule module) {
  final actions = perms.actionsFor(module).toList()..sort((a, b) => a.index.compareTo(b.index));
  return actions.map((a) => a.label).join(', ');
}

class _DeactivateDialog extends StatelessWidget {
  const _DeactivateDialog({required this.user});

  final TeamMember user;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const IconBadge(Icons.block_rounded, color: AppColors.red, size: 48),
      title: const Text('Deactivate user?', style: TextStyle(fontWeight: FontWeight.w900)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.canvas, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(user.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            Text(user.phone.isEmpty ? 'No mobile number on record' : user.phone, style: const TextStyle(color: AppColors.muted)),
          ]),
        ),
        const SizedBox(height: 12),
        Text('${user.name} will no longer be able to log in to Garage Guru.', style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text(
          'Nothing is deleted — their job cards, invoices and reports stay linked to them, and you can activate the account again at any time.',
          style: TextStyle(fontSize: 12.5, color: AppColors.muted),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.red),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Deactivate User'),
        ),
      ],
    );
  }
}

class _TeamEditor extends StatefulWidget {
  const _TeamEditor({this.team, this.warning});

  final Team? team;
  final String? warning;

  @override
  State<_TeamEditor> createState() => _TeamEditorState();
}

class _TeamEditorState extends State<_TeamEditor> {
  late final _name = TextEditingController(text: widget.team?.name ?? '');
  late final _desc = TextEditingController(text: widget.team?.description ?? '');
  late bool _active = widget.team?.isActive ?? true;
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (widget.warning != null) {
      setState(() => _error = widget.warning!);
      return;
    }
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Team name is required');
      return;
    }
    final base = widget.team ?? Team(name: '');
    await context.read<GarageStore>().saveTeam(base.copyWith(name: _name.text.trim(), description: _desc.text.trim(), isActive: _active));
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, 'Team saved');
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: widget.team == null ? 'Create Team' : 'Edit Team',
      actions: FilledButton(onPressed: widget.warning == null ? _save : null, child: const Text('Save Team')),
      children: [
        AppTextField(controller: _name, label: 'Team Name *', onChanged: (_) => setState(() => _error = '')),
        AppTextField(controller: _desc, label: 'Team Description', maxLines: 3, minLines: 1),
        SwitchRow(title: 'Team Status', subtitle: _active ? 'Active' : 'Inactive', value: _active, onChanged: (v) => setState(() => _active = v)),
        if (widget.warning != null) NoticeBanner(widget.warning!, icon: Icons.warning_amber_rounded),
        FormError(_error),
      ],
    );
  }
}

/// Role editor: pick modules, then tick what may be done in each. View is implied by anything
/// else, so the matrix never saves an unusable "edit but not see" combination.
class _RoleEditor extends StatefulWidget {
  const _RoleEditor({this.role});

  final Role? role;

  @override
  State<_RoleEditor> createState() => _RoleEditorState();
}

class _RoleEditorState extends State<_RoleEditor> {
  late final _name = TextEditingController(text: widget.role?.name ?? '');
  late final _desc = TextEditingController(text: widget.role?.description ?? '');
  late PermissionSet _perms = widget.role == null ? PermissionSet.viewOnlyDefaults() : PermissionSet.fromJson(widget.role!.permissionsJson);
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Role name is required');
      return;
    }
    if (_perms.isEmpty) {
      setState(() => _error = 'Grant at least one module');
      return;
    }
    final base = widget.role ?? Role(name: '');
    await context.read<GarageStore>().saveRole(base.copyWith(name: _name.text.trim(), description: _desc.text.trim(), permissionsJson: _perms.toJson()));
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, 'Role saved');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.indigo,
        foregroundColor: Colors.white,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.role == null ? 'Create Role' : 'Edit Role', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const Text('Choose modules, then what may be done in each', style: TextStyle(fontSize: 11.5, color: Color(0xFFE0E7FF))),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppTextField(controller: _name, label: 'Role Name *', onChanged: (_) => setState(() => _error = '')),
          const SizedBox(height: 12),
          AppTextField(controller: _desc, label: 'Role Description', maxLines: 3, minLines: 1),
          const SizedBox(height: 18),
          const Text('Module Permissions', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
          const SizedBox(height: 8),
          for (final module in AppModule.values)
            Builder(builder: (_) {
              final actions = _perms.actionsFor(module);
              final enabled = actions.isNotEmpty;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(6, 4, 12, 10),
                  borderColor: enabled ? AppColors.indigoChip : AppColors.lineSoft,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: enabled,
                      onChanged: (on) => setState(() {
                        _perms = _perms.withAction(module, PermissionAction.view, on ?? false);
                        _error = '';
                      }),
                      title: Text(module.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                    ),
                    if (enabled)
                      Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final a in PermissionAction.availableFor(module))
                            FilterChip(
                              label: Text(a.label, style: const TextStyle(fontSize: 11.5)),
                              selected: actions.contains(a),
                              visualDensity: VisualDensity.compact,
                              onSelected: a == PermissionAction.view
                                  ? null
                                  : (on) => setState(() => _perms = _perms.withAction(module, a, on)),
                            ),
                        ]),
                      ),
                  ]),
                ),
              );
            }),
          FormError(_error),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: FilledButton(onPressed: _save, child: const Text('Save Role'))),
          ]),
        ),
      ),
    );
  }
}

/// Create or edit a user. The mobile number is the login id, so a duplicate is refused outright.
class _UserEditor extends StatefulWidget {
  const _UserEditor({this.user});

  final TeamMember? user;

  @override
  State<_UserEditor> createState() => _UserEditorState();
}

class _UserEditorState extends State<_UserEditor> {
  late final _name = TextEditingController(text: widget.user?.name ?? '');
  late final _phone = TextEditingController(text: widget.user?.phone ?? '');
  final _password = TextEditingController();
  bool _showPassword = false;
  late int _teamId = widget.user?.teamId ?? 0;
  late int _roleId = widget.user?.roleId ?? 0;
  bool _busy = false;
  String _error = '';

  bool get _isNew => widget.user == null;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final store = context.read<GarageStore>();
    final role = store.roles.where((r) => r.id == _roleId).firstOrNull;
    final phone = digitsOnly(_phone.text);
    final name = _name.text.trim();
    final password = _password.text;
    String err = '';
    if (name.isEmpty) {
      err = 'Name is required';
    } else if (phone.length < 10) {
      err = 'Enter a valid 10-digit mobile number';
    } else if (role == null) {
      err = 'Select a role';
    } else if (_isNew && password.length < 6) {
      err = 'Password must be at least 6 characters';
    } else if (!_isNew && password.isNotEmpty && password.length < 6) {
      err = 'Password must be at least 6 characters';
    } else if (_isNew && store.teamMembers.any((m) => digitsOnly(m.phone) == phone && m.isActive)) {
      err = 'This number is already registered and user is still active with "${GarageSession.garageName}".';
    }
    if (err.isNotEmpty) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });

    if (_isNew) {
      final conflict = await AuthService.findExistingUser(phone);
      if (!mounted) return;
      if (conflict != null && conflict.active) {
        setState(() {
          _busy = false;
          _error = 'This number is already registered and user is still active with "${conflict.garageName}".';
        });
        return;
      }
      final (ok, uid, message) = await AuthService.createTeamUser(
        name: name,
        phone: phone,
        password: password,
        roleId: role!.id,
        roleName: role.name,
        teamId: _teamId,
        permissionTokens: PermissionSet.fromJson(role.permissionsJson).toTokens(),
      );
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _busy = false;
          _error = message;
        });
        return;
      }
      await store.addTeamMember(TeamMember(
        name: name,
        role: role.name,
        phone: phone,
        teamId: _teamId,
        roleId: role.id,
        isActive: true,
        authUid: uid,
      ));
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, 'User created');
    } else {
      final updated = widget.user!.copyWith(name: name, role: role!.name, roleId: role.id, teamId: _teamId);
      await store.addTeamMember(updated);
      AuthService.syncUserPermissions(updated, role);
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, 'User updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final activeTeams = store.teams.where((t) => t.isActive).toList();
    final teamName = store.teams.where((t) => t.id == _teamId).firstOrNull?.name ?? 'No team';
    final roleName = store.roles.where((r) => r.id == _roleId).firstOrNull?.name ?? '';
    return PopScope(
      canPop: !_busy,
      child: SheetScaffold(
        title: _isNew ? 'Create User' : 'Edit User',
        actions: BusyButton(label: _isNew ? 'Create User' : 'Save Changes', busy: _busy, onPressed: _save),
        children: [
          AppTextField(controller: _name, label: 'Full Name *', icon: Icons.person_rounded, textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() => _error = '')),
          AppTextField(
            controller: _phone,
            label: 'Mobile Number * (login id)',
            icon: Icons.phone_rounded,
            keyboardType: TextInputType.phone,
            digitsOnly: true,
            maxLength: 10,
            enabled: _isNew,
            helperText: _isNew ? null : 'The mobile number is the login id and cannot be changed.',
            onChanged: (_) => setState(() => _error = ''),
          ),
          AppTextField(
            controller: _password,
            label: _isNew ? 'Password *' : 'New Password (leave blank to keep)',
            icon: Icons.lock_rounded,
            obscure: !_showPassword,
            onChanged: (_) => setState(() => _error = ''),
            suffix: IconButton(
              onPressed: () => setState(() => _showPassword = !_showPassword),
              icon: Icon(_showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded),
            ),
          ),
          AppDropdown(
            label: 'Team',
            icon: Icons.groups_rounded,
            options: ['No team', ...activeTeams.map((t) => t.name)],
            value: teamName,
            onChanged: (v) => setState(() => _teamId = v == 'No team' ? 0 : activeTeams.firstWhere((t) => t.name == v).id),
          ),
          AppDropdown(
            label: 'Role *',
            icon: Icons.badge_rounded,
            options: store.roles.map((r) => r.name).toList(),
            value: roleName,
            onChanged: (v) => setState(() {
              _roleId = store.roles.firstWhere((r) => r.name == v).id;
              _error = '';
            }),
          ),
          FormError(_error),
        ],
      ),
    );
  }
}

class _ProfileDialog extends StatelessWidget {
  const _ProfileDialog({required this.user, this.team, this.role});

  final TeamMember user;
  final Team? team;
  final Role? role;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted))),
            Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
          ]),
        );
    final perms = role == null ? null : PermissionSet.fromJson(role!.permissionsJson);
    return AlertDialog(
      title: Row(children: [
        InitialsAvatar(initials(user.name), size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(user.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            _ActivePill(user.isActive),
          ]),
        ),
      ]),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          row('Mobile Number (Login ID)', user.phone.isEmpty ? '—' : user.phone),
          row('Password', '••••••••'),
          row('Role', role?.name ?? user.role),
          row('Team', team?.name ?? 'No team'),
          row('Status', user.isActive ? 'Active' : 'Inactive'),
          if (perms != null) ...[
            const SizedBox(height: 10),
            const Text('Access', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 4),
            if (perms.isEmpty)
              const Text('No modules granted', style: TextStyle(fontSize: 12, color: AppColors.muted))
            else
              for (final m in perms.grantedModules)
                Text('• ${m.label}: ${_actionsLabel(perms, m)}', style: const TextStyle(fontSize: 12, color: AppColors.charcoal)),
          ],
        ]),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle, required this.actionLabel, required this.onAction});

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppColors.ink)),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
          if (actionLabel != null)
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(actionLabel!),
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
        ]),
      );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => AppCard(
        shadow: false,
        child: Text(text, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
      );
}

class _ActivePill extends StatelessWidget {
  const _ActivePill(this.active);

  final bool active;

  @override
  Widget build(BuildContext context) => Pill(
        active ? 'ACTIVE' : 'INACTIVE',
        color: active ? AppColors.emeraldDark : AppColors.red,
        background: active ? AppColors.emeraldSoft : AppColors.redSoft,
        fontSize: 9,
      );
}

class _SmallAction extends StatelessWidget {
  const _SmallAction(this.label, this.icon, {this.onTap, this.color = AppColors.indigo});

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: color)),
      ]),
    );
    if (onTap == null) return chip;
    return InkWell(borderRadius: BorderRadius.circular(20), onTap: onTap, child: chip);
  }
}
