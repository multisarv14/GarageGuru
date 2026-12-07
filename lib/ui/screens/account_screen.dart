import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/auth_service.dart';
import '../../data/catalogue.dart';
import '../../data/invoice.dart';
import '../../data/logo_store.dart';
import '../../data/permissions.dart';
import '../../data/session.dart';
import '../../data/settings.dart';
import '../../i18n/strings.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';
import '../widgets/language_dialog.dart';
import '../widgets/logo.dart';
import '../widgets/logo_actions.dart';
import 'home_shell.dart';

/// Garage profile and logo, the setup checklist, billing rules, language and module shortcuts.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key, required this.actions});

  final ShellActions actions;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    return ValueListenableBuilder<SettingsSnapshot>(
      valueListenable: GarageSettings.state,
      builder: (context, settings, _) => ValueListenableBuilder<Uint8List?>(
        valueListenable: GarageLogoStore.logo,
        builder: (context, logo, _) => ValueListenableBuilder<int>(
          valueListenable: GarageSession.revision,
          builder: (context, _, _) {
            final user = GarageSession.currentUser;
            final canEditProfile = user.isOwner || user.can(AppModule.settings, PermissionAction.edit);
            final hasLogo = logo != null && logo.isNotEmpty;
            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 32),
              children: [
                Text(t('set.title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.ink)),
                const SizedBox(height: 12),
                _GarageCard(hasLogo: hasLogo, canEdit: canEditProfile),
                const SizedBox(height: 12),
                _ProfileCard(settings: settings, onLogout: actions.logout),
                const SizedBox(height: 18),
                const SectionLabel('WORKSHOP SETUP'),
                _SetupCard(settings: settings, hasLogo: hasLogo, onDashboard: () => actions.goTab('dashboard')),
                const SizedBox(height: 18),
                const SectionLabel('BUSINESS & BILLING'),
                _BillingCard(settings: settings, canEdit: canEditProfile),
                const SizedBox(height: 18),
                SectionLabel(t('set.preferences')),
                AppCard(
                  onTap: () => showLanguageDialog(context),
                  child: Row(children: [
                    const IconBadge(Icons.translate_rounded, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tl('App Language', 'ऐप की भाषा (Language)', 'ॲपची भाषा (Language)'),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        Text(tl('Current: English', 'वर्तमान भाषा: हिंदी (Hindi)', 'सध्याची भाषा: मराठी (Marathi)'),
                            style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      ]),
                    ),
                    Pill(languageName(Strings.language.value), color: AppColors.indigo, background: AppColors.indigoSoft, fontSize: 11),
                  ]),
                ),
                const SizedBox(height: 18),
                SectionLabel(t('set.modules')),
                AppCard(
                  onTap: actions.openTeam,
                  child: Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.engineering_rounded, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t('set.team'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        Text(t('set.teamSub'), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.indigo),
                  ]),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.2,
                  children: [
                    _ModuleTile(Icons.inventory_2_rounded, const Color(0xFF0284C7), t('set.stockModule'), () => actions.goTab('system')),
                    _ModuleTile(Icons.people_alt_rounded, AppColors.indigo, t('set.clientsModule'), () => actions.goTab('customers')),
                    _ModuleTile(Icons.account_balance_wallet_rounded, AppColors.emerald, t('set.ledgerModule'), () => actions.goTab('cashbook')),
                    _ModuleTile(Icons.notifications_active_rounded, AppColors.amber, t('set.alertsModule'), actions.openAlerts),
                  ],
                ),
                const SizedBox(height: 18),
                SectionLabel(t('set.system')),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Column(children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(store.isOffline ? Icons.cloud_off_rounded : Icons.cloud_done_rounded,
                          color: store.isOffline ? AppColors.red : AppColors.emerald),
                      title: Text(t('set.dbSync'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      subtitle: store.lastSyncMessage.isEmpty ? null : Text(store.lastSyncMessage, style: const TextStyle(fontSize: 11.5)),
                      trailing: store.isSyncing
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : TextButton(
                              onPressed: store.syncWithCloud,
                              child: Text(store.isOffline ? 'Offline' : t('set.online'),
                                  style: TextStyle(color: store.isOffline ? AppColors.red : AppColors.emeraldDark, fontWeight: FontWeight.w800)),
                            ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.info_outline_rounded, color: AppColors.muted),
                      title: Text(t('set.version'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      trailing: FutureBuilder<PackageInfo>(
                        future: PackageInfo.fromPlatform(),
                        builder: (_, s) => Text(
                          s.hasData ? 'v${s.data!.version} (${s.data!.buildNumber})' : '',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.muted),
                        ),
                      ),
                    ),
                  ]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GarageCard extends StatefulWidget {
  const _GarageCard({required this.hasLogo, required this.canEdit});

  final bool hasLogo;
  final bool canEdit;

  @override
  State<_GarageCard> createState() => _GarageCardState();
}

class _GarageCardState extends State<_GarageCard> {
  bool _editing = false;
  bool _uploading = false;
  late final _name = TextEditingController(text: GarageSession.garageName);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _upload() async {
    setState(() => _uploading = true);
    await pickAndUploadLogo(context);
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _saveName() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    setState(() => _editing = false);
    try {
      await AuthService.renameGarage(name);
      if (mounted) showToast(context, 'Garage name updated to $name!');
    } catch (e) {
      if (mounted) showToast(context, 'Saved on this phone; cloud update failed: $e', long: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(t('set.garageDetails'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: AppColors.faint, letterSpacing: 0.8)),
          const Spacer(),
          Pill(t('set.verified'), color: AppColors.emeraldDark, background: AppColors.emeraldSoft, icon: Icons.verified_rounded),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          GestureDetector(
            onTap: widget.canEdit && !_uploading ? _upload : null,
            child: Stack(clipBehavior: Clip.none, children: [
              const GarageLogoMark(size: 68, radius: 18),
              if (_uploading)
                const Positioned.fill(child: Center(child: CircularProgressIndicator(strokeWidth: 2.4))),
              if (widget.canEdit)
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(color: AppColors.indigo, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                    child: const Icon(Icons.add_a_photo_rounded, color: Colors.white, size: 12),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _editing
                ? AppTextField(
                    controller: _name,
                    label: 'Garage Name',
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    onSubmitted: (_) => _saveName(),
                    suffix: IconButton(onPressed: _saveName, icon: const Icon(Icons.check_rounded, color: AppColors.emeraldDark)),
                  )
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                        child: Text(GarageSession.garageName,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.ink)),
                      ),
                      if (widget.canEdit)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() {
                            _name.text = GarageSession.garageName;
                            _editing = true;
                          }),
                          icon: const Icon(Icons.edit_rounded, size: 16, color: AppColors.indigo),
                        ),
                    ]),
                    Text(widget.hasLogo ? t('set.customLogoActive') : t('set.uploadHint'),
                        style: TextStyle(fontSize: 11.5, color: widget.hasLogo ? AppColors.emeraldDark : AppColors.muted)),
                  ]),
          ),
        ]),
        const SizedBox(height: 12),
        if (!widget.canEdit)
          const NoticeBanner('Only the garage owner can change these details.', icon: Icons.lock_outline_rounded)
        else
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _uploading ? null : _upload,
                icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                label: Text(widget.hasLogo ? 'Change Logo' : 'Upload Logo'),
              ),
            ),
            if (widget.hasLogo) ...[
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final ok = await confirmDialog(context,
                      title: 'Remove logo?', message: 'The default Garage Guru logo will be used instead.', confirmLabel: 'Remove', destructive: true);
                  if (ok && context.mounted) await removeLogo(context);
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Remove'),
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
              ),
            ],
          ]),
      ]),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.settings, required this.onLogout});

  final SettingsSnapshot settings;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    final user = GarageSession.currentUser;
    final name = user.name.isEmpty ? GarageSession.ownerName : user.name;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
          child: Text(initials(name), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
        ),
        const SizedBox(height: 10),
        Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.ink)),
        Text(GarageSession.garageName, style: const TextStyle(fontSize: 13, color: AppColors.muted, fontWeight: FontWeight.w600)),
        if (GarageSession.ownerPhone.isNotEmpty)
          Text(GarageSession.ownerPhone, style: const TextStyle(fontSize: 12.5, color: AppColors.emeraldDark, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Pill(user.isOwner ? t('set.ownerAdmin') : user.roleName, color: AppColors.indigo, background: AppColors.indigoSoft),
        if (settings.clientId.isNotEmpty) ...[
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Clipboard.setData(ClipboardData(text: settings.clientId));
              showToast(context, 'Client ID ${settings.clientId} copied');
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: AppColors.indigoSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.indigoChip)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('CLIENT ID  ', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF6366F1))),
                Text(settings.clientId,
                    style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w900, fontSize: 14, color: AppColors.indigoDark)),
                const SizedBox(width: 8),
                const Icon(Icons.copy_rounded, size: 15, color: AppColors.indigo),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () async {
              final ok = await confirmDialog(context,
                  title: 'Log out?', message: 'You will need your mobile number and password to sign in again.', confirmLabel: 'Log Out', destructive: true);
              if (ok) await onLogout();
            },
            icon: const Icon(Icons.logout_rounded),
            label: Text(t('action.logout')),
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.redSoft, width: 1.4)),
          ),
        ),
      ]),
    );
  }
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({required this.settings, required this.hasLogo, required this.onDashboard});

  final SettingsSnapshot settings;
  final bool hasLogo;
  final VoidCallback onDashboard;

  @override
  Widget build(BuildContext context) {
    final pending = settings.pendingSetup;
    final done = pending.isEmpty;
    final checklist = [
      ('Garage servicing type', settings.servicingTypeChosen),
      ('Garage address', settings.address.trim().isNotEmpty),
      (
        'GST position',
        !settings.gstApplicable ||
            (settings.gstin.isNotEmpty && GarageSettings.isValidGstin(settings.gstin) && settings.gstRatePercent > 0),
      ),
      ('Invoice numbering', settings.invoicePrefix.trim().isNotEmpty && settings.invoiceStartNumber > 0),
      ('Client ID issued', settings.clientId.isNotEmpty),
      ('Garage logo (optional)', hasLogo),
    ];
    return AppCard(
      color: done ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
      borderColor: done ? AppColors.emeraldSoft : AppColors.amberSoft,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(done ? Icons.check_circle_rounded : Icons.pending_actions_rounded, color: done ? AppColors.emerald : AppColors.amber, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(done ? 'Setup complete' : '${pending.length} setting${pending.length == 1 ? '' : 's'} pending',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              Text(done ? "Everything needed for billing is configured. You're ready to work." : 'Fill these in below before you start billing.',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        for (final (label, ok) in checklist)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 18, color: ok ? AppColors.emerald : AppColors.faint),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(fontSize: 13, color: ok ? AppColors.inkSoft : AppColors.muted, fontWeight: ok ? FontWeight.w600 : FontWeight.w500)),
            ]),
          ),
        if (done) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(onPressed: onDashboard, icon: const Icon(Icons.dashboard_rounded), label: const Text('Go to Dashboard')),
          ),
        ],
      ]),
    );
  }
}

