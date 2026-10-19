import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';
import '../widgets/job_tile.dart';
import 'home_shell.dart';

/// Job cards by status: Open / Completed / Closed / All Jobs, filtered by the top-bar search.
class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key, required this.actions, required this.search, this.initialFilter = 'Open'});

  final ShellActions actions;
  final String search;
  final String initialFilter;

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  static const _filters = ['Open', 'Completed', 'Closed', 'All Jobs'];
  late String _filter = _filters.contains(widget.initialFilter) ? widget.initialFilter : 'Open';

  String _label(String f) => switch (f) {
        'Open' => t('jobs.open'),
        'Completed' => t('jobs.completed'),
        'Closed' => t('jobs.closedTab'),
        _ => t('jobs.all'),
      };

  bool _matchesStatus(JobCard j) => switch (_filter) {
        'Open' => j.status.toUpperCase() == 'OPEN',
        'Completed' => j.status.toUpperCase() == 'COMPLETED',
        'Closed' => j.status.toUpperCase() == 'CLOSED',
        _ => true,
      };

  bool _matchesSearch(JobCard j) {
    final q = widget.search.trim().toLowerCase();
    if (q.isEmpty) return true;
    return j.customerName.toLowerCase().contains(q) ||
        j.vehicleName.toLowerCase().contains(q) ||
        j.vehiclePlate.toLowerCase().contains(q) ||
        j.customerPhone.contains(q) ||
        j.invoiceNumber.toLowerCase().contains(q);
  }

  int _count(List<JobCard> jobs, String f) => switch (f) {
        'Open' => jobs.where((j) => j.status.toUpperCase() == 'OPEN').length,
        'Completed' => jobs.where((j) => j.status.toUpperCase() == 'COMPLETED').length,
        'Closed' => jobs.where((j) => j.status.toUpperCase() == 'CLOSED').length,
        _ => jobs.length,
      };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final searched = store.jobCards.where(_matchesSearch).toList();
    final visible = searched.where(_matchesStatus).toList();

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
        child: Row(children: [
          Text(t('jobs.title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.ink)),
          const SizedBox(width: 8),
          Pill('${visible.length}', color: AppColors.indigo, background: AppColors.indigoSoft),
          const Spacer(),
          FilledButton.icon(
            onPressed: () => widget.actions.newJob(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(t('job.newTitle')),
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 0, 8),
        child: ChoiceChips<String>(
          options: _filters,
          selected: _filter,
          onSelected: (f) => setState(() => _filter = f),
          labelFor: (f) => '${_label(f)} · ${_count(searched, f)}',
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: store.syncWithCloud,
          child: visible.isEmpty
              ? ListView(children: [
                  const SizedBox(height: 40),
                  EmptyState(
                    icon: Icons.garage_rounded,
                    title: widget.search.isNotEmpty
                        ? 'No jobs match "${widget.search}"'
                        : 'No ${_label(_filter)} Job Cards found.',
                    subtitle: t('jobs.createHint'),
                  ),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => JobTile(job: visible[i], onTap: () => widget.actions.openInvoice(visible[i])),
                ),
        ),
      ),
    ]);
  }
}
