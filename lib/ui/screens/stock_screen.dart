import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/catalogue.dart';
import '../../data/invoice.dart';
import '../../data/models.dart';
import '../../data/permissions.dart';
import '../../data/session.dart';
import '../../data/settings.dart';
import '../../i18n/strings.dart';
import '../../state/garage_store.dart';
import '../widgets/common.dart';
import 'home_shell.dart';

const _tabs = ['ALL', 'SERVICE', 'SPARE', 'LUBE', 'LOW STOCK', 'ISSUES'];

/// Service master and stock list, with the issue log that explains every drop in a count.
class StockScreen extends StatefulWidget {
  const StockScreen({super.key, required this.actions, required this.search});

  final ShellActions actions;
  final String search;

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  String _tab = 'ALL';
  bool _importing = false;

  bool _isLow(InventoryItem i) => i.tracksStock && i.quantity <= i.minStockAlert;

  void _openEditor([InventoryItem? item]) {
    showAppSheet(context, (_) => _StockEditorSheet(editing: item));
  }

  Future<void> _import() async {
    setState(() => _importing = true);
    final (added, _) = await context.read<GarageStore>().importDefaultServices();
    if (!mounted) return;
    setState(() => _importing = false);
    showToast(context, added > 0 ? 'Imported $added default services' : 'Default services are already in your list', long: true);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final user = GarageSession.currentUser;
    final canCreate = user.can(AppModule.inventory, PermissionAction.create);
    final canEdit = user.can(AppModule.inventory, PermissionAction.edit);
    final canDelete = user.can(AppModule.inventory, PermissionAction.delete);
    final servicing = GarageSettings.current.servicingType;
    final q = widget.search.trim().toLowerCase();
    final inventory = store.inventory;

    // A four-wheeler-only workshop has no business seeing chain sprockets on its shelf.
    final visible = inventory.where((p) {
      if (!VehicleCatalogue.matches(servicing, VehicleCategory.from(p.vehicleCategory))) return false;
      if (q.isNotEmpty && !p.name.toLowerCase().contains(q) && !p.partCode.toLowerCase().contains(q)) return false;
      return switch (_tab) {
        'LOW STOCK' => _isLow(p),
        'SERVICE' || 'SPARE' || 'LUBE' => p.stockType.toUpperCase() == _tab,
        _ => true,
      };
    }).toList();

    int count(String tab) => switch (tab) {
          'ALL' => inventory.length,
          'LOW STOCK' => inventory.where(_isLow).length,
          'ISSUES' => store.stockIssues.length,
          _ => inventory.where((i) => i.stockType.toUpperCase() == tab).length,
        };

    final stockValue = inventory.where((i) => i.tracksStock).fold<double>(0, (s, i) => s + i.quantity * i.unitPrice);

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('stock.title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.ink)),
              Text('${inventory.length} items • value ${money(stockValue)}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
          if (canCreate && !inventory.any((i) => i.isService)) ...[
            OutlinedButton.icon(
              onPressed: _importing ? null : _import,
              icon: _importing
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.cloud_download_rounded, size: 17),
              label: const Text('Import Services'),
              style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
            const SizedBox(width: 6),
          ],
          if (canCreate)
            FilledButton.icon(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(t('stock.add')),
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 0, 8),
        child: ChoiceChips<String>(
          options: _tabs,
          selected: _tab,
          onSelected: (v) => setState(() => _tab = v),
          labelFor: (v) => '$v · ${count(v)}',
        ),
      ),
      Expanded(child: _tab == 'ISSUES' ? _issues(store) : _items(visible, q, canCreate, canEdit, canDelete)),
    ]);
  }

  Widget _issues(GarageStore store) {
    if (store.stockIssues.isEmpty) {
      return const EmptyState(
        icon: Icons.outbound_rounded,
        title: 'No stock issued yet',
        subtitle: 'Use Issue on any item to take it out of the store room.',
      );
    }
    final canEdit = GarageSession.currentUser.can(AppModule.inventory, PermissionAction.edit);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      itemCount: store.stockIssues.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final issue = store.stockIssues[i];
        return AppCard(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          child: Row(children: [
            const IconBadge(Icons.outbound_rounded, color: AppColors.indigo, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(issue.itemName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink))),
                  const SizedBox(width: 6),
                  Pill('− ${issue.quantity}', color: AppColors.indigo, background: AppColors.indigoSoft),
                ]),
                Text(
                  [
                    dateTimeLabel(issue.timestamp),
                    if (issue.issuedTo.isNotEmpty) 'to ${issue.issuedTo}',
                    if (issue.jobCardId > 0) 'Job #${issue.jobCardId}',
                  ].join('  •  '),
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
                if (issue.reason.isNotEmpty)
                  Text(issue.reason, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.faint)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(issue.totalValue), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5)),
              if (canEdit)
                TextButton.icon(
                  onPressed: () async {
                    await context.read<GarageStore>().revertStockIssue(issue);
                    if (mounted) showToast(context, 'Returned ${issue.quantity} × ${issue.itemName} to stock');
                  },
                  icon: const Icon(Icons.undo_rounded, size: 15),
                  label: const Text('Return'),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: AppColors.muted),
                ),
            ]),
          ]),
        );
      },
    );
  }

  Widget _items(List<InventoryItem> visible, String q, bool canCreate, bool canEdit, bool canDelete) {
    if (visible.isEmpty) {
      return EmptyState(
        icon: Icons.inventory_2_outlined,
        title: q.isNotEmpty ? "No items match '${widget.search}'" : t('stock.none'),
        action: canCreate && q.isEmpty ? FilledButton(onPressed: () => _openEditor(), child: Text(t('stock.addFirst'))) : null,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      itemCount: visible.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final part = visible[i];
        return _StockTile(
          part: part,
          low: _isLow(part),
          onIssue: canEdit && part.tracksStock && part.quantity > 0
              ? () => showDialog(context: context, builder: (_) => _IssueDialog(item: part))
              : null,
          onEdit: canEdit ? () => _openEditor(part) : null,
          onDelete: canDelete
              ? () async {
                  final ok = await confirmDialog(context,
                      title: 'Delete item?', message: '${part.name} will be removed from the stock list.', confirmLabel: 'Delete', destructive: true);
                  if (ok && mounted) await context.read<GarageStore>().deleteInventory(part.id);
                }
              : null,
        );
      },
    );
  }
}

