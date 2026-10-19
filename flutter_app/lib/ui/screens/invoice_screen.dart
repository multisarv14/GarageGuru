import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/catalogue.dart';
import '../../data/invoice.dart';
import '../../data/invoice_pdf.dart';
import '../../data/models.dart';
import '../../data/permissions.dart';
import '../../data/session.dart';
import '../../data/settings.dart';
import '../../i18n/strings.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';
import '../widgets/contact.dart';
import '../widgets/logo.dart';

/// The bill for one job card: items, totals, the status flow and PDF output.
///
/// It always re-reads the job from the store, so every add, edit or status change shows at once.
class InvoiceScreen extends StatefulWidget {
  const InvoiceScreen({super.key, required this.jobId, this.onPaidAndClosed});

  final int jobId;
  final VoidCallback? onPaidAndClosed;

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// A closed bill is read-only until the owner deliberately unlocks it for correction.
  bool _closedUnlocked = false;
  bool _busy = false;

  GarageStore get _store => context.read<GarageStore>();

  JobCard? get _job => _store.jobById(widget.jobId);

  String _clientCode(JobCard job, List<CustomerProfile> customers) {
    final phone = digitsOnly(job.customerPhone);
    for (final c in customers) {
      if ((c.phone.isNotEmpty && digitsOnly(c.phone) == phone) || c.name.toLowerCase() == job.customerName.toLowerCase()) {
        return c.clientId;
      }
    }
    return '';
  }

  /// The stock row a bill line came from, if the workshop carries it. Services have no shelf.
  InventoryItem? _stockRowFor(String name) {
    final key = name.trim().toLowerCase();
    for (final i in _store.inventory) {
      if (i.tracksStock && i.name.trim().toLowerCase() == key) return i;
    }
    return null;
  }

  List<String> _entries(String raw) => raw.trim().isEmpty ? <String>[] : raw.split(',');

  Future<void> _persist(JobCard updated) => _store.saveJobCard(updated);

  Future<void> _applyItems(JobCard job, String tasks, String materials) =>
      _persist(recalculatedJob(job, tasks: tasks, materials: materials));

  /// Adds one line; a stock-backed line takes its units off the shelf, and with stock validation
  /// on, a quantity the shelf cannot cover is refused rather than billed.
  Future<bool> _addLine(String name, int qty, double unitPrice, {required bool isService, required bool fromStock}) async {
    final job = _job;
    if (job == null) return false;
    final stockRow = fromStock ? _stockRowFor(name) : null;
    if (stockRow != null && GarageSettings.current.stockValidationEnabled && stockRow.quantity < qty) {
      showToast(context, 'Only ${stockRow.quantity} of ${stockRow.name} in stock — cannot add $qty', long: true);
      return false;
    }
    final entry = formatInvoiceItem(name, qty, unitPrice);
    if (isService) {
      await _applyItems(job, [..._entries(job.tasks), entry].join(','), job.materials);
    } else {
      await _applyItems(job, job.tasks, [..._entries(job.materials), entry].join(','));
    }
    if (stockRow != null) await _store.adjustInventoryQuantity(stockRow, -qty);
    return true;
  }

  /// Removes a line by its position and puts any consumed stock back.
  Future<void> _removeLine(InvoiceRowItem item) async {
    final job = _job;
    if (job == null) return;
    if (item.isService) {
      final e = _entries(job.tasks);
      if (item.sourceIndex < e.length) e.removeAt(item.sourceIndex);
      await _applyItems(job, e.join(','), job.materials);
    } else {
      final e = _entries(job.materials);
      if (item.sourceIndex < e.length) e.removeAt(item.sourceIndex);
      await _applyItems(job, job.tasks, e.join(','));
    }
    final row = _stockRowFor(item.description);
    if (row != null) await _store.adjustInventoryQuantity(row, item.qty);
  }

  /// Rewrites a line in place, moving it between lists if its billing type changed. Only the
  /// change in quantity moves stock, so re-saving a line never deducts twice.
  Future<bool> _updateLine(InvoiceRowItem original, String description, int qty, double price, bool isService) async {
    final job = _job;
    if (job == null) return false;
    final sameItem = description.trim().toLowerCase() == original.description.toLowerCase();
    final stockRow = sameItem ? _stockRowFor(original.description) : null;
    final extra = qty - original.qty;
    if (stockRow != null && GarageSettings.current.stockValidationEnabled && extra > stockRow.quantity) {
      showToast(context, 'Only ${stockRow.quantity} more of ${stockRow.name} in stock', long: true);
      return false;
    }
    final tasks = _entries(job.tasks);
    final materials = _entries(job.materials);
    final entry = formatInvoiceItem(description, qty, price);
    final source = original.isService ? tasks : materials;
    if (original.sourceIndex >= source.length) return false;
    if (original.isService == isService) {
      source[original.sourceIndex] = entry;
    } else {
      source.removeAt(original.sourceIndex);
      (isService ? tasks : materials).add(entry);
    }
    await _applyItems(job, tasks.join(','), materials.join(','));
    if (stockRow != null && extra != 0) await _store.adjustInventoryQuantity(stockRow, -extra);
    return true;
  }

