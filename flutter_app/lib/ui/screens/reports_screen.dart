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
import 'home_shell.dart';

enum ReportPeriod {
  today('Today', 'rep.today'),
  week('7 Days', 'rep.week'),
  month('This Month', 'rep.month'),
  all('All Time', 'rep.allTime');

  const ReportPeriod(this.label, this.key);

  final String label;
  final String key;

  /// Epoch millis the period starts at; 0 means everything.
  int startMillis([DateTime? now]) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    return switch (this) {
      ReportPeriod.today => today.millisecondsSinceEpoch,
      ReportPeriod.week => DateTime(today.year, today.month, today.day - 6).millisecondsSinceEpoch,
      ReportPeriod.month => DateTime(today.year, today.month).millisecondsSinceEpoch,
      ReportPeriod.all => 0,
    };
  }
}

class ReportFigures {
  ReportFigures({
    this.income = 0,
    this.expense = 0,
    this.jobsCreated = 0,
    this.jobsCompleted = 0,
    this.jobsClosed = 0,
    this.invoiced = 0,
    this.labour = 0,
    this.parts = 0,
    this.taxes = 0,
    this.byPaymentMode = const [],
    this.byCategory = const [],
    this.topCustomers = const [],
    this.stockValue = 0,
    this.lowStockCount = 0,
    this.membershipDues = 0,
    this.activeMemberships = 0,
  });

  final double income;
  final double expense;
  final int jobsCreated;
  final int jobsCompleted;
  final int jobsClosed;
  final double invoiced;
  final double labour;
  final double parts;
  final double taxes;
  final List<(String, double)> byPaymentMode;
  final List<(String, double)> byCategory;
  final List<(String, double)> topCustomers;
  final double stockValue;
  final int lowStockCount;
  final double membershipDues;
  final int activeMemberships;

  double get net => income - expense;
}

List<(String, double)> _grouped<T>(Iterable<T> rows, String Function(T) key, double Function(T) value) {
  final totals = <String, double>{};
  for (final r in rows) {
    final k = key(r).trim().isEmpty ? 'Other' : key(r);
    totals[k] = (totals[k] ?? 0) + value(r);
  }
  return totals.entries.map((e) => (e.key, e.value)).toList()..sort((a, b) => b.$2.compareTo(a.$2));
}

