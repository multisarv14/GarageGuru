import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/permissions.dart';
import '../../data/session.dart';
import '../../i18n/strings.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';
import '../widgets/contact.dart';
import '../widgets/forms.dart';
import 'home_shell.dart';

/// Client profiles (with linked job history) and wash memberships.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key, required this.actions, required this.search});

  final ShellActions actions;
  final String search;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  bool _profiles = true;

  bool _match(String q, List<String> fields) => fields.any((f) => f.toLowerCase().contains(q));

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final user = GarageSession.currentUser;
    final canCreate = user.can(AppModule.customers, PermissionAction.create);
    final canDelete = user.can(AppModule.customers, PermissionAction.delete);
    final q = widget.search.trim().toLowerCase();
    final profiles = q.isEmpty
        ? store.customers
        : store.customers.where((c) => _match(q, [c.name, c.phone, c.vehiclePlate, c.vehicleName, c.clientId])).toList();
    final memberships = q.isEmpty
        ? store.memberships
        : store.memberships.where((m) => _match(q, [m.customerName, m.customerPhone, m.membershipType])).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              heroTag: 'customers-fab',
              onPressed: () => _profiles ? showAddCustomerSheet(context) : showAddMembershipSheet(context),
              icon: Icon(_profiles ? Icons.person_add_alt_1_rounded : Icons.card_membership_rounded),
              label: Text(_profiles ? 'Add Client' : 'Add Plan'),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('cust.title'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.ink)),
                const SizedBox(height: 2),
                Row(children: [
                  Container(width: 7, height: 7, decoration: const BoxDecoration(color: AppColors.emerald, shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  const Text('Garage Cloud Network Active', style: TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w600)),
                ]),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, icon: const Icon(Icons.badge_rounded, size: 18), label: Text('${t('cust.profiles')} (${store.customers.length})')),
              ButtonSegment(value: false, icon: const Icon(Icons.local_car_wash_rounded, size: 18), label: Text('${t('cust.memberships')} (${store.memberships.length})')),
            ],
            selected: {_profiles},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _profiles = s.first),
          ),
        ),
        Expanded(
          child: _profiles
              ? (profiles.isEmpty
                  ? EmptyState(icon: Icons.people_outline_rounded, title: t('cust.none'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 96),
                      itemCount: profiles.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _ProfileCard(
                        profile: profiles[i],
                        jobs: _linkedJobs(profiles[i], store.jobCards),
                        canDelete: canDelete,
                        onOpenJob: widget.actions.openInvoice,
                      ),
                    ))
              : (memberships.isEmpty
                  ? EmptyState(icon: Icons.local_car_wash_outlined, title: t('cust.noMemberships'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 96),
                      itemCount: memberships.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _MembershipCard(member: memberships[i], canDelete: canDelete),
                    )),
        ),
      ]),
    );
  }

  List<JobCard> _linkedJobs(CustomerProfile p, List<JobCard> jobs) {
    final phone = digitsOnly(p.phone);
    final plate = p.vehiclePlate.trim().toLowerCase();
    return jobs.where((j) {
      return j.customerName.toLowerCase() == p.name.toLowerCase() ||
          (phone.isNotEmpty && digitsOnly(j.customerPhone).contains(phone)) ||
          (plate.isNotEmpty && j.vehiclePlate.toLowerCase() == plate);
    }).toList();
  }
}

class _ProfileCard extends StatefulWidget {
  const _ProfileCard({required this.profile, required this.jobs, required this.canDelete, required this.onOpenJob});

  final CustomerProfile profile;
  final List<JobCard> jobs;
  final bool canDelete;
  final void Function(JobCard) onOpenJob;