  Future<void> _runPdf(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } catch (e) {
      if (mounted) showToast(context, 'Could not create the PDF: $e', long: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _primaryAction(JobCard job) async {
    switch (job.status.toUpperCase()) {
      case 'ESTIMATE':
        await _store.updateJobCardStatus(job, 'OPEN');
        if (mounted) showToast(context, 'Converted Estimate to live Job Card!', long: true);
      case 'OPEN':
        await _store.updateJobCardStatus(job, 'COMPLETED');
        if (mounted) showToast(context, 'Completed Job! Status updated.');
      case 'COMPLETED':
        await _receivePayment(job);
      default:
        await _shareOnWhatsApp(job);
    }
  }

  Future<void> _receivePayment(JobCard job) async {
    final result = await showDialog<(double, double, String)>(
      context: context,
      builder: (_) => _ReceivePaymentDialog(totalBill: job.serviceCharges + job.partsCharges + job.taxes, existingDiscount: job.discount),
    );
    if (result == null || !mounted) return;
    final (net, discount, mode) = result;
    // The discount and the CLOSED status go in one write, so the kept invoice shows the same
    // deduction that was charged.
    await _persist(recalculatedJob(job, discount: discount).copyWith(status: 'CLOSED'));
    await _store.addCashItem(CashItem(
      type: 'INCOME',
      amount: net,
      category: 'Service',
      paymentMode: mode,
      description: 'Closed Job No. ${job.id} for vehicle ${job.vehiclePlate} (${job.customerName})',
    ));
    widget.onPaidAndClosed?.call();
    if (mounted) showToast(context, 'Job successfully paid (${money2(net)} received via $mode) and closed!', long: true);
  }

  Future<void> _shareOnWhatsApp(JobCard job) async {
    final garage = GarageSession.garageName.isEmpty ? 'Garage Guru' : GarageSession.garageName;
    final text = 'Dear ${job.customerName}, your invoice ${invoiceRef(job)} for vehicle ${job.vehiclePlate} has been paid and closed. '
        'Total amount ₹${job.totalAmount.toStringAsFixed(0)}. Thank you for choosing $garage!';
    await openWhatsApp(context, job.customerPhone, text, copiedPrefix: 'Copied SMS text: ');
  }

  Future<void> _delete(JobCard job) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete job card?',
      message: 'Job ${invoiceRef(job)} for ${job.vehiclePlate} will be removed permanently.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !mounted) return;
    await _store.deleteJobCard(job.id);
    if (!mounted) return;
    showToast(context, 'Job card deleted');
    Navigator.pop(context);
  }

  Future<void> _unlockClosed() async {
    final ok = await confirmDialog(
      context,
      title: 'Edit closed bill?',
      message: 'This invoice has already been paid and closed. Any change you make now will alter the closed bill and '
          'its printed total. The cash entry already recorded for it is not adjusted automatically.',
      confirmLabel: 'Unlock for editing',
      icon: Icons.lock_open_rounded,
    );
    if (ok && mounted) setState(() => _closedUnlocked = true);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final job = store.jobById(widget.jobId);
    if (job == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(icon: Icons.receipt_long_rounded, title: 'This job card no longer exists'),
      );
    }
    final settings = GarageSettings.current;
    final user = GarageSession.currentUser;
    final status = job.status.toUpperCase();
    final isClosed = status == 'CLOSED';
    final canEdit = !isClosed || _closedUnlocked;
    final canDelete = user.can(AppModule.jobCards, PermissionAction.delete);
    final rows = parseInvoiceItems(job.tasks, job.materials);
    final clientCode = _clientCode(job, store.customers);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF1F5F9),
      endDrawer: canEdit
          ? _AddItemDrawer(
              onAdd: (name, qty, price, isService, fromStock) =>
                  _addLine(name, qty, price, isService: isService, fromStock: fromStock),
            )
          : null,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$status #JOB-${job.id}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          Text(invoiceRef(job), style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
        ]),
        actions: [
          if (_busy) const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          IconButton(
            tooltip: 'Print PDF',
            icon: const Icon(Icons.print_rounded, color: AppColors.emerald),
            onPressed: () => _runPdf(() => InvoicePdf.printJob(job, clientCode: clientCode)),
          ),
          IconButton(
            tooltip: 'Share PDF',
            icon: const Icon(Icons.share_rounded, color: Color(0xFF0EA5E9)),
            onPressed: () => _runPdf(() => InvoicePdf.share(job, clientCode: clientCode)),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'open') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => _PdfPreviewPage(job: job, clientCode: clientCode)));
              } else if (v == 'delete') {
                _delete(job);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'open', child: ListTile(leading: Icon(Icons.picture_as_pdf_rounded, color: AppColors.indigo), title: Text('Open PDF'))),
              if (canDelete)
                const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_rounded, color: AppColors.red), title: Text('Delete Job'))),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          if (isClosed) ...[
            _ClosedBanner(unlocked: _closedUnlocked, onToggle: _closedUnlocked ? () => setState(() => _closedUnlocked = false) : _unlockClosed),
            const SizedBox(height: 10),
          ],
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _header(job, settings),
              const Divider(height: 24),
              _parties(job, settings, clientCode, canEdit),
              const Divider(height: 24),
              if (canEdit) ...[
                OutlinedButton.icon(
                  onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(t('inv.addItem')),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                ),
                const SizedBox(height: 14),
              ],
              SectionLabel(t('inv.itemized')),
              const SizedBox(height: 6),
              if (rows.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppColors.canvas, borderRadius: BorderRadius.circular(12)),
                  child: Text(t('inv.noItems'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                )
              else
                for (final item in rows)
                  _ItemRow(
                    item: item,
                    canEdit: canEdit,
                    onEdit: () => _editRow(item),
                    onDelete: () async {
                      await _removeLine(item);
                      if (context.mounted) showToast(context, item.isService ? 'Removed service item' : 'Removed part item');
                    },
                  ),
              const SizedBox(height: 14),
              _totals(job, settings, canEdit),
              const Divider(height: 24),
              Text.rich(TextSpan(children: [
                const TextSpan(text: 'AMOUNT IN WORDS: ', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.muted)),
                TextSpan(text: convertAmountToWords(job.totalAmount), style: const TextStyle(color: AppColors.ink, fontStyle: FontStyle.italic)),
              ]), style: const TextStyle(fontSize: 11.5)),
              const Divider(height: 24),
              Text(t('inv.terms'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 10, color: AppColors.faint)),
              const SizedBox(height: 2),
              Text(
                '1. Goods once sold or installed will not be taken back.\n'
                '2. Warranty on spare parts as per manufacturer specifications.\n'
                '3. Next service due on ${nextServiceDueDate(job.creationTime)} (3 months from this service).',
                style: const TextStyle(fontSize: 10, color: AppColors.faint, height: 1.45),
              ),
              const SizedBox(height: 28),
              const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _SignatureLine('Customer Signature'),
                _SignatureLine('Authorized Signatory'),
              ]),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: _BottomActions(
        status: status,
        busy: _busy,
        onPrint: () => _runPdf(() => InvoicePdf.printJob(job, clientCode: clientCode)),
        onExport: () => _runPdf(() => InvoicePdf.share(job, clientCode: clientCode)),
        onPrimary: () => _primaryAction(job),
      ),
    );
  }

  Future<void> _editRow(InvoiceRowItem item) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _EditItemDialog(
        item: item,
        stockOnHand: _stockRowFor(item.description)?.quantity,
        onSave: (d, q, p, s) async {
          final ok = await _updateLine(item, d, q, p, s);
          if (ok && mounted) showToast(context, 'Updated $d');
          return ok;
        },
      ),
    );
  }

  Widget _header(JobCard job, SettingsSnapshot settings) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const GarageLogoMark(size: 44, radius: 10),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text((GarageSession.garageName.isEmpty ? 'Garage Guru' : GarageSession.garageName).toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: AppColors.ink)),
          if (settings.address.isNotEmpty) Text(settings.address, style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
          if (GarageSession.ownerPhone.isNotEmpty)
            Text('Contact: ${GarageSession.ownerPhone}', style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
          if (settings.gstApplicable && settings.gstin.isNotEmpty)
            Text('GSTIN: ${settings.gstin}', style: const TextStyle(fontSize: 10.5, color: AppColors.charcoal, fontWeight: FontWeight.w700)),
        ]),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        StatusPill(job.status),
        const SizedBox(height: 6),
        Text('Invoice #: ${invoiceRef(job)}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.inkSoft)),
        if (settings.clientId.isNotEmpty) Text('Client ID: ${settings.clientId}', style: const TextStyle(fontSize: 10, color: AppColors.faint)),
        Text('Date: ${DateFormat('dd-MM-yyyy HH:mm').format(DateTime.fromMillisecondsSinceEpoch(job.creationTime))}',
            style: const TextStyle(fontSize: 10, color: AppColors.muted)),
      ]),
    ]);
  }

  Widget _parties(JobCard job, SettingsSnapshot settings, String clientCode, bool canEdit) {
    final descriptive = [job.vehicleMake, job.vehicleModel, job.vehicleVariant].where((s) => s.isNotEmpty).join(' ');
    final fallback = job.vehicleName.replaceAll(RegExp(r'Bike:|Scooter:|Car:', caseSensitive: false), '').trim();
    const label = TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppColors.faint, letterSpacing: 0.8);
    const small = TextStyle(fontSize: 11, color: AppColors.muted);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('inv.billTo'), style: label),
          const SizedBox(height: 4),
          Text(job.customerName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.inkSoft)),
          Text('Phone: ${job.customerPhone}', style: small),
          if (clientCode.isNotEmpty) Text('Client ID: $clientCode', style: const TextStyle(fontSize: 11, color: AppColors.indigo, fontWeight: FontWeight.w700)),
        ]),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(t('inv.vehicleInfo'), style: label),
            if (canEdit)
              InkWell(
                onTap: () => _editVehicle(job),
                child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.edit_rounded, size: 14, color: AppColors.indigo)),
              ),
          ]),
          const SizedBox(height: 2),
          Text(job.vehiclePlate.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.inkSoft)),
          if (settings.showVehicleOnInvoice) ...[
            Text(descriptive.isEmpty ? fallback : descriptive, style: small),
            if (job.vehicleKm.isNotEmpty) Text('Odometer: ${job.vehicleKm} km', style: small),
            if (job.vehicleFuel.isNotEmpty) Text('Fuel: ${job.vehicleFuel}%', style: small),
          ],
        ]),
      ),
    ]);
  }

  Widget _totals(JobCard job, SettingsSnapshot settings, bool canEdit) {
    Widget line(String l, String v, {Color color = AppColors.muted, bool bold = false, Widget? trailing}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Text(l, style: TextStyle(fontSize: 12.5, color: color, fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
            ?trailing,
            const Spacer(),
            Text(v, style: TextStyle(fontSize: 12.5, color: bold ? color : AppColors.inkSoft, fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
          ]),
        );
    final taxable = job.serviceCharges + job.partsCharges;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.canvas, borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        line('Labor / Services Subtotal', money2(job.serviceCharges)),
        line('Spares & Lubes Subtotal', money2(job.partsCharges)),
        if (settings.gstApplicable && settings.gstRatePercent > 0) ...[
          line('CGST (${trimmedPercent(settings.cgstPercent)}%)', money2(settings.cgstOn(taxable))),
          line('SGST (${trimmedPercent(settings.sgstPercent)}%)', money2(settings.sgstOn(taxable))),
          line('Total GST (${trimmedPercent(settings.gstRatePercent)}%)', money2(job.taxes)),
        ],
        line(
          'DISCOUNT',
          '− ${money2(job.discount)}',
          color: AppColors.red,
          bold: true,
          trailing: canEdit
              ? InkWell(
                  onTap: () => _editDiscount(job),
                  child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.edit_rounded, size: 14, color: AppColors.red)),
                )
              : null,
        ),
        const Divider(height: 14),
        Row(children: [
          const Text('GRAND TOTAL VALUE', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: AppColors.ink)),
          const Spacer(),
          Text(money2(job.totalAmount), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: AppColors.indigo)),
        ]),
      ]),
    );
  }

  Future<void> _editDiscount(JobCard job) async {
    final gross = job.serviceCharges + job.partsCharges + job.taxes;
    final value = await showDialog<double>(context: context, builder: (_) => _DiscountDialog(current: job.discount, gross: gross));
    if (value == null) return;
    final fresh = _job;
    if (fresh != null) await _persist(recalculatedJob(fresh, discount: value));
  }

  Future<void> _editVehicle(JobCard job) async {
    final updated = await showDialog<JobCard>(context: context, builder: (_) => _VehicleDialog(job: job));
    if (updated == null) return;
    await _persist(updated);
    if (mounted) showToast(context, 'Vehicle details updated');
  }
}

