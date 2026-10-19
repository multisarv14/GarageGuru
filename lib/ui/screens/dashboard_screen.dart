import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/permissions.dart';
import '../../data/session.dart';
import '../../i18n/strings.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/job_tile.dart';
import 'home_shell.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.actions});

  final ShellActions actions;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final user = GarageSession.currentUser;
    final jobs = store.jobCards;
    final open = jobs.where((j) => j.status == 'OPEN').length;
    final completed = jobs.where((j) => j.status == 'COMPLETED').length;
    final closed = jobs.where((j) => j.status == 'CLOSED').length;
    final income = store.cashItems.where((c) => c.type == 'INCOME').fold<double>(0, (s, c) => s + c.amount);
    final expense = store.cashItems.where((c) => c.type == 'EXPENSE').fold<double>(0, (s, c) => s + c.amount);
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month).millisecondsSinceEpoch;
    final monthIncome = store.cashItems
        .where((c) => c.type == 'INCOME' && c.timestamp >= monthStart)
        .fold<double>(0, (s, c) => s + c.amount);
    final today = DateTime(now.year, now.month, now.day);
    final expiring = store.memberships.where((m) {
      final d = DateTime.tryParse(m.renewalDate);
      if (d == null) return false;
      final days = d.difference(today).inDays;
      return days >= 0 && days <= 3;
    }).length;
    final lowStock = store.inventory.where((i) => i.tracksStock && i.quantity <= i.minStockAlert).toList();
    final canSeeFinancials = user.canView(AppModule.reports);

    return RefreshIndicator(
      onRefresh: store.syncWithCloud,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          _Greeting(name: user.name, syncing: store.isSyncing),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: _ActionButton(
                label: t('dash.newJob'),
                icon: Icons.add_circle_rounded,
                filled: true,
                onTap: () => actions.newJob(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActionButton(
                label: t('dash.billing'),
                icon: Icons.receipt_long_rounded,
                filled: false,
                onTap: () => showQuickBillSheet(context),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _CountCard(count: open, label: t('dash.active'), color: AppColors.blue, icon: Icons.build_circle_rounded, onTap: () => actions.goTab('jobs:Open'))),
            const SizedBox(width: 10),
            Expanded(child: _CountCard(count: completed, label: t('dash.done'), color: AppColors.emerald, icon: Icons.check_circle_rounded, onTap: () => actions.goTab('jobs:Completed'))),
            const SizedBox(width: 10),
            Expanded(child: _CountCard(count: closed, label: t('dash.closed'), color: AppColors.charcoal, icon: Icons.lock_rounded, onTap: () => actions.goTab('jobs:Closed'))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            _QuickAction(icon: Icons.inventory_2_rounded, color: AppColors.emerald, label: t('dash.stock'), onTap: () => actions.goTab('system')),
            _QuickAction(icon: Icons.account_balance_wallet_rounded, color: AppColors.red, label: t('dash.cash'), onTap: () => actions.goTab('cashbook')),
            _QuickAction(icon: Icons.insights_rounded, color: AppColors.indigo, label: t('dash.reports'), onTap: () => actions.goTab('reports')),
            _QuickAction(icon: Icons.people_alt_rounded, color: AppColors.blue, label: t('dash.clients'), onTap: () => actions.goTab('customers')),
          ]),
          const SizedBox(height: 16),
          _RevenueCard(net: income - expense, income: income, expense: expense, restricted: !canSeeFinancials, month: now),
          const SizedBox(height: 16),
          SectionLabel(
            t('dash.servicePlans'),
            trailing: TextButton.icon(
              onPressed: () => showAddMembershipSheet(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(t('dash.plan')),
            ),
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.9,
            children: [
              _StatTile(icon: Icons.groups_rounded, color: const Color(0xFF8B5CF6), title: t('dash.activeSubs'), value: '${store.memberships.length}', subtitle: t('dash.totalCustomers')),
              _StatTile(icon: Icons.event_rounded, color: AppColors.amber, title: t('dash.expiringSoon'), value: '$expiring', subtitle: t('dash.next3Days')),
              _StatTile(icon: Icons.schedule_rounded, color: AppColors.emerald, title: t('dash.todaysLoad'), value: '$open', subtitle: t('dash.scheduled')),
              _StatTile(
                icon: Icons.payments_rounded,
                color: const Color(0xFF3B82F6),
                title: t('dash.subRevenue'),
                value: canSeeFinancials ? money(monthIncome) : '—',
                subtitle: t('dash.thisMonth'),
              ),
            ],
          ),
          if (lowStock.isNotEmpty) ...[
            const SizedBox(height: 16),
            _LowStockCard(items: [for (final i in lowStock) (i.name, i.quantity)], onTap: () => actions.goTab('system')),
          ],
          const SizedBox(height: 16),
          SectionLabel(
            t('dash.recentJobs'),
            trailing: jobs.isEmpty
                ? null
                : TextButton(onPressed: () => actions.goTab('jobs:All Jobs'), child: Text(t('action.viewAll'))),
          ),
          const SizedBox(height: 6),
          if (jobs.isEmpty)
            AppCard(
              child: EmptyState(
                icon: Icons.assignment_rounded,
                title: t('jobs.none'),
                subtitle: t('jobs.createHint'),
                action: FilledButton.icon(
                  onPressed: () => actions.newJob(),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(t('job.newTitle')),
                ),
              ),
            )
          else
            ...jobs.take(6).map((j) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: JobTile(job: j, compact: true, onTap: () => actions.openInvoice(j)),
                )),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.name, required this.syncing});

  final String name;
  final bool syncing;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greet = hour < 12
        ? tl('Good morning', 'सुप्रभात', 'सुप्रभात')
        : hour < 17
            ? tl('Good afternoon', 'नमस्कार', 'नमस्कार')
            : tl('Good evening', 'शुभ संध्या', 'शुभ संध्याकाळ');
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$greet, ${name.split(' ').first} 👋',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.ink)),
          const SizedBox(height: 2),
          Text(DateFormat('EEEE, d MMMM').format(DateTime.now()),
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w500)),
        ]),
      ),
      if (syncing)
        const Pill('SYNCING', color: AppColors.indigo, icon: Icons.cloud_sync_rounded)
      else
        const Pill('SYNCED', color: AppColors.emeraldDark, icon: Icons.cloud_done_rounded),
    ]);
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.icon, required this.filled, required this.onTap});

  final String label;
  final IconData icon;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 52,
        decoration: BoxDecoration(
          gradient: filled ? AppColors.brandGradient : null,
          color: filled ? null : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: filled ? null : Border.all(color: AppColors.indigo, width: 1.4),
          boxShadow: filled ? const [BoxShadow(color: Color(0x404F46E5), blurRadius: 14, offset: Offset(0, 6))] : null,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: filled ? Colors.white : AppColors.indigo, size: 20),
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                  color: filled ? Colors.white : AppColors.indigo,
                  fontWeight: FontWeight.w900,
                  fontSize: 13.5,
                  letterSpacing: 0.4,
                )),
          ]),
        ),
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({required this.count, required this.label, required this.color, required this.icon, required this.onTap});

  final int count;
  final String label;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 86,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color, Color.lerp(color, Colors.black, 0.18)!],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 5))],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Stack(children: [
            Positioned(right: -8, bottom: -10, child: Icon(icon, size: 58, color: Colors.white.withValues(alpha: 0.14))),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(label,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
                Text('$count', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, height: 1)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.color, required this.label, required this.onTap});

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: 12),
          onTap: onTap,
          child: Column(children: [
            IconBadge(icon, color: color, size: 42),
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.charcoal, letterSpacing: 0.3)),
          ]),
        ),
      ),
    );
  }
}

