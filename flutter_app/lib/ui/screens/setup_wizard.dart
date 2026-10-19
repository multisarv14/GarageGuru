import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/invoice.dart';
import '../../data/logo_store.dart';
import '../../data/session.dart';
import '../../data/settings.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/logo_actions.dart';

/// First-run workshop setup in five steps: servicing type, address, GST, invoicing, logo.
///
/// Finishing or skipping both mark setup done, so it never reappears; anything left out shows on
/// the Account Settings checklist instead.
class SetupWizard extends StatefulWidget {
  const SetupWizard({super.key});

  @override
  State<SetupWizard> createState() => _SetupWizardState();
}

class _SetupWizardState extends State<SetupWizard> {
  static const _total = 5;
  int _step = 1;
  String _error = '';
  bool _uploading = false;

  final SettingsSnapshot _initial = GarageSettings.current;
  late ServicingType _servicing = _initial.servicingType;
  late final _address = TextEditingController(text: _initial.address);
  late bool _gst = _initial.gstApplicable;
  late final _gstin = TextEditingController(text: _initial.gstin);
  late final _cgst = TextEditingController(text: trimmedPercent(_initial.cgstPercent));
  late final _sgst = TextEditingController(text: trimmedPercent(_initial.sgstPercent));
  late final _prefix = TextEditingController(
      text: _initial.invoicePrefix.isNotEmpty ? _initial.invoicePrefix : GarageSettings.garageCodeFor(GarageSession.garageName));
  late final _start = TextEditingController(text: '${_initial.invoiceStartNumber}');
  late bool _stockValidation = _initial.stockValidationEnabled;
  late bool _showVehicle = _initial.showVehicleOnInvoice;

  @override
  void initState() {
    super.initState();
    // A workshop that registered offline still has no Client ID; ask again on the way in.
    if (_initial.clientId.isEmpty) GarageSettings.ensureClientId(GarageSession.garageName);
  }

  @override
  void dispose() {
    for (final c in [_address, _gstin, _cgst, _sgst, _prefix, _start]) {
      c.dispose();
    }
    super.dispose();
  }

  /// [servicingAnswered] is false only when skipped from step one, so the checklist does not
  /// claim a servicing choice the owner never made.
  void _commit({required bool complete, bool servicingAnswered = true}) {
    GarageSettings.update(
      servicingType: _servicing,
      servicingTypeChosen: GarageSettings.current.servicingTypeChosen || servicingAnswered,
      address: _address.text.trim(),
      gstin: _gstin.text.trim().toUpperCase(),
      gstApplicable: _gst,
      cgstPercent: (double.tryParse(_cgst.text) ?? 0).clamp(0, 100).toDouble(),
      sgstPercent: (double.tryParse(_sgst.text) ?? 0).clamp(0, 100).toDouble(),
      invoicePrefix: _prefix.text.trim().toUpperCase(),
      invoiceStartNumber: (int.tryParse(_start.text) ?? 1001) < 1 ? 1 : (int.tryParse(_start.text) ?? 1001),
      stockValidationEnabled: _stockValidation,
      showVehicleOnInvoice: _showVehicle,
      setupCompleted: complete,
    );
  }

  String _validate() {
    switch (_step) {
      case 3:
        if (!_gst) return '';
        if (_gstin.text.trim().isEmpty) return 'GSTIN is required when GST is applicable';
        if (!GarageSettings.isValidGstin(_gstin.text)) return 'That GSTIN does not look valid (e.g. 27ABCDE1234F1Z5)';
        if ((double.tryParse(_cgst.text) ?? 0) + (double.tryParse(_sgst.text) ?? 0) <= 0) return 'Enter the CGST and SGST percentages';
        return '';
      case 4:
        if (_prefix.text.trim().isEmpty) return 'Invoice prefix code is required';
        if ((int.tryParse(_start.text) ?? 0) <= 0) return 'Invoice start number must be a positive number';
        return '';
      default:
        return '';
    }
  }