class _ClosedBanner extends StatelessWidget {
  const _ClosedBanner({required this.unlocked, required this.onToggle});

  final bool unlocked;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final color = unlocked ? AppColors.amberDark : AppColors.charcoal;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: unlocked ? AppColors.amberSoft : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: unlocked ? AppColors.amber : AppColors.line),
      ),
      child: Row(children: [
        Icon(unlocked ? Icons.lock_open_rounded : Icons.lock_rounded, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            unlocked ? 'Editing a closed bill — changes are saved to the closed invoice' : 'This bill is closed and locked',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
          ),
        ),
        TextButton(onPressed: onToggle, child: Text(unlocked ? 'Done' : 'Edit Bill')),
      ]),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.canEdit, required this.onEdit, required this.onDelete});

  final InvoiceRowItem item;
  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final accent = item.isService ? AppColors.indigo : const Color(0xFFF97316);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: Row(children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
          child: Text('${item.id}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: accent)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.description, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.inkSoft)),
            Text('${item.qty} × ${money(item.price)}  •  ${item.isService ? 'Labour' : 'Part / Lube'}',
                style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          ]),
        ),
        Text(money(item.total), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppColors.ink)),
        if (canEdit) ...[
          IconButton(visualDensity: VisualDensity.compact, onPressed: onEdit, icon: const Icon(Icons.edit_rounded, size: 17, color: AppColors.indigo)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: onDelete, icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.red)),
        ] else
          const SizedBox(width: 8),
      ]),
    );
  }
}

