import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/invoice.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import 'common.dart';

/// One job card in a list: status accent, plate, customer and vehicle, item count and total.
class JobTile extends StatelessWidget {
  const JobTile({super.key, required this.job, required this.onTap, this.compact = false});

  final JobCard job;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.forStatus(job.status);
    final items = parseInvoiceItems(job.tasks, job.materials).length;
    final vehicle = [job.vehicleMake, job.vehicleModel].where((s) => s.isNotEmpty).join(' ');
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: 5,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      job.vehiclePlate.isEmpty ? 'NO PLATE' : job.vehiclePlate,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 0.8),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusPill(job.status),
                  const Spacer(),
                  Text(money(job.totalAmount),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.ink)),
                ]),
                const SizedBox(height: 8),
                Text(
                  job.customerName.isEmpty ? 'Walk-in Customer' : job.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.inkSoft),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (vehicle.isNotEmpty) vehicle else if (job.vehicleName.isNotEmpty) job.vehicleName,
                    '$items ${t('jobs.items')}',
                  ].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                if (!compact) ...[
                  const SizedBox(height: 8),
                  Row(children: [
                    const Icon(Icons.receipt_rounded, size: 13, color: AppColors.faint),
                    const SizedBox(width: 4),
                    Text(invoiceRef(job), style: const TextStyle(fontSize: 11, color: AppColors.faint, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 12),
                    const Icon(Icons.schedule_rounded, size: 13, color: AppColors.faint),
                    const SizedBox(width: 4),
                    Text(shortDate(job.creationTime), style: const TextStyle(fontSize: 11, color: AppColors.faint, fontWeight: FontWeight.w600)),
                    if (job.mechanicName.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      const Icon(Icons.engineering_rounded, size: 13, color: AppColors.faint),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(job.mechanicName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: AppColors.faint, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ]),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