  void _next() {
    final problem = _validate();
    if (problem.isNotEmpty) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _error = '');
    if (_step < _total) {
      _commit(complete: false);
      setState(() => _step++);
    } else {
      _commit(complete: true);
      showToast(context, 'Workshop setup saved');
      Navigator.pop(context);
    }
  }

  void _skip() {
    _commit(complete: true, servicingAnswered: false);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final owner = GarageSession.ownerName.isEmpty ? 'Owner' : GarageSession.ownerName;
    final garage = GarageSession.garageName.isEmpty ? 'your workshop' : GarageSession.garageName;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 1) setState(() => _step--);
      },
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: Column(children: [
          Container(
            decoration: const BoxDecoration(gradient: AppColors.heroGradient),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const GarageLogoMark(size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Welcome, $owner', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                        Text('Set up $garage • Step $_step of $_total', style: const TextStyle(color: Color(0xFFC7D2FE), fontSize: 12)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: _step / _total),
                      duration: const Duration(milliseconds: 300),
                      builder: (_, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 6,
                        backgroundColor: Colors.white.withValues(alpha: 0.18),
                        color: const Color(0xFF34D399),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(_body())),
                  ),
                ),
                const SizedBox(height: 12),
                FormError(_error),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Color(0x140F172A), blurRadius: 16, offset: Offset(0, -4))],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: _step > 1
                        ? OutlinedButton(
                            onPressed: () => setState(() {
                              _error = '';
                              _step--;
                            }),
                            child: const Text('Back'),
                          )
                        : TextButton(onPressed: _skip, child: const Text('Skip for now')),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(onPressed: _next, child: Text(_step < _total ? 'Continue' : 'Finish Setup')),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _title(String title, String subtitle) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.ink)),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(fontSize: 13, color: AppColors.muted, height: 1.35)),
      ]);

  Widget _option({required bool selected, required VoidCallback onTap, required Widget child}) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.indigoSoft : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? AppColors.indigo : AppColors.line, width: selected ? 1.6 : 1),
          ),
          child: child,
        ),
      );

  List<Widget> _body() {
    switch (_step) {
      case 1:
        return [
          _title('Garage Servicing For *',
              'This sets up your vehicle master, services, spare parts, oils, job cards and stock for the right kind of vehicle.'),
          for (final o in ServicingType.values)
            _option(
              selected: _servicing == o,
              onTap: () => setState(() => _servicing = o),
              child: Row(children: [
                Icon(
                  switch (o) {
                    ServicingType.twoWheeler => Icons.two_wheeler_rounded,
                    ServicingType.fourWheeler => Icons.directions_car_rounded,
                    ServicingType.both => Icons.garage_rounded,
                  },
                  color: _servicing == o ? AppColors.indigo : AppColors.muted,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(o.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5))),
                Icon(_servicing == o ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: _servicing == o ? AppColors.indigo : AppColors.faint),
              ]),
            ),
          const Text('You can change this later from Account Settings.', style: TextStyle(fontSize: 12, color: AppColors.faint)),
        ];
      case 2:
        return [
          _title('Where is your garage?', 'This address is printed at the top of invoice you hand a customer'),
          AppTextField(controller: _address, label: 'Garage Address', hint: 'Shop no, street, area, city, PIN', maxLines: 4, minLines: 3),
          ValueListenableBuilder<SettingsSnapshot>(
            valueListenable: GarageSettings.state,
            builder: (_, s, _) => Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.indigoSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.indigoChip)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('YOUR CLIENT ID', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF6366F1), letterSpacing: 0.8)),
                const SizedBox(height: 4),
                Text(s.clientId.isEmpty ? 'Generating…' : s.clientId,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.indigoDark)),
                const SizedBox(height: 4),
                Text(
                  s.clientId.isEmpty
                      ? 'Your ID is being issued and will appear here shortly.'
                      : 'System generated. Quote this when you contact support — it also prints on your invoices.',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                ),
              ]),
            ),
          ),
        ];
      case 3:
        final bad = _gstin.text.isNotEmpty && !GarageSettings.isValidGstin(_gstin.text);
        final total = (double.tryParse(_cgst.text) ?? 0) + (double.tryParse(_sgst.text) ?? 0);
        return [
          _title('GST details', 'Answer No if your workshop is not GST registered — invoices will then carry no tax line at all.'),
          const Text('GST Applicable', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          Row(children: [
            for (final (value, label) in [(true, 'Yes'), (false, 'No')]) ...[
              Expanded(
                child: _option(
                  selected: _gst == value,
                  onTap: () => setState(() {
                    _gst = value;
                    _error = '';
                  }),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(_gst == value ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                        size: 20, color: _gst == value ? AppColors.indigo : AppColors.faint),
                    const SizedBox(width: 8),
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
              if (value) const SizedBox(width: 10),
            ],
          ]),
          if (_gst) ...[
            AppTextField(
              controller: _gstin,
              label: 'GSTIN *',
              hint: '27ABCDE1234F1Z5',
              maxLength: 15,
              textCapitalization: TextCapitalization.characters,
              errorText: bad ? '15 characters, e.g. 27ABCDE1234F1Z5' : null,
              helperText: 'Required — GST is applicable',
              onChanged: (v) {
                final up = v.toUpperCase();
                if (up != v) _gstin.value = _gstin.value.copyWith(text: up);
                setState(() => _error = '');
              },
            ),
            Row(children: [
              Expanded(child: AppTextField(controller: _cgst, label: 'CGST %', decimal: true, onChanged: (_) => setState(() => _error = ''))),
              const SizedBox(width: 10),
              Expanded(child: AppTextField(controller: _sgst, label: 'SGST %', decimal: true, onChanged: (_) => setState(() => _error = ''))),
            ]),
            Text('Total GST charged on a bill: ${trimmedPercent(total)}%', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.indigo)),
          ],
        ];
      case 4:
        final start = int.tryParse(_start.text) ?? 1001;
        return [
          _title('How should invoices be numbered?', 'Each job card gets the next number in this series, and a number is never reused.'),
          Row(children: [
            Expanded(
              child: AppTextField(
                controller: _prefix,
                label: 'Invoice Prefix Code *',
                hint: 'SG',
                textCapitalization: TextCapitalization.characters,
                onChanged: (v) {
                  final up = v.toUpperCase();
                  if (up != v) _prefix.value = _prefix.value.copyWith(text: up);
                  setState(() => _error = '');
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(controller: _start, label: 'Start From *', hint: '1001', digitsOnly: true, onChanged: (_) => setState(() => _error = ''))),
          ]),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.indigoSoft, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('YOUR FIRST INVOICE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF6366F1), letterSpacing: 0.8)),
              Text('${_prefix.text.trim()}${_start.text.isEmpty ? '1001' : _start.text}',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.indigoDark)),
              Text('Next will be ${_prefix.text.trim()}${start + 1}', style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ]),
          ),
          SwitchRow(
            icon: Icons.inventory_2_rounded,
            title: 'Stock availability validation',
            subtitle: _stockValidation ? 'Block billing an item the stock cannot cover' : 'Allow billing even when stock has run out',
            value: _stockValidation,
            onChanged: (v) => setState(() => _stockValidation = v),
          ),
          SwitchRow(
            icon: Icons.directions_car_rounded,
            title: 'Vehicle details on invoice',
            subtitle: _showVehicle ? 'Print make, model, odometer and fuel' : 'Print the registration plate only',
            value: _showVehicle,
            onChanged: (v) => setState(() => _showVehicle = v),
          ),
        ];
      default:
        return [
          _title('Add your garage logo', 'Printed on every invoice. Leave it out and the Garage Guru logo is used instead.'),
          ValueListenableBuilder<Uint8List?>(
            valueListenable: GarageLogoStore.logo,
            builder: (context, logo, _) {
              final hasLogo = logo != null && logo.isNotEmpty;
              return Column(children: [
                Stack(alignment: Alignment.center, children: [
                  const GarageLogoMark(size: 120, radius: 30),
                  if (_uploading) const CircularProgressIndicator(),
                ]),
                const SizedBox(height: 10),
                Text(hasLogo ? 'Your logo — this is what customers will see' : 'Default Garage Guru logo in use',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.charcoal)),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FilledButton.icon(
                    onPressed: _uploading
                        ? null
                        : () async {
                            setState(() => _uploading = true);
                            await pickAndUploadLogo(context, successPrefix: 'Logo uploaded');
                            if (mounted) setState(() => _uploading = false);
                          },
                    icon: const Icon(Icons.cloud_upload_rounded),
                    label: Text(hasLogo ? 'Replace Logo' : 'Upload Logo'),
                  ),
                  if (hasLogo) ...[
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () => removeLogo(context),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Remove Logo'),
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
                    ),
                  ],
                ]),
                const SizedBox(height: 8),
                const Text('PNG, JPG or WEBP • up to ${GarageLogoStore.maxUploadBytes ~/ 1024} KB after compression',
                    style: TextStyle(fontSize: 11.5, color: AppColors.faint)),
              ]);
            },
          ),
          const NoticeBanner("Next you'll land on Account Settings, where anything still outstanding is listed so you can finish it off.",
              color: AppColors.indigo, background: AppColors.indigoSoft, icon: Icons.checklist_rounded),
        ];
    }
  }
}