class _SignatureLine extends StatelessWidget {
  const _SignatureLine(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(width: 110, height: 1, color: const Color(0xFFCBD5E1)),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
      ]);
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({required this.status, required this.busy, required this.onPrint, required this.onExport, required this.onPrimary});

  final String status;
  final bool busy;
  final VoidCallback onPrint;
  final VoidCallback onExport;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (status) {
      'ESTIMATE' => (t('inv.convert'), const Color(0xFFF59E0B), Icons.transform_rounded),
      'OPEN' => (t('inv.complete'), AppColors.blue, Icons.task_alt_rounded),
      'COMPLETED' => (t('inv.paidClose'), AppColors.emerald, Icons.payments_rounded),
      _ => (t('inv.shareSms'), AppColors.indigo, Icons.chat_rounded),
    };
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x140F172A), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(children: [
            IconButton.outlined(tooltip: t('action.print'), onPressed: busy ? null : onPrint, icon: const Icon(Icons.print_rounded)),
            const SizedBox(width: 6),
            IconButton.outlined(tooltip: t('inv.exportPdf'), onPressed: busy ? null : onExport, icon: const Icon(Icons.picture_as_pdf_rounded)),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size.fromHeight(48)),
                onPressed: onPrimary,
                icon: Icon(icon, size: 19),
                label: Text(label),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Right-hand drawer: custom item, the master catalogue for the tab, then matching stock rows.
class _AddItemDrawer extends StatefulWidget {
  const _AddItemDrawer({required this.onAdd});

  final Future<bool> Function(String name, int qty, double price, bool isService, bool fromStock) onAdd;

  @override
  State<_AddItemDrawer> createState() => _AddItemDrawerState();
}

class _AddItemDrawerState extends State<_AddItemDrawer> {
  String _tab = 'Services';
  final _customName = TextEditingController();
  final _customPrice = TextEditingController();
  bool _customIsService = true;
  final Map<String, int> _qty = {};

  @override
  void dispose() {
    _customName.dispose();
    _customPrice.dispose();
    super.dispose();
  }

  Color get _accent => switch (_tab) {
        'Spares' => const Color(0xFFF97316),
        'Lubes' => AppColors.emerald,
        _ => AppColors.brand,
      };

  Future<void> _addCustom() async {
    final price = double.tryParse(_customPrice.text.trim()) ?? 0;
    final name = _customName.text.trim();
    if (name.isEmpty || price <= 0) {
      showToast(context, 'Enter valid item name & price');
      return;
    }
    // A hand-typed item is not stock, so nothing is deducted for it.
    await widget.onAdd(name, 1, price, _customIsService, false);
    if (!mounted) return;
    showToast(context, 'Added: $name');
    _customName.clear();
    _customPrice.clear();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final settings = GarageSettings.current;
    final type = settings.servicingType;
    final catalogue = switch (_tab) {
      'Spares' => VehicleCatalogue.spares(type),
      'Lubes' => VehicleCatalogue.lubes(type),
      _ => VehicleCatalogue.services(type),
    };
    final stockType = _tab == 'Services' ? 'Service' : _tab.substring(0, _tab.length - 1);
    // Items recorded before categories existed carry BOTH, so nothing on the shelf disappears.
    final stockRows = store.inventory
        .where((i) => i.stockType.toLowerCase() == stockType.toLowerCase())
        .where((i) => VehicleCatalogue.matches(type, VehicleCategory.from(i.vehicleCategory)))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.88 > 360 ? 360 : MediaQuery.sizeOf(context).width * 0.88,
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
            child: Row(children: [
              const Expanded(child: Text('Add Item', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.ink))),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Services', label: Text('Services')),
                ButtonSegment(value: 'Spares', label: Text('Spares')),
                ButtonSegment(value: 'Lubes', label: Text('Lubes')),
              ],
              selected: {_tab},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.indigoSoft, borderRadius: BorderRadius.circular(14)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('Custom Item', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppColors.ink)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(flex: 3, child: AppTextField(controller: _customName, label: 'Name')),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: AppTextField(controller: _customPrice, label: '₹', decimal: true)),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      ChoiceChip(label: const Text('Service'), selected: _customIsService, onSelected: (_) => setState(() => _customIsService = true)),
                      const SizedBox(width: 6),
                      ChoiceChip(label: const Text('Part'), selected: !_customIsService, onSelected: (_) => setState(() => _customIsService = false)),
                      const Spacer(),
                      FilledButton(onPressed: _addCustom, child: Text(t('action.add'))),
                    ]),
                  ]),
                ),
                const SizedBox(height: 16),
                SectionLabel(switch (_tab) {
                  'Spares' => 'Spare Parts Master',
                  'Lubes' => 'Oil & Lubricants Master',
                  _ => 'Standard Services',
                }),
                const SizedBox(height: 6),
                for (final e in catalogue)
                  _DrawerRow(
                    title: e.title,
                    price: e.price,
                    accent: _accent,
                    qty: _qty['c:${e.title}'] ?? 1,
                    onQty: (q) => setState(() => _qty['c:${e.title}'] = q),
                    onAdd: () async {
                      await widget.onAdd(e.title, _qty['c:${e.title}'] ?? 1, e.price, _tab == 'Services', false);
                      if (context.mounted) showToast(context, 'Added: ${e.title}');
                    },
                  ),
                const SizedBox(height: 12),
                SectionLabel('From Stock ($_tab)'),
                const SizedBox(height: 6),
                if (stockRows.isEmpty)
                  const Text('Nothing of this type in the stock list yet. Add it under Stock first.',
                      style: TextStyle(fontSize: 12, color: AppColors.muted))
                else
                  for (final s in stockRows)
                    Builder(builder: (context) {
                      final q = _qty['s:${s.id}'] ?? 1;
                      final blocked = s.tracksStock && settings.stockValidationEnabled && s.quantity < q;
                      return _DrawerRow(
                        title: s.name,
                        price: s.unitPrice,
                        stockOnHand: s.tracksStock ? s.quantity : null,
                        blocked: blocked,
                        accent: _accent,
                        qty: q,
                        onQty: (v) => setState(() => _qty['s:${s.id}'] = v),
                        onAdd: () async {
                          // Labour has no shelf, so it is never checked against or deducted from stock.
                          final added = await widget.onAdd(s.name, q, s.unitPrice, !s.tracksStock, s.tracksStock);
                          if (added && context.mounted) {
                            final left = s.quantity - q < 0 ? 0 : s.quantity - q;
                            showToast(context, s.tracksStock ? 'Added ${s.name} • stock now $left' : 'Added: ${s.name}');
                          }
                        },
                      );
                    }),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _DrawerRow extends StatelessWidget {
  const _DrawerRow({
    required this.title,
    required this.price,
    required this.accent,
    required this.qty,
    required this.onQty,
    required this.onAdd,
    this.stockOnHand,
    this.blocked = false,
  });

  final String title;
  final double price;
  final Color accent;
  final int qty;
  final ValueChanged<int> onQty;
  final VoidCallback onAdd;
  final int? stockOnHand;
  final bool blocked;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: blocked ? const Color(0xFFFEF2F2) : AppColors.canvas,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: blocked ? const Color(0xFFFECACA) : AppColors.line),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.inkSoft)),
            Text(
              '${money(price)}${stockOnHand == null ? '' : '  •  ${blocked ? 'out of stock' : 'stock $stockOnHand'}'}',
              style: TextStyle(fontSize: 11, color: blocked ? AppColors.red : AppColors.muted, fontWeight: FontWeight.w600),
            ),
          ]),
        ),
        _StepBtn(icon: Icons.remove_rounded, onTap: qty > 1 ? () => onQty(qty - 1) : null),
        SizedBox(width: 24, child: Text('$qty', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
        _StepBtn(icon: Icons.add_rounded, onTap: () => onQty(qty + 1)),
        const SizedBox(width: 4),
        Material(
          color: blocked ? const Color(0xFFCBD5E1) : accent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: blocked ? null : onAdd,
            child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.add_rounded, color: Colors.white, size: 18)),
          ),
        ),
      ]),
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkResponse(
        onTap: onTap,
        radius: 16,
        child: Padding(padding: const EdgeInsets.all(3), child: Icon(icon, size: 17, color: onTap == null ? AppColors.line : AppColors.charcoal)),
      );
}