class _StockTile extends StatelessWidget {
  const _StockTile({required this.part, required this.low, this.onIssue, this.onEdit, this.onDelete});

  final InventoryItem part;
  final bool low;
  final VoidCallback? onIssue;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final accent = part.isService ? AppColors.indigo : (low ? AppColors.red : AppColors.emerald);
    final typeColor = switch (part.stockType.toUpperCase()) {
      'SERVICE' => AppColors.indigo,
      'LUBE' => AppColors.emeraldDark,
      _ => const Color(0xFFEA580C),
    };
    return AppCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: 5,
            decoration: BoxDecoration(color: accent, borderRadius: const BorderRadius.horizontal(left: Radius.circular(16))),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(part.name,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink)),
                  ),
                  Text(money(part.unitPrice), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: AppColors.ink)),
                ]),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Pill(part.stockType.toUpperCase(), color: typeColor, background: typeColor.withValues(alpha: 0.1), fontSize: 9),
                  if (part.tracksStock)
                    Pill('Qty: ${part.quantity}${part.unit.isNotEmpty ? ' ${part.unit}' : ''}',
                        color: low ? AppColors.red : AppColors.emeraldDark, background: low ? AppColors.redSoft : AppColors.emeraldSoft, fontSize: 9),
                  Text(part.tracksStock ? '${t('stock.alertUnder')} ${part.minStockAlert}' : 'Service charge',
                      style: const TextStyle(fontSize: 10.5, color: AppColors.faint)),
                  if (part.tracksStock && part.purchasePrice > 0)
                    Text('+${money(part.profitPerUnit)} margin',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: part.profitPerUnit < 0 ? AppColors.red : AppColors.emeraldDark)),
                  if (part.companyName.isNotEmpty || part.partCode.isNotEmpty)
                    Text([part.companyName, part.partCode].where((s) => s.isNotEmpty).join(' • '),
                        style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                ]),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (part.tracksStock)
                    TextButton.icon(
                      onPressed: onIssue,
                      icon: const Icon(Icons.outbound_rounded, size: 16),
                      label: const Text('Issue'),
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    ),
                  if (onEdit != null)
                    IconButton(visualDensity: VisualDensity.compact, onPressed: onEdit, icon: const Icon(Icons.edit_rounded, size: 18, color: AppColors.indigo)),
                  if (onDelete != null)
                    IconButton(visualDensity: VisualDensity.compact, onPressed: onDelete, icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.red)),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Takes stock out of the store room against a person and a reason, capped at what is on the shelf.