class _BillingCard extends StatefulWidget {
  const _BillingCard({required this.settings, required this.canEdit});

  final SettingsSnapshot settings;
  final bool canEdit;

  @override
  State<_BillingCard> createState() => _BillingCardState();
}

class _BillingCardState extends State<_BillingCard> {
  // Drafts, so a half-typed value is not written to the cloud on every keystroke.
  late final _address = TextEditingController(text: widget.settings.address);
  late final _gstin = TextEditingController(text: widget.settings.gstin);
  late final _cgst = TextEditingController(text: trimmedPercent(widget.settings.cgstPercent));
  late final _sgst = TextEditingController(text: trimmedPercent(widget.settings.sgstPercent));
  late final _prefix = TextEditingController(text: widget.settings.invoicePrefix);
  late final _start = TextEditingController(text: '${widget.settings.invoiceStartNumber}');
  bool _publishing = false;

  @override
  void didUpdateWidget(covariant _BillingCard old) {
    super.didUpdateWidget(old);
    // A cloud pull can change settings underneath; refresh drafts the user is not editing.
    final s = widget.settings;
    final o = old.settings;
    if (s.address != o.address && _address.text == o.address) _address.text = s.address;
    if (s.gstin != o.gstin && _gstin.text == o.gstin) _gstin.text = s.gstin;
    if (s.invoicePrefix != o.invoicePrefix && _prefix.text == o.invoicePrefix) _prefix.text = s.invoicePrefix;
    if (s.invoiceStartNumber != o.invoiceStartNumber && _start.text == '${o.invoiceStartNumber}') _start.text = '${s.invoiceStartNumber}';
    if (s.cgstPercent != o.cgstPercent && _cgst.text == trimmedPercent(o.cgstPercent)) _cgst.text = trimmedPercent(s.cgstPercent);
    if (s.sgstPercent != o.sgstPercent && _sgst.text == trimmedPercent(o.sgstPercent)) _sgst.text = trimmedPercent(s.sgstPercent);
  }