class _ReceivePaymentDialog extends StatefulWidget {
  const _ReceivePaymentDialog({required this.totalBill, required this.existingDiscount});

  final double totalBill;
  final double existingDiscount;

  @override
  State<_ReceivePaymentDialog> createState() => _ReceivePaymentDialogState();
}

class _ReceivePaymentDialogState extends State<_ReceivePaymentDialog> {
  // Seeded with the invoice's discount, so the figure shown is the figure collected.
  late final _discount = TextEditingController(text: widget.existingDiscount > 0 ? widget.existingDiscount.toStringAsFixed(2) : '0');
  String _mode = 'Online';

  @override
  void dispose() {
    _discount.dispose();
    super.dispose();
  }

  double get _discountValue => (double.tryParse(_discount.text.trim()) ?? 0).clamp(0, widget.totalBill).toDouble();

  @override
  Widget build(BuildContext context) {
    final payable = (widget.totalBill - _discountValue).clamp(0, double.infinity).toDouble();
    Widget mode(String m, IconData icon, Color color) {
      final selected = _mode == m;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _mode = m),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.1) : AppColors.canvas,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? color : AppColors.line, width: selected ? 1.6 : 1),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18, color: selected ? color : AppColors.muted),
              const SizedBox(width: 6),
              Text(m, style: TextStyle(fontWeight: FontWeight.w800, color: selected ? color : AppColors.muted)),
            ]),
          ),
        ),
      );
    }

    return AlertDialog(
      title: const Text('Receive Payment', style: TextStyle(fontWeight: FontWeight.w900)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Text('Total Invoice Value', style: TextStyle(color: AppColors.charcoal)),
            const Spacer(),
            Text(money2(widget.totalBill), style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            const Text('Discount', style: TextStyle(color: AppColors.red, fontWeight: FontWeight.w800)),
            const Spacer(),
            Text('− ${money2(_discountValue)}', style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 12),
          AppTextField(controller: _discount, label: 'Flat Discount (₹)', decimal: true, onChanged: (_) => setState(() {})),
          const SizedBox(height: 14),
          const Text('Payment Mode', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.charcoal)),
          const SizedBox(height: 8),
          Row(children: [
            mode('Online', Icons.qr_code_2_rounded, const Color(0xFF7C3AED)),
            const SizedBox(width: 10),
            mode('Cash', Icons.payments_rounded, AppColors.blue),
          ]),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Row(children: [
              const Text('Net Payable Amount', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF047857))),
              const Spacer(),
              Text(money2(payable), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFF065F46))),
            ]),
          ),
        ]),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actions: [
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(t('action.cancel')))),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.emerald),
              onPressed: () => Navigator.pop(context, (payable, _discountValue, _mode)),
              child: const Text('Paid & Close Job Card'),
            ),
          ),
        ]),
      ],
    );
  }
}

