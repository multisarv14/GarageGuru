import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/catalogue.dart';
import '../../data/invoice.dart';
import '../../data/models.dart';
import '../../data/permissions.dart';
import '../../data/session.dart';
import '../../data/settings.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';

/// New Job Card — two steps on one page (customer & vehicle, then job details).
///
/// Both steps' state lives here, so going back to fix a plate number keeps the services already
/// chosen.
class NewJobScreen extends StatefulWidget {
  const NewJobScreen({super.key, this.initialJob});

  final JobCard? initialJob;

  @override
  State<NewJobScreen> createState() => _NewJobScreenState();
}

class _NewJobScreenState extends State<NewJobScreen> {
  int _step = 1;
  bool _saving = false;
  String _error = '';

  late final _mobile = TextEditingController(text: widget.initialJob?.customerPhone ?? '');
  late final _name = TextEditingController(text: widget.initialJob?.customerName ?? '');
  late final _serial = TextEditingController(text: widget.initialJob?.customerSerial ?? '');
  late final _plate = TextEditingController(text: widget.initialJob?.vehiclePlate ?? '');
  late final _km = TextEditingController(text: widget.initialJob?.vehicleKm ?? '');
  late final _fuel = TextEditingController(text: widget.initialJob?.vehicleFuel ?? '');
  late final _complaints = TextEditingController(text: widget.initialJob?.symptoms ?? '');
  final _remarks = TextEditingController();
  bool _useSerial = false;

  late String _type = widget.initialJob?.vehicleType ?? '';
  late String _brand = widget.initialJob?.vehicleMake ?? '';
  late String _model = widget.initialJob?.vehicleModel ?? '';
  late String _variant = widget.initialJob?.vehicleVariant ?? '';

  final Set<String> _services = {};
  String _mechanic = GarageSession.currentUser.name;
  int _expectedDelivery = 0;

  @override
  void dispose() {
    for (final c in [_mobile, _name, _serial, _plate, _km, _fuel, _complaints, _remarks]) {
      c.dispose();
    }
    super.dispose();
  }

  List<(String, double)> _serviceOptions(List<InventoryItem> inventory) {
    final master = inventory.where((i) => i.isService).map((i) => (i.name, i.unitPrice)).toList()
      ..sort((a, b) => a.$1.compareTo(b.$1));
    if (master.isNotEmpty) return master;
    return VehicleCatalogue.services(GarageSettings.current.servicingType).map((e) => (e.title, e.price)).toList();
  }

  String _validateStep1() {
    if (digitsOnly(_mobile.text).length < 10) return 'Enter a valid 10-digit mobile number';
    if (!_useSerial && _name.text.trim().isEmpty) return 'Customer name is required, or switch to a serial number';
    if (_useSerial && _serial.text.trim().isEmpty) return 'Enter the customer serial number';
    if (_type.isEmpty) return 'Select the vehicle type';
    if (_brand.isEmpty) return 'Select the vehicle brand';
    if (_model.isEmpty) return 'Select the vehicle model';
    if (_plate.text.trim().isEmpty) return 'Vehicle number is required';
    return '';
  }

  String _validateStep2() {
    if (_services.isEmpty) return 'Select at least one service';
    if (_complaints.text.trim().isEmpty) return 'Job complaints are required';
    if (_mechanic.isEmpty) return 'Assign a mechanic';
    return '';
  }

  void _goStep2() {
    final problem = _validateStep1();
    setState(() {
      _error = problem;
      if (problem.isEmpty) _step = 2;
    });
  }

  void _back() {
    if (_step == 2) {
      setState(() {
        _step = 1;
        _error = '';
      });
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _create(List<(String, double)> options) async {
    final problem = _validateStep2();
    if (problem.isNotEmpty) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _error = '';
      _saving = true;
    });
    final descriptive = [_brand, _model, _variant].where((s) => s.isNotEmpty).join(' ');
    // Each service carries the price it was offered at, so a workshop's own ₹800 wash is not
    // re-priced from the built-in catalogue on the invoice.
    final tasks = [
      for (final title in _services)
        for (final o in options.where((o) => o.$1 == title).take(1)) formatInvoiceItem(title, 1, o.$2),
    ].join(',');
    await context.read<GarageStore>().addJobCard(JobCard(
          customerName: _useSerial ? 'Customer #${_serial.text.trim()}' : _name.text.trim(),
          customerSerial: _useSerial ? _serial.text.trim() : '',
          customerPhone: _mobile.text.trim(),
          vehicleName: '$_type: $descriptive',
          vehiclePlate: _plate.text.trim().toUpperCase(),
          symptoms: _complaints.text.trim(),
          status: 'OPEN',
          tasks: tasks,
          vehicleType: _type,
          vehicleMake: _brand,
          vehicleModel: _model,
          vehicleVariant: _variant,
          vehicleKm: _km.text.trim(),
          vehicleFuel: _fuel.text.trim(),
          mechanicName: _mechanic,
          expectedDelivery: _expectedDelivery,
          customerRemarks: _remarks.text.trim(),
        ));
    if (!mounted) return;
    showToast(context, 'Job card created');
    Navigator.pop(context);
  }