class _IssueDialog extends StatefulWidget {
  const _IssueDialog({required this.item});

  final InventoryItem item;

  @override
  State<_IssueDialog> createState() => _IssueDialogState();
}

class _IssueDialogState extends State<_IssueDialog> {
  final _qty = TextEditingController(text: '1');
  final _to = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _qty.dispose();
    _to.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final qty = int.tryParse(_qty.text) ?? 0;
    final tooMany = qty > item.quantity;
    final valid = qty > 0 && !tooMany;
    return AlertDialog(
      title: const Text('Issue Stock', style: TextStyle(fontWeight: FontWeight.w900)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced([
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.canvas, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('${item.stockType} • ${money(item.unitPrice)} each', style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                ]),
              ),
              Pill('In stock: ${item.quantity}', color: AppColors.emeraldDark, background: AppColors.emeraldSoft),
            ]),
          ),
          AppTextField(
            controller: _qty,
            label: 'Quantity to issue',
            digitsOnly: true,
            errorText: tooMany ? 'Only ${item.quantity} in stock' : null,
            onChanged: (_) => setState(() {}),
          ),
          AppTextField(controller: _to, label: 'Issued to', hint: 'Mechanic or customer name'),
          AppTextField(controller: _reason, label: 'Reason / Reference', hint: 'Job card, counter sale, workshop use'),
          Row(children: [
            const Text('Value issued', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.muted)),
            const Spacer(),
            Text(money2(qty * item.unitPrice), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ]),
        ])),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t('action.cancel'))),
        FilledButton(
          onPressed: !valid
              ? null
              : () async {
                  await context.read<GarageStore>().issueStock(item, qty, _to.text.trim(), _reason.text.trim());
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  showToast(context, 'Issued $qty × ${item.name} • stock now ${(item.quantity - qty).clamp(0, 1 << 31)}');
                },
          child: const Text('Issue Stock'),
        ),
      ],
    );
  }
}

/// Add / edit a catalogue line. The stock type decides the form: a Service needs only a name and
/// a charge, while a Spare or Lube is counted stock with a supplier, a unit and both prices.
class _StockEditorSheet extends StatefulWidget {
  const _StockEditorSheet({this.editing});

  final InventoryItem? editing;

  @override
  State<_StockEditorSheet> createState() => _StockEditorSheetState();
}