class _EditItemDialog extends StatefulWidget {
  const _EditItemDialog({required this.item, required this.stockOnHand, required this.onSave});

  final InvoiceRowItem item;
  final int? stockOnHand;
  final Future<bool> Function(String description, int qty, double price, bool isService) onSave;

  @override
  State<_EditItemDialog> createState() => _EditItemDialogState();
}

class _EditItemDialogState extends State<_EditItemDialog> {
  late final _desc = TextEditingController(text: widget.item.description);
  late final _qty = TextEditingController(text: '${widget.item.qty}');
  late final _price = TextEditingController(text: widget.item.price.toStringAsFixed(2));
  late bool _isService = widget.item.isService;
  bool _saving = false;

  @override
  void dispose() {
    _desc.dispose();
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final qty = int.tryParse(_qty.text) ?? 0;
    final price = double.tryParse(_price.text) ?? -1;
    final valid = _desc.text.trim().isNotEmpty && qty > 0 && price >= 0;
    return AlertDialog(
      title: const Text('Edit Bill Item', style: TextStyle(fontWeight: FontWeight.w900)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced([
          AppTextField(controller: _desc, label: 'Description', onChanged: (_) => setState(() {})),
          Row(children: [
            Expanded(child: AppTextField(controller: _qty, label: 'Quantity', digitsOnly: true, onChanged: (_) => setState(() {}))),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(controller: _price, label: 'Unit Price (₹)', decimal: true, onChanged: (_) => setState(() {}))),
          ]),
          Row(children: [
            const Text('Bills as', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
            const SizedBox(width: 10),
            ChoiceChip(label: const Text('Labour'), selected: _isService, onSelected: (_) => setState(() => _isService = true)),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('Part / Lube'), selected: !_isService, onSelected: (_) => setState(() => _isService = false)),
          ]),
          if (widget.stockOnHand != null)
            NoticeBanner('In stock: ${widget.stockOnHand} • changing the quantity adjusts the stock list',
                color: AppColors.indigo, background: AppColors.indigoSoft, icon: Icons.inventory_2_rounded),
          Row(children: [
            const Text('Line total', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.muted)),
            const Spacer(),
            Text(money2(qty * (price < 0 ? 0 : price)), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ]),
        ])),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t('action.cancel'))),
        BusyButton(
          label: 'Save Item',
          busy: _saving,
          onPressed: !valid
              ? null
              : () async {
                  setState(() => _saving = true);
                  // A refused edit keeps the dialog open with the values intact.
                  final ok = await widget.onSave(_desc.text.trim(), qty, price, _isService);
                  if (!context.mounted) return;
                  if (ok) {
                    Navigator.pop(context);
                  } else {
                    setState(() => _saving = false);
                  }
                },
        ),
      ],
    );
  }
}