  Future<void> _pickDelivery() async {
    final now = DateTime.now();
    final initial = _expectedDelivery > 0 ? DateTime.fromMillisecondsSinceEpoch(_expectedDelivery) : now;
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      initialDate: initial.isBefore(now) ? now : initial,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return;
    setState(() => _expectedDelivery =
        DateTime(date.year, date.month, date.day, time.hour, time.minute).millisecondsSinceEpoch);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final options = _serviceOptions(store.inventory);
    final usingFallback = !store.inventory.any((i) => i.isService);

    return PopScope(
      canPop: _step == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: _back),
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('New Job Card', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            Text(_step == 1 ? 'Step 1 of 2 • Customer & Vehicle' : 'Step 2 of 2 • Job Details',
                style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
          ]),
          actions: [IconButton(icon: const Icon(Icons.close_rounded, color: AppColors.muted), onPressed: () => Navigator.pop(context))],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(52),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(children: [
                Expanded(
                  child: _StepChip(
                    number: '1',
                    label: 'Customer & Vehicle',
                    active: _step == 1,
                    done: _step > 1,
                    onTap: () => setState(() {
                      _step = 1;
                      _error = '';
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _StepChip(number: '2', label: 'Job Details', active: _step == 2, done: false, onTap: _goStep2)),
              ]),
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(
                key: ValueKey(_step),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: spaced(_step == 1 ? _stepOne() : _stepTwo(options, usingFallback)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FormError(_error),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Color(0x140F172A), blurRadius: 16, offset: Offset(0, -4))],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(children: [
                Expanded(child: OutlinedButton(onPressed: _back, child: Text(_step == 2 ? 'Back' : 'Cancel'))),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: _step == 1
                      ? FilledButton.icon(
                          onPressed: _goStep2,
                          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                          label: const Text('Continue'),
                        )
                      : BusyButton(
                          label: 'Create Job Card',
                          icon: Icons.check_circle_rounded,
                          busy: _saving,
                          onPressed: () => _create(options),
                        ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  void _clearError() {
    if (_error.isNotEmpty) setState(() => _error = '');
  }

  List<Widget> _stepOne() {
    final types = VehicleMasterStore.vehicleTypes(GarageSettings.current.servicingType);
    final brands = _type.isEmpty ? <String>[] : VehicleMasterStore.brandsFor(_type);
    final models = _brand.isEmpty ? <String>[] : VehicleMasterStore.modelsFor(_type, _brand);
    final variants = _model.isEmpty ? <String>[] : VehicleMasterStore.variantsFor(_type, _brand, _model);
    return [
      const SectionLabel('CUSTOMER', icon: Icons.person_outline_rounded),
      AppTextField(
        controller: _mobile,
        label: 'Mobile Number *',
        icon: Icons.phone_rounded,
        keyboardType: TextInputType.phone,
        digitsOnly: true,
        maxLength: 10,
        onChanged: (_) => _clearError(),
      ),
      if (!_useSerial)
        AppTextField(
          controller: _name,
          label: 'Customer Name *',
          icon: Icons.badge_rounded,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => _clearError(),
        )
      else
        AppTextField(controller: _serial, label: 'Customer Serial Number *', icon: Icons.tag_rounded, onChanged: (_) => _clearError()),
      CheckboxListTile(
        value: _useSerial,
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: (v) => setState(() {
          _useSerial = v ?? false;
          _error = '';
        }),
        title: const Text('Name not available — use a serial number instead', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
      ),
      const SectionLabel('VEHICLE', icon: Icons.directions_car_outlined),
      AppDropdown(
        label: 'Vehicle Type *',
        icon: Icons.category_rounded,
        options: types,
        value: _type,
        onChanged: (v) => setState(() {
          _type = v;
          _error = '';
          // A stale brand or model is dropped the moment it stops being offered.
          if (_brand.isNotEmpty && !VehicleMasterStore.brandsFor(v).contains(_brand)) {
            _brand = '';
            _model = '';
            _variant = '';
          }
        }),
      ),
      AppDropdown(
        label: 'Vehicle Brand *',
        icon: Icons.local_offer_rounded,
        options: brands,
        value: _brand,
        disabledHint: _type.isEmpty ? 'Choose a vehicle type first' : null,
        onChanged: (v) => setState(() {
          _brand = v;
          _error = '';
          if (_model.isNotEmpty && !VehicleMasterStore.modelsFor(_type, v).contains(_model)) {
            _model = '';
            _variant = '';
          }
        }),
      ),
      AppDropdown(
        label: 'Vehicle Model *',
        icon: Icons.two_wheeler_rounded,
        options: models,
        value: _model,
        disabledHint: _brand.isEmpty ? 'Choose a brand first' : null,
        onChanged: (v) => setState(() {
          _model = v;
          _error = '';
          if (_variant.isNotEmpty && !VehicleMasterStore.variantsFor(_type, _brand, v).contains(_variant)) _variant = '';
        }),
      ),
      AppDropdown(
        label: 'Vehicle Variant',
        icon: Icons.tune_rounded,
        options: variants,
        value: _variant,
        disabledHint: _model.isEmpty ? 'Choose a model first' : null,
        onChanged: (v) => setState(() => _variant = v),
      ),
      AppTextField(
        controller: _plate,
        label: 'Vehicle Number *',
        icon: Icons.confirmation_number_rounded,
        textCapitalization: TextCapitalization.characters,
        onChanged: (_) => _clearError(),
      ),
      Row(children: [
        Expanded(child: AppTextField(controller: _km, label: 'Odometer Reading', icon: Icons.speed_rounded, digitsOnly: true)),
        const SizedBox(width: 10),
        Expanded(
          child: AppTextField(controller: _fuel, label: 'Fuel Level (%)', icon: Icons.local_gas_station_rounded, digitsOnly: true, maxLength: 3),
        ),
      ]),
    ];
  }

  List<Widget> _stepTwo(List<(String, double)> options, bool usingFallback) {
    final user = GarageSession.currentUser;
    final canReassign = user.can(AppModule.jobCards, PermissionAction.edit);
    final members = context.read<GarageStore>().teamMembers.where((m) => m.isActive).map((m) => m.name).toList();
    final mechanicOptions = members.isEmpty ? [user.name] : members;
    return [
      const SectionLabel('SERVICES', icon: Icons.build_outlined),
      if (usingFallback)
        const NoticeBanner('No services in your Service Master yet — showing the standard list. '
            'Add your own under Stock → Add Service.'),
      Text(
        'Services * — ${_services.length} selected',
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _services.isEmpty ? AppColors.muted : AppColors.indigo),
      ),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        shadow: false,
        borderColor: AppColors.line,
        child: Column(children: [
          for (final (title, price) in options)
            CheckboxListTile(
              dense: true,
              value: _services.contains(title),
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (_) => setState(() {
                _services.contains(title) ? _services.remove(title) : _services.add(title);
                _error = '';
              }),
              title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, color: AppColors.ink)),
              secondary: Text(money(price), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.muted, fontSize: 12.5)),
            ),
        ]),
      ),
      const SectionLabel('JOB DETAILS', icon: Icons.assignment_outlined),
      AppTextField(controller: _complaints, label: 'Job Complaints *', maxLines: 5, minLines: 3, onChanged: (_) => _clearError()),
      AppDropdown(
        label: 'Mechanic *',
        icon: Icons.engineering_rounded,
        options: mechanicOptions,
        value: _mechanic,
        disabledHint: canReassign ? null : 'Assigned to you — you cannot reassign this',
        onChanged: (v) => setState(() {
          _mechanic = v;
          _error = '';
        }),
      ),
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _pickDelivery,
        child: InputDecorator(
          isEmpty: _expectedDelivery == 0,
          decoration: InputDecoration(
            labelText: 'Expected Delivery Date & Time',
            prefixIcon: const Icon(Icons.event_rounded),
            suffixIcon: _expectedDelivery == 0
                ? null
                : IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => setState(() => _expectedDelivery = 0)),
          ),
          child: Text(
            _expectedDelivery == 0
                ? ''
                : DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.fromMillisecondsSinceEpoch(_expectedDelivery)),
            style: const TextStyle(fontSize: 14.5),
          ),
        ),
      ),
      AppTextField(controller: _remarks, label: 'Customer Remarks', maxLines: 4, minLines: 2),
    ];
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({required this.number, required this.label, required this.active, required this.done, required this.onTap});

  final String number;
  final String label;
  final bool active;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active || done ? AppColors.indigo : AppColors.faint;
    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.indigoSoft : Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: active ? AppColors.indigo : AppColors.line),
        ),
        child: Row(children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: color,
            child: done
                ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                : Text(number, style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: active ? AppColors.indigo : AppColors.muted)),
          ),
        ]),
      ),
    );
  }
}