  @override
  State<_ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends State<_ProfileCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final spent = widget.jobs.fold<double>(0, (s, j) => s + j.totalAmount);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          InitialsAvatar(initials(p.name), size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
              Text([p.phone, if (p.email.isNotEmpty) p.email].join(' • '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
              if (p.clientId.isNotEmpty) ...[
                const SizedBox(height: 4),
                Pill('ID ${p.clientId}', color: AppColors.indigo, background: AppColors.indigoSoft),
              ],
            ]),
          ),
          if (widget.canDelete)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.faint, size: 20),
              onPressed: () async {
                final ok = await confirmDialog(context,
                    title: 'Delete client?', message: '${p.name} will be removed from your client list.', confirmLabel: 'Delete', destructive: true);
                if (ok && context.mounted) await context.read<GarageStore>().deleteCustomerProfile(p.id);
              },
            ),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: AppColors.canvas, borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            const Icon(Icons.directions_car_rounded, size: 16, color: AppColors.indigo),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                [p.vehicleName, if (p.vehiclePlate.isNotEmpty) '(${p.vehiclePlate})'].where((s) => s.isNotEmpty).join(' '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.inkSoft),
              ),
            ),
            Text('Spent: ${money(spent)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.emeraldDark)),
          ]),
        ),
        if (p.address.isNotEmpty || p.notes.isNotEmpty) ...[
          const SizedBox(height: 6),
          if (p.address.isNotEmpty) Text('Address: ${p.address}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          if (p.notes.isNotEmpty) Text('Note: ${p.notes}', style: const TextStyle(fontSize: 11, color: AppColors.charcoal, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => callPhone(context, p.phone),
              icon: const Icon(Icons.call_rounded, size: 16),
              label: const Text('Call'),
              style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: () => openWhatsApp(
                context,
                p.phone,
                'Hello ${p.name}, greetings from ${GarageSession.garageName.isEmpty ? 'Garage Guru' : GarageSession.garageName} '
                'regarding your vehicle ${p.vehicleName} (${p.vehiclePlate}).',
                copiedPrefix: 'Copied link: ',
              ),
              icon: const Icon(Icons.send_rounded, size: 16),
              label: const Text('WhatsApp'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A), visualDensity: VisualDensity.compact),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(_expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
              label: Text('History (${widget.jobs.length})'),
              style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 6)),
            ),
          ),
        ]),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: !_expanded
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Linked Service History', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.indigo)),
                    const SizedBox(height: 6),
                    if (widget.jobs.isEmpty)
                      const Text('No job cards found for this customer.', style: TextStyle(fontSize: 11.5, color: AppColors.muted))
                    else
                      for (final j in widget.jobs)
                        InkWell(
                          onTap: () => widget.onOpenJob(j),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('Job #${j.id} - ${j.vehicleName}',
                                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                  Text('${dateLabel(j.creationTime)} • ${j.status}', style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                                ]),
                              ),
                              Text(money2(j.totalAmount), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                              const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.faint),
                            ]),
                          ),
                        ),
                  ]),
                ),
        ),
      ]),
    );
  }
}

class _MembershipCard extends StatelessWidget {
  const _MembershipCard({required this.member, required this.canDelete});

  final ServiceMembership member;
  final bool canDelete;

  @override
  Widget build(BuildContext context) {
    final m = member;
    final limit = m.monthlyWashLimit <= 0 ? 1 : m.monthlyWashLimit;
    final progress = (m.washesUsed / limit).clamp(0.0, 1.0);
    final exhausted = m.washesUsed >= m.monthlyWashLimit;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconBadge(Icons.local_car_wash_rounded, color: Color(0xFF8B5CF6), size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.customerName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
              Text(m.customerPhone, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ]),
          ),
          Pill(m.membershipType.toUpperCase(), color: const Color(0xFF7C3AED), background: const Color(0xFFF3E8FF)),
          if (canDelete)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, size: 20, color: AppColors.faint),
              onSelected: (_) async {
                final ok = await confirmDialog(context,
                    title: 'Delete membership?', message: '${m.customerName}\'s ${m.membershipType} plan will be removed.', confirmLabel: 'Delete', destructive: true);
                if (ok && context.mounted) await context.read<GarageStore>().deleteMembership(m.id);
              },
              itemBuilder: (_) => const [PopupMenuItem(value: 'delete', child: Text('Delete plan'))],
            ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Text('${m.washesUsed} / ${m.monthlyWashLimit} Used',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: exhausted ? AppColors.red : AppColors.ink)),
          const Spacer(),
          Text('Auto Renew: ${m.renewalDate}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: AppColors.lineSoft,
            color: exhausted ? AppColors.red : const Color(0xFF8B5CF6),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          m.pendingBalance > 0
              ? Text('Balance: ${money2(m.pendingBalance)}', style: const TextStyle(fontSize: 12, color: AppColors.red, fontWeight: FontWeight.w800))
              : const Text('Fully Paid', style: TextStyle(fontSize: 12, color: AppColors.emeraldDark, fontWeight: FontWeight.w800)),
          const Spacer(),
          IconButton(
            tooltip: 'WhatsApp',
            onPressed: () => openWhatsApp(context, m.customerPhone,
                'Hello ${m.customerName}, your wash membership (${m.membershipType}) status: ${m.washesUsed}/${m.monthlyWashLimit} washes used.'),
            icon: const Icon(Icons.chat_rounded, color: Color(0xFF16A34A)),
          ),
          FilledButton.icon(
            onPressed: () async {
              await context.read<GarageStore>().recordMembershipWash(m);
              if (context.mounted) showToast(context, 'Wash logged for ${m.customerName}');
            },
            icon: const Icon(Icons.add_task_rounded, size: 17),
            label: const Text('Log Wash'),
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
        ]),
      ]),
    );
  }
}