class _DiscountDialog extends StatefulWidget {
  const _DiscountDialog({required this.current, required this.gross});

  final double current;
  final double gross;

  @override
  State<_DiscountDialog> createState() => _DiscountDialogState();
}

class _DiscountDialogState extends State<_DiscountDialog> {
  late final _c = TextEditingController(text: widget.current > 0 ? widget.current.toStringAsFixed(2) : '');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = (double.tryParse(_c.text) ?? 0).clamp(0, widget.gross).toDouble();
    return AlertDialog(
      title: const Text('Discount', style: TextStyle(fontWeight: FontWeight.w900)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced([
        Row(children: [
          const Text('Bill before discount', style: TextStyle(color: AppColors.muted)),
          const Spacer(),
          Text(money2(widget.gross), style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
        AppTextField(controller: _c, label: 'Flat Discount (₹)', hint: '0', decimal: true, autofocus: true, onChanged: (_) => setState(() {})),
        Row(children: [
          const Text('Payable after discount', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF047857))),
          const Spacer(),
          Text(money2(widget.gross - d), style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF047857))),
        ]),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t('action.cancel'))),
        FilledButton(onPressed: () => Navigator.pop(context, d), child: const Text('Apply Discount')),
      ],
    );
  }
}

class _VehicleDialog extends StatefulWidget {
  const _VehicleDialog({required this.job});

