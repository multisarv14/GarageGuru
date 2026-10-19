import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/session.dart';
import '../../i18n/strings.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';
import '../widgets/contact.dart';

/// OVERDUE at or past the due day, DUE_SOON within three days, otherwise UPCOMING.
String alertStatusFor(int daysLeft) => daysLeft <= 0 ? 'OVERDUE' : (daysLeft <= 3 ? 'DUE_SOON' : 'UPCOMING');

/// Days left counted from today rather than frozen at creation, when the due date is readable.
int liveDaysLeft(ServiceAlert a) {
  final due = DateTime.tryParse(a.dueDateString);
  if (due == null) return a.dueDaysLeft;
  final now = DateTime.now();
  return DateTime(due.year, due.month, due.day).difference(DateTime(now.year, now.month, now.day)).inDays;
}

/// Service interval reminders, with a one-tap route into a prefilled job card.
class ServiceAlertsScreen extends StatelessWidget {
  const ServiceAlertsScreen({super.key, required this.onCreateJob});

  final void Function(JobCard prefill) onCreateJob;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final alerts = [...store.serviceAlerts]..sort((a, b) {
        final sa = a.status == 'SERVICED' ? 1 : 0;
        final sb = b.status == 'SERVICED' ? 1 : 0;
        if (sa != sb) return sa - sb;
        return liveDaysLeft(a).compareTo(liveDaysLeft(b));
      });
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('rem.title'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          Text('${store.pendingAlertCount} pending • ${alerts.length} total', style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
        ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAppSheet(context, (_) => const _AddAlertSheet()),
        icon: const Icon(Icons.add_alert_rounded),
        label: Text(t('rem.newAlert')),
      ),
      body: alerts.isEmpty
          ? EmptyState(icon: Icons.notifications_none_rounded, title: t('rem.none'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              itemCount: alerts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _AlertCard(alert: alerts[i], onCreateJob: onCreateJob),
            ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.onCreateJob});

  final ServiceAlert alert;
  final void Function(JobCard) onCreateJob;

  @override
  Widget build(BuildContext context) {
    final a = alert;
    final days = liveDaysLeft(a);
    final serviced = a.status == 'SERVICED' || a.status == 'COMPLETED';
    final status = serviced ? 'SERVICED' : alertStatusFor(days);
    final (color, label) = switch (status) {
      'OVERDUE' => (AppColors.red, 'OVERDUE'),
      'DUE_SOON' => (AppColors.amber, 'DUE SOON'),
      'SERVICED' => (AppColors.emerald, 'SERVICED'),
      _ => (AppColors.blue, 'UPCOMING'),
    };
    final garage = GarageSession.garageName.isEmpty ? 'Garage Guru' : GarageSession.garageName;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Pill(label, color: color, background: color.withValues(alpha: 0.12)),
          const SizedBox(width: 8),
          Text(a.vehiclePlate.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: AppColors.inkSoft)),
          const Spacer(),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.faint),
            onPressed: () async {
              final ok = await confirmDialog(context,
                  title: 'Delete alert?', message: '${a.serviceType} for ${a.vehiclePlate} will be removed.', confirmLabel: 'Delete', destructive: true);
              if (ok && context.mounted) await context.read<GarageStore>().deleteServiceAlert(a.id);
            },
          ),
        ]),
        const SizedBox(height: 4),
        Text(a.serviceType, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
        const SizedBox(height: 2),
        Text('Customer: ${a.customerName} (${a.customerPhone})', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        Text(
          'Interval: ${a.intervalKm} KM • Due: ${a.dueDateString} (${days < 0 ? '${-days} days late' : '$days days left'})',
          style: const TextStyle(fontSize: 12, color: AppColors.charcoal, fontWeight: FontWeight.w600),
        ),
        if (a.reminderNotes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('Note: ${a.reminderNotes}', style: const TextStyle(fontSize: 11.5, color: AppColors.faint)),
          ),
        const SizedBox(height: 10),
        Row(children: [
          if (!serviced) ...[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  await context.read<GarageStore>().updateServiceAlertStatus(a.id, 'SERVICED');
                  if (context.mounted) showToast(context, 'Marked ${a.serviceType} as Serviced!');
                },
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Serviced'),
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: AppColors.emeraldDark),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: FilledButton.icon(
              onPressed: () => openWhatsApp(
                context,
                a.customerPhone,
                'Hello ${a.customerName}, your vehicle (${a.vehiclePlate}) is due for ${a.serviceType}. Date: ${a.dueDateString}. Please visit $garage!',
                copiedPrefix: 'Reminder copied: ',
              ),
              icon: const Icon(Icons.send_rounded, size: 16),
              label: const Text('Remind'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A), visualDensity: VisualDensity.compact),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: () => onCreateJob(JobCard(
                customerName: a.customerName,
                customerPhone: a.customerPhone,
                vehicleName: 'Routine Care: ${a.serviceType}',
                vehiclePlate: a.vehiclePlate,
                symptoms: 'Scheduled interval alert: ${a.serviceType}',
                status: 'OPEN',
              )),
              icon: const Icon(Icons.add_card_rounded, size: 16),
              label: const Text('Job Card'),
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _Contact {
  const _Contact(this.name, this.phone, this.plate);

  final String name;
  final String phone;
  final String plate;
}

class _AddAlertSheet extends StatefulWidget {
  const _AddAlertSheet();

  @override
  State<_AddAlertSheet> createState() => _AddAlertSheetState();
}

class _AddAlertSheetState extends State<_AddAlertSheet> {
  String _name = '';
  String _picked = '';
  final _phone = TextEditingController();
  final _plate = TextEditingController();
  final _type = TextEditingController(text: 'Engine Oil & Filter Service');
  final _km = TextEditingController(text: '5000');
  final _days = TextEditingController(text: '7');
  final _notes = TextEditingController(text: 'Routine maintenance interval');
  String _error = '';

  @override
  void dispose() {
    for (final c in [_phone, _plate, _type, _km, _days, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Reminders are for someone already on the books, so the customer is picked, not retyped.
  List<_Contact> _contacts(GarageStore store) {
    final seen = <String>{};
    final out = <_Contact>[];
    for (final c in [
      ...store.customers.map((c) => _Contact(c.name, c.phone, c.vehiclePlate)),
      ...store.jobCards.map((j) => _Contact(j.customerName, j.customerPhone, j.vehiclePlate)),
    ]) {
      if (c.name.trim().isEmpty) continue;
      if (seen.add('${c.name.toLowerCase()}|${c.plate.toLowerCase()}')) out.add(c);
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  Future<void> _save() async {
    if (_name.trim().isEmpty || _plate.text.trim().isEmpty) {
      setState(() => _error = 'Pick a customer and enter the vehicle plate');
      return;
    }
    final days = int.tryParse(_days.text.trim()) ?? 7;
    final due = DateTime.now().add(Duration(days: days));
    await context.read<GarageStore>().addServiceAlert(ServiceAlert(
          customerName: _name,
          customerPhone: _phone.text.trim(),
          vehiclePlate: _plate.text.trim().toUpperCase(),
          serviceType: _type.text.trim(),
          intervalKm: int.tryParse(_km.text.trim()) ?? 5000,
          dueDaysLeft: days,
          dueDateString: DateFormat('yyyy-MM-dd').format(due),
          status: alertStatusFor(days),
          reminderNotes: _notes.text.trim(),
        ));
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, 'Service alert saved');
  }

  @override
  Widget build(BuildContext context) {
    final contacts = _contacts(context.watch<GarageStore>());
    return SheetScaffold(
      title: t('rem.newTitle'),
      actions: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_rounded), label: Text(t('rem.save'))),
      children: [
        if (contacts.isEmpty)
          NoticeBanner(t('rem.noCustomers'))
        else
          AppDropdown(
            label: t('rem.customer'),
            icon: Icons.person_rounded,
            options: [for (final c in contacts) c.plate.isEmpty ? c.name : '${c.name} • ${c.plate}'],
            value: _picked,
            onChanged: (picked) {
              final c = contacts.firstWhere((c) => (c.plate.isEmpty ? c.name : '${c.name} • ${c.plate}') == picked);
              setState(() {
                _picked = picked;
                _name = c.name;
                _phone.text = c.phone;
                if (c.plate.isNotEmpty) _plate.text = c.plate;
                _error = '';
              });
            },
          ),
        AppTextField(controller: _phone, label: t('rem.customerPhone'), icon: Icons.phone_rounded, keyboardType: TextInputType.phone),
        AppTextField(controller: _plate, label: t('rem.plate'), icon: Icons.confirmation_number_rounded, textCapitalization: TextCapitalization.characters),
        AppTextField(controller: _type, label: t('rem.serviceType'), icon: Icons.build_rounded),
        Row(children: [
          Expanded(child: AppTextField(controller: _km, label: t('rem.intervalKm'), digitsOnly: true)),
          const SizedBox(width: 10),
          Expanded(child: AppTextField(controller: _days, label: t('rem.dueDays'), digitsOnly: true)),
        ]),
        AppTextField(controller: _notes, label: t('rem.notes'), maxLines: 2),
        FormError(_error),
      ],
    );
  }
}