class _StockEditorSheetState extends State<_StockEditorSheet> {
  late String _type = (widget.editing?.stockType.isNotEmpty ?? false) ? widget.editing!.stockType : 'Spare';
  late final _name = TextEditingController(text: widget.editing?.name ?? '');
  late final _company = TextEditingController(text: widget.editing?.companyName ?? '');
  late final _code = TextEditingController(text: widget.editing?.partCode ?? '');
  late final _qty = TextEditingController(text: (widget.editing?.quantity ?? 0) > 0 ? '${widget.editing!.quantity}' : '');
  late final _purchase =
      TextEditingController(text: (widget.editing?.purchasePrice ?? 0) > 0 ? trimmedPercent(widget.editing!.purchasePrice) : '');
  late final _selling = TextEditingController(text: (widget.editing?.unitPrice ?? 0) > 0 ? trimmedPercent(widget.editing!.unitPrice) : '');
  late final _minAlert = TextEditingController(text: '${widget.editing?.minStockAlert ?? 3}');
  late String _unit = (widget.editing?.unit.isNotEmpty ?? false) ? widget.editing!.unit : StockUnits.defaultFor(_type);
  late VehicleCategory _category = widget.editing != null
      ? VehicleCategory.from(widget.editing!.vehicleCategory)
      : switch (GarageSettings.current.servicingType) {
          ServicingType.twoWheeler => VehicleCategory.twoWheeler,
          ServicingType.fourWheeler => VehicleCategory.fourWheeler,
          ServicingType.both => VehicleCategory.both,
        };
  String _error = '';

  bool get _isService => _type.toLowerCase() == 'service';