class _RevenueCard extends StatelessWidget {
  const _RevenueCard({required this.net, required this.income, required this.expense, required this.restricted, required this.month});

  final double net;
  final double income;
  final double expense;
  final bool restricted;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x401E1B4B), blurRadius: 20, offset: Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(t('dash.totalRevenue'),
              style: const TextStyle(color: Color(0xFFC7D2FE), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
          const Spacer(),
          Pill(DateFormat('MMMM').format(month).toUpperCase(), color: Colors.white, background: Colors.white.withValues(alpha: 0.14)),
        ]),
        const SizedBox(height: 8),
        if (restricted)
          Row(children: [
            const Icon(Icons.lock_rounded, color: Colors.white70, size: 18),
            const SizedBox(width: 8),
            Text(t('dash.restricted'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ])
        else ...[
          Text(money2(net), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
          Text(t('dash.combinedIncome'), style: const TextStyle(color: Color(0xFFA5B4FC), fontSize: 11, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _MiniStat(label: t('cash.income'), value: money(income), color: const Color(0xFF34D399), icon: Icons.south_west_rounded)),
            const SizedBox(width: 10),
            Expanded(child: _MiniStat(label: t('cash.expense'), value: money(expense), color: const Color(0xFFFCA5A5), icon: Icons.north_east_rounded)),
          ]),
        ],
      ]),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.color, required this.icon});

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: Color(0xFFC7D2FE), fontSize: 9.5, fontWeight: FontWeight.w800)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w900)),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon, required this.color, required this.title, required this.value, required this.subtitle});

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        IconBadge(icon, color: color, size: 38),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppColors.faint, letterSpacing: 0.4)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.ink)),
            ),
            Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9, color: AppColors.muted, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }
}

class _LowStockCard extends StatelessWidget {
  const _LowStockCard({required this.items, required this.onTap});

  final List<(String, int)> items;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: const Color(0xFFFEF2F2),
      borderColor: AppColors.redSoft,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.red, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(t('dash.lowStock'),
                style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.red, fontSize: 12.5, letterSpacing: 0.5)),
          ),
          Pill('${items.length}', color: AppColors.red, background: Colors.white),
        ]),
        const SizedBox(height: 10),
        for (final (name, qty) in items.take(5))
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(
                child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              Text('$qty left', style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800, fontSize: 12)),
            ]),
          ),
        if (items.length > 5)
          Text('+${items.length - 5} more', style: const TextStyle(color: AppColors.red, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
