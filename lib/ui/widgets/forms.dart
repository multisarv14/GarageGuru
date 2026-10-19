import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/garage_store.dart';
import 'common.dart';

/// Renewal one month from today, as the `yyyy-MM-dd` string memberships store.
String defaultRenewalDate() {
  final now = DateTime.now();
  return DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month + 1, now.day));
}

/// New wash membership: name, phone, tier (Basic Wash 4 / Gold Tier 8 / Premium Sub 12), limit.
Future<void> showAddMembershipSheet(BuildContext context) =>
    showAppSheet(context, (_) => const _MembershipSheet());

class _MembershipSheet extends StatefulWidget {
  const _MembershipSheet();

  @override
  State<_MembershipSheet> createState() => _MembershipSheetState();
}

class _MembershipSheetState extends State<_MembershipSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _limit = TextEditingController(text: '4');
  final _tier = TextEditingController(text: 'Basic Wash');
  String _error = '';

  static const _tiers = {'Basic Wash': 4, 'Gold Tier': 8, 'Premium Sub': 12};

  @override
  void dispose() {
    for (final c in [_name, _phone, _limit, _tier]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(() => _error = 'Client name and phone are required');
      return;
    }
    final store = context.read<GarageStore>();
    await store.addMembership(ServiceMembership(
      customerName: _name.text.trim(),
      customerPhone: _phone.text.trim(),
      membershipType: _tier.text.trim().isEmpty ? 'Basic Wash' : _tier.text.trim(),
      monthlyWashLimit: int.tryParse(_limit.text) ?? 4,
      renewalDate: defaultRenewalDate(),
    ));
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, 'Membership plan added');
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: 'New Wash Membership',
      subtitle: 'Monthly wash plan for a regular customer',
      actions: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.card_membership_rounded), label: const Text('Save Plan')),
      children: [
        AppTextField(controller: _name, label: 'Client Name *', icon: Icons.person_rounded, textCapitalization: TextCapitalization.words),
        AppTextField(controller: _phone, label: 'Phone Number *', icon: Icons.phone_rounded, keyboardType: TextInputType.phone, hint: '+91 ...'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in _tiers.entries)
            ChoiceChip(
              label: Text('${e.key} • ${e.value}'),
              selected: _tier.text == e.key,
              onSelected: (_) => setState(() {
                _tier.text = e.key;
                _limit.text = '${e.value}';
              }),
            ),
        ]),
        AppTextField(controller: _tier, label: 'Plan Name', icon: Icons.workspace_premium_rounded, onChanged: (_) => setState(() {})),
        AppTextField(controller: _limit, label: 'Wash Visits Limit Count', icon: Icons.local_car_wash_rounded, digitsOnly: true),
        FormError(_error),
      ],
    );
  }
}

/// New client profile. Name and phone are required; a `CL-0001` code is minted on save.
Future<void> showAddCustomerSheet(BuildContext context) => showAppSheet(context, (_) => const _CustomerSheet());

class _CustomerSheet extends StatefulWidget {
  const _CustomerSheet();

  @override
  State<_CustomerSheet> createState() => _CustomerSheetState();
}

class _CustomerSheetState extends State<_CustomerSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _vehicle = TextEditingController();
  final _plate = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  String _error = '';

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _vehicle, _plate, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(() => _error = 'Name and phone are required');
      return;
    }
    await context.read<GarageStore>().addCustomerProfile(CustomerProfile(
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          vehicleName: _vehicle.text.trim(),
          vehiclePlate: _plate.text.trim().toUpperCase(),
          address: _address.text.trim(),
          notes: _notes.text.trim(),
        ));
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, 'Saved customer profile!');
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: 'Add Client Profile',
      subtitle: 'A Client ID is assigned automatically',
      actions: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Save Profile')),
      children: [
        AppTextField(controller: _name, label: 'Full Name *', icon: Icons.person_rounded, textCapitalization: TextCapitalization.words),
        AppTextField(controller: _phone, label: 'Phone Number *', icon: Icons.phone_rounded, keyboardType: TextInputType.phone),
        AppTextField(controller: _email, label: 'Email', icon: Icons.alternate_email_rounded, keyboardType: TextInputType.emailAddress),
        Row(children: [
          Expanded(child: AppTextField(controller: _vehicle, label: 'Vehicle', icon: Icons.two_wheeler_rounded)),
          const SizedBox(width: 10),
          Expanded(child: AppTextField(controller: _plate, label: 'Plate No.', textCapitalization: TextCapitalization.characters)),
        ]),
        AppTextField(controller: _address, label: 'Address', icon: Icons.home_rounded, maxLines: 2),
        AppTextField(controller: _notes, label: 'Notes', icon: Icons.sticky_note_2_rounded, maxLines: 3),
        FormError(_error),
      ],
    );
  }
}

/// Walk-in payment straight into the cashbook as Cash income.
Future<void> showQuickBillSheet(BuildContext context) => showAppSheet(context, (_) => const _QuickBillSheet());

class _QuickBillSheet extends StatefulWidget {
  const _QuickBillSheet();

  @override
  State<_QuickBillSheet> createState() => _QuickBillSheetState();
}

class _QuickBillSheetState extends State<_QuickBillSheet> {
  final _amount = TextEditingController();
  final _category = TextEditingController(text: 'Quick Service Charge');
  final _desc = TextEditingController(text: 'Walk-in client payment logged');
  String _error = '';

  @override
  void dispose() {
    for (final c in [_amount, _category, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero');
      return;
    }
    await context.read<GarageStore>().addCashItem(CashItem(
          type: 'INCOME',
          amount: amount,
          category: _category.text.trim().isEmpty ? 'Quick Service Charge' : _category.text.trim(),
          paymentMode: 'Cash',
          description: _desc.text.trim(),
        ));
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, 'Quick bill of ${money(amount)} recorded');
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: 'Quick Bill',
      subtitle: 'Record a walk-in payment straight to the cashbook',
      actions: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.receipt_long_rounded), label: const Text('Record Payment')),
      children: [
        AppTextField(
          controller: _amount,
          label: 'Bill Amount (INR / ₹)',
          icon: Icons.currency_rupee_rounded,
          decimal: true,
          autofocus: true,
          onChanged: (_) => setState(() => _error = ''),
        ),
        AppTextField(controller: _category, label: 'Category (e.g. Service, Parts)', icon: Icons.category_rounded),
        AppTextField(controller: _desc, label: 'Description', icon: Icons.notes_rounded),
        FormError(_error),
        const Text('Saved as Cash income.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
      ],
    );
  }
}