  @override
  void dispose() {
    for (final c in [_name, _company, _code, _qty, _purchase, _selling, _minAlert]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setType(String type) {
    setState(() {
      _type = type;
      final units = StockUnits.forStockType(type);
      if (units.isNotEmpty && !units.contains(_unit)) _unit = StockUnits.defaultFor(type);
      _error = '';
    });
  }

  Future<void> _save() async {
    final store = context.read<GarageStore>();
    final qty = int.tryParse(_qty.text) ?? 0;
    final purchase = double.tryParse(_purchase.text.trim()) ?? 0;
    final selling = double.tryParse(_selling.text.trim()) ?? 0;
    String err = '';
    if (_name.text.trim().isEmpty) {
      err = _isService ? 'Service name is required' : 'Item name is required';
    } else if (_isService && selling <= 0) {
      err = 'Service charge is required';
    } else if (!_isService && _qty.text.trim().isEmpty) {
      err = 'Quantity is required';
    } else if (!_isService && _purchase.text.trim().isEmpty) {
      err = 'Purchase price is required';
    } else if (!_isService && selling <= 0) {
      err = 'Selling price is required';
    }
    if (err.isNotEmpty) {
      setState(() => _error = err);
      return;
    }
    final editing = widget.editing;
    InventoryItem? existing;
    for (final i in store.inventory) {
      if (i.id != (editing?.id ?? 0) &&
          i.name.trim().toLowerCase() == _name.text.trim().toLowerCase() &&
          i.stockType.toLowerCase() == _type.toLowerCase()) {
        existing = i;
        break;
      }
    }
    final base = editing ?? existing ?? const InventoryItem(name: '', quantity: 0, minStockAlert: 0, unitPrice: 0);
    final item = base.copyWith(
      name: _name.text.trim(),
      stockType: _type,
      vehicleCategory: _isService ? VehicleCategory.both.stored : _category.stored,
      companyName: _isService ? '' : _company.text.trim(),
      partCode: _isService ? '' : _code.text.trim(),
      // Adding more of something already on the shelf tops it up instead of duplicating the row.
      quantity: _isService ? 0 : (editing != null ? qty : (existing != null ? existing.quantity + qty : qty)),
      unit: _isService ? '' : _unit,
      purchasePrice: _isService ? 0 : purchase,
      minStockAlert: _isService ? 0 : (int.tryParse(_minAlert.text) ?? 3),
      unitPrice: selling,
    );
    await store.addInventoryItem(item);
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, item.isService ? 'Service saved' : 'Stock item saved');
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.editing != null;
    final purchase = double.tryParse(_purchase.text) ?? 0;
    final selling = double.tryParse(_selling.text) ?? 0;
    final profit = selling - purchase;
    final isLube = _type.toLowerCase() == 'lube';
    void clear(String _) => setState(() => _error = '');
    return SheetScaffold(
      title: switch ((editing, _isService)) {
        (true, true) => 'Edit Service',
        (true, false) => t('stock.editItem'),
        (false, true) => 'Add Service',
        _ => t('stock.addItem'),
      },
      actions: FilledButton.icon(
        onPressed: _save,
        icon: const Icon(Icons.save_rounded),
        label: Text(editing ? t('stock.saveBtn') : (_isService ? 'Add Service' : t('stock.addBtn'))),
      ),
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'Service', icon: Icon(Icons.build_rounded), label: Text('Service')),
            ButtonSegment(value: 'Spare', icon: Icon(Icons.settings_rounded), label: Text('Spare')),
            ButtonSegment(value: 'Lube', icon: Icon(Icons.oil_barrel_rounded), label: Text('Lube')),
          ],
          selected: {_type},
          showSelectedIcon: false,
          onSelectionChanged: (s) => _setType(s.first),
        ),
        if (_isService) ...[
          AppTextField(controller: _name, label: 'Add Service Name *', hint: 'e.g. Engine Oil Change', onChanged: clear),
          AppTextField(controller: _selling, label: 'Service Charge (₹) *', hint: 'e.g. 300', decimal: true, onChanged: clear),
          const NoticeBanner('A service has no stock, so it is never counted and never blocks a bill.',
              color: AppColors.indigo, background: AppColors.indigoSoft),
        ] else ...[
          AppTextField(
            controller: _name,
            label: isLube ? 'Oil/Lube Name *' : 'Part/Item Name *',
            hint: isLube ? 'e.g. Engine Oil 1L' : 'e.g. Brake Pad Set',
            onChanged: clear,
          ),
          Row(children: [
            Expanded(child: AppTextField(controller: _company, label: 'Company Name', hint: 'Bosch')),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(controller: _code, label: 'Part No/Code', hint: 'BP-1204')),
          ]),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: AppTextField(controller: _qty, label: 'Quantity *', digitsOnly: true, onChanged: clear)),
            const SizedBox(width: 10),
            Expanded(child: AppDropdown(label: 'Unit', options: StockUnits.forStockType(_type), value: _unit, onChanged: (v) => setState(() => _unit = v))),
          ]),
          AppTextField(controller: _purchase, label: 'Purchase Price (₹) *', hint: '500', decimal: true, onChanged: (_) => setState(() => _error = '')),
          AppTextField(controller: _selling, label: 'Selling Price (₹) *', hint: '700', decimal: true, onChanged: (_) => setState(() => _error = '')),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.canvas, borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Row(children: [
                const Text('Purchase Rate', style: TextStyle(fontSize: 12, color: AppColors.charcoal)),
                const Spacer(),
                Text('${money2(purchase)}${_unit.isNotEmpty ? ' / ${_unit.toLowerCase()}' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF0284C7))),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                const Text('Profit Amount', style: TextStyle(fontSize: 12, color: AppColors.charcoal)),
                const Spacer(),
                Text(money2(profit), style: TextStyle(fontWeight: FontWeight.w900, color: profit < 0 ? AppColors.red : AppColors.emeraldDark)),
              ]),
            ]),
          ),
          if (profit < 0 && _selling.text.isNotEmpty && _purchase.text.isNotEmpty)
            const NoticeBanner('Selling below cost — this item will lose money on every sale.',
                color: AppColors.red, background: AppColors.redSoft, icon: Icons.warning_amber_rounded),
          AppTextField(controller: _minAlert, label: 'Low Stock Alert Qty', hint: '3', digitsOnly: true),
          AppDropdown(
            label: 'Vehicle Category',
            options: [for (final c in VehicleCategory.values) c.label],
            value: _category.label,
            onChanged: (v) => setState(() => _category = VehicleCategory.values.firstWhere((c) => c.label == v, orElse: () => VehicleCategory.both)),
          ),
        ],
        FormError(_error),
      ],
    );
  }
}