  final JobCard job;

  @override
  State<_VehicleDialog> createState() => _VehicleDialogState();
}

class _VehicleDialogState extends State<_VehicleDialog> {
  late final _plate = TextEditingController(text: widget.job.vehiclePlate);
  late final _make = TextEditingController(text: widget.job.vehicleMake);
  late final _model = TextEditingController(text: widget.job.vehicleModel);
  late final _variant = TextEditingController(text: widget.job.vehicleVariant);
  late final _km = TextEditingController(text: widget.job.vehicleKm);
  late final _fuel = TextEditingController(text: widget.job.vehicleFuel);

  @override
  void dispose() {
    for (final c in [_plate, _make, _model, _variant, _km, _fuel]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The display name is regenerated from the edited parts, so the job list and the invoice
  /// header never drift apart from these fields.
  JobCard _build() {
    final job = widget.job;
    final colon = job.vehicleName.indexOf(':');
    final prefix = colon > 0 ? job.vehicleName.substring(0, colon).trim() : '';
    final descriptive = [_make.text, _model.text, _variant.text].map((s) => s.trim()).where((s) => s.isNotEmpty).join(' ');
    final km = _km.text.trim();
    final fuel = _fuel.text.trim();
    final b = StringBuffer();
    if (prefix.isNotEmpty) b.write('$prefix: ');
    b.write(descriptive.isNotEmpty ? descriptive : (colon >= 0 ? job.vehicleName.substring(colon + 1) : job.vehicleName).trim());
    if (km.isNotEmpty || fuel.isNotEmpty) b.write(' (KM: ${km.isEmpty ? '-' : km}, Fuel: ${fuel.isEmpty ? '-' : fuel}%)');
    final composed = b.toString().trim();
    return job.copyWith(
      vehiclePlate: _plate.text.trim(),
      vehicleMake: _make.text.trim(),
      vehicleModel: _model.text.trim(),
      vehicleVariant: _variant.text.trim(),
      vehicleKm: km,
      vehicleFuel: fuel,
      vehicleName: composed.isEmpty ? job.vehicleName : composed,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Vehicle Details', style: TextStyle(fontWeight: FontWeight.w900)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: spaced([
          AppTextField(controller: _plate, label: 'Registration Plate', textCapitalization: TextCapitalization.characters),
          Row(children: [
            Expanded(child: AppTextField(controller: _make, label: 'Make')),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(controller: _model, label: 'Model')),
          ]),
          Row(children: [
            Expanded(child: AppTextField(controller: _variant, label: 'Variant')),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(controller: _km, label: 'KM Reading', digitsOnly: true)),
          ]),
          AppTextField(controller: _fuel, label: 'Fuel Level %', digitsOnly: true, maxLength: 3),
        ])),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t('action.cancel'))),
        FilledButton(onPressed: () => Navigator.pop(context, _build()), child: const Text('Save Vehicle Details')),
      ],
    );
  }
}

/// In-app PDF viewer — the Flutter stand-in for opening the file in an external reader.
class _PdfPreviewPage extends StatelessWidget {
  const _PdfPreviewPage({required this.job, required this.clientCode});

  final JobCard job;
  final String clientCode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(invoiceRef(job))),
      body: PdfPreview(
        build: (_) => InvoicePdf.build(job, clientCode: clientCode),
        pdfFileName: InvoicePdf.fileNameFor(job),
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
      ),
    );
  }
}