  @override
  void dispose() {
    for (final c in [_address, _gstin, _cgst, _sgst, _prefix, _start]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String m) => showToast(context, m);

  Future<void> _publish() async {
    setState(() => _publishing = true);
    // Both masters go up together, and the outcome of each is reported.
    final (okS, msgS) = await ServiceMasterStore.publish();
    final (okV, msgV) = await VehicleMasterStore.publish();
    if (!mounted) return;
    setState(() => _publishing = false);
    showToast(context, okS && okV ? '$msgS\n$msgV' : [msgS, msgV].join('\n'), long: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final enabled = widget.canEdit;
    final gstinBad = _gstin.text.isNotEmpty && !GarageSettings.isValidGstin(_gstin.text);
    final cg = double.tryParse(_cgst.text);
    final sg = double.tryParse(_sgst.text);
    final ratesChanged = cg != null && sg != null && (cg != s.cgstPercent || sg != s.sgstPercent);
    final startNum = int.tryParse(_start.text) ?? 0;
    final invoiceChanged = _prefix.text.trim() != s.invoicePrefix || startNum != s.invoiceStartNumber;
    Widget saveIcon(VoidCallback onTap, String tip) =>
        IconButton(tooltip: tip, onPressed: onTap, icon: const Icon(Icons.check_circle_rounded, color: AppColors.emeraldDark));

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced([
        const Text('Garage Servicing For', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
        SegmentedButton<ServicingType>(
          segments: const [
            ButtonSegment(value: ServicingType.twoWheeler, icon: Icon(Icons.two_wheeler_rounded), label: Text('2 Wheeler')),
            ButtonSegment(value: ServicingType.fourWheeler, icon: Icon(Icons.directions_car_rounded), label: Text('4 Wheeler')),
            ButtonSegment(value: ServicingType.both, label: Text('Both')),
          ],
          selected: s.servicingTypeChosen ? {s.servicingType} : <ServicingType>{},
          emptySelectionAllowed: true,
          showSelectedIcon: false,
          onSelectionChanged: !enabled
              ? null
              : (v) {
                  if (v.isEmpty) return;
                  GarageSettings.update(servicingType: v.first, servicingTypeChosen: true);
                  _toast('Servicing type set to ${v.first.label}');
                },
        ),
        AppTextField(
          controller: _address,
          label: 'Garage Address *',
          hint: 'Shop no, street, area, city, PIN',
          icon: Icons.location_on_rounded,
          enabled: enabled,
          maxLines: 3,
          minLines: 1,
          helperText: 'This address is printed at the top of invoice you hand a customer',
          onChanged: (_) => setState(() {}),
          suffix: _address.text.trim() != s.address
              ? saveIcon(() {
                  GarageSettings.update(address: _address.text.trim());
                  _toast('Garage address saved');
                }, 'Save address')
              : null,
        ),
        SwitchRow(
          icon: Icons.receipt_long_rounded,
          title: 'GST Applicable',
          subtitle: s.gstApplicable
              ? 'Invoices add ${trimmedPercent(s.gstRatePercent)}% GST (CGST ${trimmedPercent(s.cgstPercent)}% + SGST ${trimmedPercent(s.sgstPercent)}%)'
              : 'No tax line is added to invoices',
          value: s.gstApplicable,
          onChanged: enabled ? (v) => GarageSettings.update(gstApplicable: v) : null,
        ),
        if (s.gstApplicable) ...[
          AppTextField(
            controller: _gstin,
            label: 'GSTIN *',
            hint: '27ABCDE1234F1Z5',
            icon: Icons.badge_rounded,
            enabled: enabled,
            maxLength: 15,
            textCapitalization: TextCapitalization.characters,
            errorText: _gstin.text.isEmpty ? 'Required — GST is applicable' : (gstinBad ? '15 characters, e.g. 27ABCDE1234F1Z5' : null),
            helperText: 'Printed on every tax invoice',
            onChanged: (v) {
              final up = v.toUpperCase();
              if (up != v) _gstin.value = _gstin.value.copyWith(text: up);
              setState(() {});
            },
            suffix: _gstin.text.trim() != s.gstin && !gstinBad && _gstin.text.isNotEmpty
                ? saveIcon(() {
                    GarageSettings.update(gstin: _gstin.text.trim());
                    _toast('GSTIN saved');
                  }, 'Save GSTIN')
                : null,
          ),
          Row(children: [
            Expanded(child: AppTextField(controller: _cgst, label: 'CGST %', decimal: true, enabled: enabled, onChanged: (_) => setState(() {}))),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(controller: _sgst, label: 'SGST %', decimal: true, enabled: enabled, onChanged: (_) => setState(() {}))),
          ]),
          Row(children: [
            Text('Total GST: ${trimmedPercent((cg ?? 0) + (sg ?? 0))}%', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.muted)),
            const Spacer(),
            if (ratesChanged)
              TextButton(
                onPressed: () {
                  GarageSettings.update(cgstPercent: cg.clamp(0, 100).toDouble(), sgstPercent: sg.clamp(0, 100).toDouble());
                  _toast('GST rates updated');
                },
                child: const Text('Save rates'),
              ),
          ]),
        ],
        const Text('Invoice Numbering', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: AppTextField(
              controller: _prefix,
              label: 'Prefix Code *',
              hint: 'SG',
              enabled: enabled,
              textCapitalization: TextCapitalization.characters,
              errorText: _prefix.text.trim().isEmpty ? 'Required' : null,
              onChanged: (v) {
                final up = v.toUpperCase();
                if (up != v) _prefix.value = _prefix.value.copyWith(text: up);
                setState(() {});
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AppTextField(
              controller: _start,
              label: 'Start From *',
              hint: '1001',
              digitsOnly: true,
              enabled: enabled,
              errorText: startNum <= 0 ? 'Required' : null,
              onChanged: (_) => setState(() {}),
            ),
          ),
        ]),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: AppColors.indigoSoft, borderRadius: BorderRadius.circular(8)),
            child: Text(
              'Next invoice: ${s.invoicePrefix}${s.invoiceNextNumber > s.invoiceStartNumber ? s.invoiceNextNumber : s.invoiceStartNumber}',
              style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w800, color: AppColors.indigoDark, fontSize: 12.5),
            ),
          ),
          const Spacer(),
          if (invoiceChanged && _prefix.text.trim().isNotEmpty && startNum > 0)
            TextButton(
              onPressed: () {
                GarageSettings.update(invoicePrefix: _prefix.text.trim(), invoiceStartNumber: startNum);
                _toast('Invoice numbering updated');
              },
              child: const Text('Save'),
            ),
        ]),
        SwitchRow(
          icon: Icons.directions_car_rounded,
          title: 'Vehicle details on invoice',
          subtitle: s.showVehicleOnInvoice ? 'Make, model, odometer and fuel are printed' : 'Only the registration plate is printed',
          value: s.showVehicleOnInvoice,
          onChanged: enabled ? (v) => GarageSettings.update(showVehicleOnInvoice: v) : null,
        ),
        SwitchRow(
          icon: Icons.inventory_2_rounded,
          title: 'Stock availability validation',
          subtitle: s.stockValidationEnabled ? 'An item cannot be billed unless the stock covers it' : 'Items can be billed even when stock has run out',
          value: s.stockValidationEnabled,
          onChanged: enabled ? (v) => GarageSettings.update(stockValidationEnabled: v) : null,
        ),
        // Publishing the shared rate card is an operator action; the Cloud Function refuses others.
        if (enabled && AuthService.isOperator)
          Row(children: [
            const IconBadge(Icons.cloud_upload_rounded, color: AppColors.muted, size: 36),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Master Data', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('Publish the service rate card and vehicle list to the cloud', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
            ),
            _publishing
                ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                : TextButton(onPressed: _publish, child: const Text('Publish')),
          ]),
        Row(children: [
          const IconBadge(Icons.email_rounded, color: AppColors.muted, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Garage Owner Email', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text(GarageSession.ownerContactEmail.isEmpty ? 'Not set during registration' : GarageSession.ownerContactEmail,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
          if (GarageSession.ownerContactEmail.isNotEmpty)
            IconButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: GarageSession.ownerContactEmail));
                _toast('Owner email copied');
              },
              icon: const Icon(Icons.copy_rounded, size: 17, color: AppColors.indigo),
            ),
        ]),
      ], 14)),
    );
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile(this.icon, this.color, this.label, this.onTap);

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          IconBadge(icon, color: color, size: 38),
          const SizedBox(width: 10),
          Expanded(child: Text(label, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppColors.ink))),
        ]),
      );
}