/// Everything here comes from the same tables the other tabs read, so the numbers always agree.
ReportFigures buildReport(
  ReportPeriod period,
  List<JobCard> jobs,
  List<CashItem> cash,
  List<InventoryItem> inventory,
  List<ServiceMembership> memberships,
) {
  final from = period.startMillis();
  final cashIn = cash.where((c) => c.timestamp >= from).toList();
  final jobsIn = jobs.where((j) => j.creationTime >= from).toList();
  final incomeRows = cashIn.where((c) => c.type == 'INCOME');
  double sum<T>(Iterable<T> rows, double Function(T) f) => rows.fold(0, (s, r) => s + f(r));
  return ReportFigures(
    income: sum(incomeRows, (c) => c.amount),
    expense: sum(cashIn.where((c) => c.type == 'EXPENSE'), (c) => c.amount),
    jobsCreated: jobsIn.length,
    jobsCompleted: jobsIn.where((j) => j.status.toUpperCase() == 'COMPLETED').length,
    jobsClosed: jobsIn.where((j) => j.status.toUpperCase() == 'CLOSED').length,
    invoiced: sum(jobsIn, (j) => j.totalAmount),
    labour: sum(jobsIn, (j) => j.serviceCharges),
    parts: sum(jobsIn, (j) => j.partsCharges),
    taxes: sum(jobsIn, (j) => j.taxes),
    byPaymentMode: _grouped(incomeRows, (c) => c.paymentMode, (c) => c.amount),
    byCategory: _grouped(incomeRows, (c) => c.category, (c) => c.amount),
    topCustomers: _grouped(jobsIn.where((j) => j.customerName.trim().isNotEmpty), (j) => j.customerName, (j) => j.totalAmount)
        .where((e) => e.$2 > 0)
        .take(5)
        .toList(),
    stockValue: sum(inventory.where((i) => i.tracksStock), (i) => i.quantity * i.unitPrice),
    // Services are never counted, so they are never "low".
    lowStockCount: inventory.where((i) => i.tracksStock && i.quantity <= i.minStockAlert).length,
    membershipDues: sum(memberships, (m) => m.pendingBalance),
    activeMemberships: memberships.length,
  );
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.actions});

  final ShellActions actions;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.month;

  @override
  void initState() {
    super.initState();
    // Pull the latest cloud state on open, so entries made on another device show up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<GarageStore>().syncWithCloud();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final canSee = GarageSession.currentUser.canView(AppModule.reports);
    final f = buildReport(_period, store.jobCards, store.cashItems, store.inventory, store.memberships);

    return RefreshIndicator(
      onRefresh: store.syncWithCloud,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: spaced([
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('rep.title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.ink)),
                Text(store.isSyncing ? t('rep.syncing') : t('rep.subtitle'),
                    style: TextStyle(fontSize: 12, color: store.isSyncing ? AppColors.indigo : AppColors.muted)),
              ]),
            ),
            if (store.isSyncing) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          ]),
          ChoiceChips<ReportPeriod>(
            options: ReportPeriod.values,
            selected: _period,
            onSelected: (p) => setState(() => _period = p),
            labelFor: (p) => t(p.key),
          ),
          if (!canSee)
            AppCard(
              child: EmptyState(icon: Icons.lock_rounded, title: t('dash.restricted')),
            )
          else ...[
            _NetCard(figures: f, period: _period),
            _Card(
              title: t('rep.jobCards'),
              child: Column(children: [
                Row(children: [
                  _CountTile('${f.jobsCreated}', t('rep.created'), AppColors.blue),
                  const SizedBox(width: 8),
                  _CountTile('${f.jobsCompleted}', t('dash.done'), AppColors.emerald),
                  const SizedBox(width: 8),
                  _CountTile('${f.jobsClosed}', t('dash.closed'), AppColors.charcoal),
                ]),
                const SizedBox(height: 12),
                _StatRow(t('rep.totalInvoiced'), money(f.invoiced), bold: true),
                _StatRow(t('rep.labour'), money(f.labour)),
                _StatRow(t('rep.parts'), money(f.parts)),
                _StatRow(t('rep.tax'), money(f.taxes)),
              ]),
            ),
            if (f.byPaymentMode.isNotEmpty) _BarsCard(title: t('rep.byPaymentMode'), rows: f.byPaymentMode, color: AppColors.indigo),
            if (f.byCategory.isNotEmpty) _BarsCard(title: t('rep.byCategory'), rows: f.byCategory, color: AppColors.emerald),
            if (f.topCustomers.isNotEmpty)
              _Card(
                title: t('rep.topCustomers'),
                child: Column(children: [
                  for (final (i, (name, amount)) in f.topCustomers.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: i == 0 ? AppColors.amberSoft : AppColors.lineSoft,
                          child: Text('${i + 1}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: i == 0 ? AppColors.amberDark : AppColors.muted)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                        Text(money(amount), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                ]),
              ),
            _Card(
              title: t('rep.stockSubs'),
              child: Column(children: [
                _StatRow(t('rep.stockValue'), money(f.stockValue), bold: true),
                _StatRow(t('rep.belowAlert'), '${f.lowStockCount}', color: f.lowStockCount > 0 ? AppColors.red : AppColors.emeraldDark),
                _StatRow(t('rep.activeMemberships'), '${f.activeMemberships}'),
                _StatRow(t('rep.duesPending'), money(f.membershipDues), color: f.membershipDues > 0 ? AppColors.red : null),
              ]),
            ),
            if (f.jobsCreated == 0 && f.income == 0 && f.expense == 0)
              AppCard(
                child: EmptyState(
                  icon: Icons.insights_rounded,
                  title: 'No activity in ${_period.label.toLowerCase()}',
                  subtitle: 'Create a job card or log a cash entry to see it here.',
                ),
              ),
          ],
        ]),
      ),
    );
  }
}

class _NetCard extends StatelessWidget {
  const _NetCard({required this.figures, required this.period});

  final ReportFigures figures;
  final ReportPeriod period;

  @override
  Widget build(BuildContext context) {
    Widget mini(String label, String value, Color accent) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFC7D2FE))),
              FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: accent))),
            ]),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${t('rep.netFor')} ${t(period.key).toUpperCase()}',
            style: const TextStyle(color: Color(0xFFC7D2FE), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
        const SizedBox(height: 6),
        Text(money(figures.net),
            style: TextStyle(color: figures.net < 0 ? const Color(0xFFFCA5A5) : Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Row(children: [
          mini(t('cash.income'), money(figures.income), const Color(0xFF34D399)),
          const SizedBox(width: 10),
          mini(t('cash.expense'), money(figures.expense), const Color(0xFFFCA5A5)),
        ]),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: AppColors.faint, letterSpacing: 0.8)),
          const SizedBox(height: 10),
          child,
        ]),
      );
}

class _CountTile extends StatelessWidget {
  const _CountTile(this.value, this.label, this.color);

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
            Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white.withValues(alpha: 0.85))),
          ]),
        ),
      );
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.label, this.value, {this.bold = false, this.color});

  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.muted))),
          Text(value,
              style: TextStyle(fontSize: bold ? 14.5 : 13, fontWeight: bold ? FontWeight.w900 : FontWeight.w700, color: color ?? AppColors.inkSoft)),
        ]),
      );
}

class _BarsCard extends StatelessWidget {
  const _BarsCard({required this.title, required this.rows, required this.color});

  final String title;
  final List<(String, double)> rows;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final top = rows.isEmpty ? 0.0 : rows.first.$2;
    return _Card(
      title: title,
      child: Column(children: [
        for (final (label, amount) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft))),
                Text(money(amount), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: top > 0 ? amount / top : 0,
                  minHeight: 7,
                  backgroundColor: AppColors.lineSoft,
                  color: color,
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}
