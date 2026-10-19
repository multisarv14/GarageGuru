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

const _paymentModes = ['Cash', 'UPI', 'Card', 'Bank'];

/// Income and expense ledger with a running net balance.
class CashbookScreen extends StatefulWidget {
  const CashbookScreen({super.key, required this.actions, required this.search});

  final ShellActions actions;
  final String search;

  @override
  State<CashbookScreen> createState() => _CashbookScreenState();
}

class _CashbookScreenState extends State<CashbookScreen> {
  String _type = 'ALL';
  String _mode = 'ALL';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GarageStore>();
    final user = GarageSession.currentUser;
    final canCreate = user.can(AppModule.cashbook, PermissionAction.create);
    final canDelete = user.can(AppModule.cashbook, PermissionAction.delete);
    final items = store.cashItems;
    final income = items.where((c) => c.type == 'INCOME').fold<double>(0, (s, c) => s + c.amount);
    final expense = items.where((c) => c.type == 'EXPENSE').fold<double>(0, (s, c) => s + c.amount);
    final balance = income - expense;
    final q = widget.search.trim().toLowerCase();
    final visible = items.where((c) {
      if (_type != 'ALL' && c.type != _type) return false;
      if (_mode != 'ALL' && c.paymentMode.toLowerCase() != _mode.toLowerCase()) return false;
      if (q.isEmpty) return true;
      return c.category.toLowerCase().contains(q) || c.description.toLowerCase().contains(q) || c.paymentMode.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              heroTag: 'cash-fab',
              onPressed: () => showAppSheet(context, (_) => const _LogEntrySheet()),
              icon: const Icon(Icons.add_rounded),
              label: Text(t('cash.logEntry')),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('cash.title'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.ink)),
                Text(t('cash.subtitle'), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
            ),
            const IconBadge(Icons.account_balance_wallet_rounded, size: 44),
          ]),
          const SizedBox(height: 14),
          _BalanceCard(balance: balance, income: income, expense: expense),
          const SizedBox(height: 14),
          ChoiceChips<String>(
            options: const ['ALL', 'INCOME', 'EXPENSE'],
            selected: _type,
            onSelected: (v) => setState(() => _type = v),
            labelFor: (v) => switch (v) {
              'INCOME' => 'Cash In (+)',
              'EXPENSE' => 'Cash Out (−)',
              _ => 'All Postings',
            },
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              const Text('Mode:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.muted)),
              const SizedBox(width: 8),
              for (final m in ['ALL', ..._paymentModes])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(m),
                    selected: _mode == m,
                    visualDensity: VisualDensity.compact,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _mode = m),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            const Text('Transaction History', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: AppColors.ink)),
            const Spacer(),
            Text('${visible.length} entries', style: const TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 8),
          if (visible.isEmpty)
            const EmptyState(icon: Icons.receipt_long_rounded, title: 'No ledger entries found.', subtitle: "Tap '+ Log Entry' to add income or expense.")
          else
            for (final c in visible)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _LedgerRow(
                  item: c,
                  onDelete: !canDelete
                      ? null
                      : () async {
                          final ok = await confirmDialog(context,
                              title: 'Delete entry?',
                              message: '${c.category} • ${money(c.amount)} will be removed from the cashbook.',
                              confirmLabel: 'Delete',
                              destructive: true);
                          if (ok && context.mounted) await context.read<GarageStore>().deleteCashItem(c.id);
                        },
                ),
              ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.balance, required this.income, required this.expense});

  final double balance;
  final double income;
  final double expense;

  @override
  Widget build(BuildContext context) {
    final surplus = balance >= 0;
    Widget sub(String label, double v, IconData icon, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              CircleAvatar(radius: 14, backgroundColor: color.withValues(alpha: 0.2), child: Icon(icon, size: 16, color: color)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFFA5B4FC))),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(money(v), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                  ),
                ]),
              ),
            ]),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x401E1B4B), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(t('cash.netBalance'), style: const TextStyle(color: Color(0xFFC7D2FE), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
          const Spacer(),
          Pill(
            surplus ? t('cash.surplus') : t('cash.deficit'),
            icon: surplus ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            color: surplus ? const Color(0xFF34D399) : const Color(0xFFFCA5A5),
            background: Colors.white.withValues(alpha: 0.12),
          ),
        ]),
        const SizedBox(height: 6),
        Text(money2(balance), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        Row(children: [
          sub('Total Cash In', income, Icons.arrow_downward_rounded, const Color(0xFF34D399)),
          const SizedBox(width: 10),
          sub('Total Cash Out', expense, Icons.arrow_upward_rounded, const Color(0xFFFCA5A5)),
        ]),
      ]),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({required this.item, this.onDelete});

  final CashItem item;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final income = item.type == 'INCOME';
    final color = income ? AppColors.emeraldDark : AppColors.red;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      child: Row(children: [
        IconBadge(income ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, color: color, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(
                  item.category.isEmpty ? (income ? 'Income' : 'Expense') : item.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.ink),
                ),
              ),
              const SizedBox(width: 6),
              Pill(item.paymentMode, color: AppColors.charcoal, background: AppColors.lineSoft, fontSize: 9),
            ]),
            if (item.description.isNotEmpty)
              Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
            Text(dateTimeLabel(item.timestamp), style: const TextStyle(fontSize: 10.5, color: AppColors.faint)),
          ]),
        ),
        Text('${income ? '+' : '−'} ${money(item.amount)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: color)),
        if (onDelete != null)
          IconButton(onPressed: onDelete, icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.faint))
        else
          const SizedBox(width: 10),
      ]),
    );
  }
}

class _LogEntrySheet extends StatefulWidget {
  const _LogEntrySheet();

  @override
  State<_LogEntrySheet> createState() => _LogEntrySheetState();
}

class _LogEntrySheetState extends State<_LogEntrySheet> {
  String _type = 'INCOME';
  String _mode = 'Cash';
  final _amount = TextEditingController();
  final _category = TextEditingController(text: 'Service');
  final _desc = TextEditingController();
  String _error = '';

  @override
  void dispose() {
    _amount.dispose();
    _category.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero');
      return;
    }
    await context.read<GarageStore>().addCashItem(CashItem(
          type: _type,
          amount: amount,
          category: _category.text.trim(),
          paymentMode: _mode,
          description: _desc.text.trim(),
        ));
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, '${_type == 'INCOME' ? 'Income' : 'Expense'} of ${money(amount)} saved');
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _type == 'INCOME'
        ? const ['Service', 'Spare Part', 'Washing', 'Advance']
        : const ['Parts Buy', 'Rent', 'Tea/Snacks', 'Salary', 'Fuel'];
    return SheetScaffold(
      title: 'New Cashbook Entry',
      actions: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_rounded), label: const Text('Save Ledger Entry')),
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'INCOME', icon: Icon(Icons.add_circle_outline_rounded), label: Text('CASH IN')),
            ButtonSegment(value: 'EXPENSE', icon: Icon(Icons.remove_circle_outline_rounded), label: Text('CASH OUT')),
          ],
          selected: {_type},
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: _type == 'INCOME' ? AppColors.emeraldSoft : AppColors.redSoft,
            selectedForegroundColor: _type == 'INCOME' ? AppColors.emeraldDark : AppColors.red,
          ),
          onSelectionChanged: (s) => setState(() {
            _type = s.first;
            _category.text = _type == 'INCOME' ? 'Service' : 'Parts Buy';
          }),
        ),
        AppTextField(
          controller: _amount,
          label: 'Amount (₹)',
          prefixText: '₹ ',
          decimal: true,
          autofocus: true,
          onChanged: (_) => setState(() => _error = ''),
        ),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final c in suggestions)
            ActionChip(label: Text(c), onPressed: () => setState(() => _category.text = c), visualDensity: VisualDensity.compact),
        ]),
        AppTextField(controller: _category, label: 'Category Name', icon: Icons.category_rounded),
        const Text('Payment Mode', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.muted)),
        ChoiceChips<String>(options: _paymentModes, selected: _mode, onSelected: (m) => setState(() => _mode = m), labelFor: (m) => m),
        AppTextField(controller: _desc, label: 'Description Note / Customer Name', icon: Icons.notes_rounded),
        FormError(_error),
      ],
    );
  }
}
