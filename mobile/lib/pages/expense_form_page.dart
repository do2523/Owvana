import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets.dart';

const _modes = [
  (SplitType.equal, 'Equal'),
  (SplitType.exact, 'Exact \$'),
  (SplitType.percent, 'Percent'),
  (SplitType.shares, 'Shares'),
];

/// add a new expense, or edit one when [expenseId] is given
class ExpenseFormPage extends StatefulWidget {
  const ExpenseFormPage({super.key, required this.groupId, this.expenseId});
  final String groupId;
  final String? expenseId;

  @override
  State<ExpenseFormPage> createState() => _ExpenseFormPageState();
}

class _ExpenseFormPageState extends State<ExpenseFormPage> {
  late final Store _store = context.read<Store>();
  late final List<Participant> _people = _store.participants
      .where((p) => p.groupId == widget.groupId)
      .toList();
  late final Participant? _owner = _store.ownerParticipant(widget.groupId);
  late final Expense? _existing = _store.expenses
      .where((e) => e.id == widget.expenseId && e.groupId == widget.groupId)
      .firstOrNull;

  late final _total = TextEditingController(
    text: _existing == null ? '' : _existing.totalAmount.toString(),
  );
  late final _title = TextEditingController(text: _existing?.title ?? '');
  late String _date = _existing?.expenseDate ?? today();
  late String _paidBy = _existing?.paidBy ?? _owner?.id ?? '';
  late String _categoryId = _existing?.categoryId ?? '';
  late SplitType _mode = _existing?.splitType ?? SplitType.equal;

  // values are kept as typed text so the inputs don't fight you while typing
  late final Map<String, bool> _checked;
  late final Map<String, TextEditingController> _values;
  late final Map<String, int> _shares;

  @override
  void initState() {
    super.initState();
    final splits = _existing == null
        ? <ExpenseSplit>[]
        : _store.expenseSplits
              .where((s) => s.expenseId == _existing.id)
              .toList();
    ExpenseSplit? splitFor(String id) =>
        splits.where((s) => s.participantId == id).firstOrNull;
    _checked = {
      for (final p in _people)
        p.id: _existing != null ? splitFor(p.id) != null : true,
    };
    _values = {
      for (final p in _people)
        p.id: TextEditingController(
          text:
              splitFor(p.id) == null ||
                  _existing?.splitType == SplitType.shares ||
                  _existing?.splitType == SplitType.equal
              ? ''
              : _plain(splitFor(p.id)!.splitValue),
        ),
    };
    _shares = {
      for (final p in _people)
        p.id: _existing?.splitType == SplitType.shares
            ? (splitFor(p.id)?.splitValue.round() ?? 1)
            : 1,
    };
  }

  @override
  void dispose() {
    _total.dispose();
    _title.dispose();
    for (final c in _values.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  double get _amount => round2(double.tryParse(_total.text) ?? 0);

  List<SplitRow> get _rows => [
    for (final p in _people)
      SplitRow(
        participantId: p.id,
        included: _checked[p.id] ?? false,
        value: switch (_mode) {
          SplitType.shares => (_shares[p.id] ?? 1).toDouble(),
          SplitType.equal => 1,
          _ => double.tryParse(_values[p.id]!.text) ?? 0,
        },
      ),
  ];

  String _name(String id) {
    if (id == _owner?.id) return 'You (${firstName(_store.user?.name ?? '')})';
    return _people.where((p) => p.id == id).firstOrNull?.name ?? '';
  }

  void _switchMode(SplitType next) {
    // start percent and exact off evenly so you only have to change the ones that are different
    if ((next == SplitType.percent || next == SplitType.exact) &&
        next != _mode) {
      final active = _rows.where((r) => r.included).toList();
      if (active.isNotEmpty) {
        final even = allocate(
          next == SplitType.percent ? 100 : _amount,
          active.map((_) => 1.0).toList(),
        );
        for (var i = 0; i < active.length; i++) {
          _values[active[i].participantId]!.text = even[i].toStringAsFixed(2);
        }
      }
    }
    setState(() => _mode = next);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: toDate(_date),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _date = DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  void _newCategory() {
    final name = TextEditingController();
    showSheet(
      context,
      title: 'New category',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Field(
              label: 'Name',
              controller: name,
              maxLength: 50,
              autofocus: true,
              onChanged: (_) => setSheet(() {}),
            ),
            FilledButton(
              onPressed: name.text.trim().isEmpty
                  ? null
                  : () {
                      final used = _store
                          .groupCategories(widget.groupId)
                          .length;
                      final created = _store.createCategory(
                        widget.groupId,
                        name.text.trim(),
                        tagColors[used % tagColors.length],
                      );
                      setState(() => _categoryId = created.id);
                      Navigator.pop(ctx);
                    },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    ).whenComplete(name.dispose);
  }

  void _save(bool canSave) {
    if (!canSave) return;
    _store.saveExpense(
      expenseId: _existing?.id,
      groupId: widget.groupId,
      title: _title.text.trim(),
      totalAmount: _amount,
      expenseDate: _date,
      paidBy: _paidBy,
      categoryId: _categoryId.isEmpty ? null : _categoryId,
      splitType: _mode,
      rows: _rows,
    );
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final existing = _existing;
    if (existing == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Delete this expense?',
      message:
          '${existing.title} comes off everyone’s balance. You can’t undo it.',
      confirmLabel: 'Yes, delete',
      cancelLabel: 'Keep it',
    );
    if (ok) {
      _store.deleteExpense(existing.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  String _hint(int activeCount, double shareTotal) {
    switch (_mode) {
      case SplitType.equal:
        return '$activeCount ${activeCount == 1 ? 'person' : 'people'} × ${money(activeCount > 0 ? _amount / activeCount : 0)}. Uncheck anyone who wasn’t part of it.';
      case SplitType.exact:
        return 'Type what each person owes. It has to add up to the total.';
      case SplitType.percent:
        return 'Type each person’s percent. It has to add up to 100%.';
      case SplitType.shares:
        final n = shareTotal.round();
        return '$n ${n == 1 ? 'share' : 'shares'} × ${money(shareTotal > 0 ? _amount / shareTotal : 0)}. Give someone 2 if they brought a guest.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = _store.groupById(widget.groupId);
    final categories = _store.groupCategories(widget.groupId);
    final rows = _rows;
    final split = _store.computeSplit(_amount, _mode, rows);
    final active = rows.where((r) => r.included).toList();
    final shareTotal = active.fold<double>(0, (sum, r) => sum + r.value);
    final canSave =
        _title.text.trim().isNotEmpty &&
        _date.isNotEmpty &&
        _paidBy.isNotEmpty &&
        _amount > 0 &&
        split.balanced;

    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? 'Add an expense' : 'Edit expense'),
        actions: [
          if (_existing != null)
            IconButton(
              tooltip: 'Delete expense',
              icon: const Icon(Icons.delete_outline, color: errorRed),
              onPressed: _delete,
            ),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (group != null) MutedText(group.name),
            const SizedBox(height: 10),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _StepTitle(1, 'Details'),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _total,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: amountFormatters,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Total amount',
                      prefixText: '\$ ',
                      hintText: '0.00',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Field(
                    label: 'Title',
                    controller: _title,
                    hint: 'Sunset boat tour',
                    maxLength: 255,
                    onChanged: (_) => setState(() {}),
                  ),
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(10),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Date',
                        suffixIcon: Icon(
                          Icons.calendar_today_outlined,
                          size: 20,
                        ),
                      ),
                      child: Text(longDate(_date)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Dropdown<String>(
                    label: 'Paid by',
                    value: _paidBy,
                    options: [for (final p in _people) (p.id, _name(p.id))],
                    onChanged: (v) => setState(() => _paidBy = v),
                  ),
                  const Text(
                    'Category',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final c in categories)
                        ChoiceChip(
                          label: Text(c.name),
                          selected: _categoryId == c.id,
                          showCheckmark: true,
                          backgroundColor: tagBackground(hexColor(c.color)),
                          selectedColor: hexColor(
                            c.color,
                          ).withValues(alpha: 0.4),
                          labelStyle: TextStyle(
                            color: tagForeground(hexColor(c.color)),
                            fontWeight: FontWeight.w600,
                          ),
                          side: BorderSide.none,
                          onSelected: (_) => setState(
                            () => _categoryId = _categoryId == c.id ? '' : c.id,
                          ),
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 16),
                        label: const Text('New'),
                        onPressed: _newCategory,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _StepTitle(2, 'Split it'),
                  const SizedBox(height: 14),
                  SegmentedButton<SplitType>(
                    showSelectedIcon: false,
                    segments: [
                      for (final (type, label) in _modes)
                        ButtonSegment(
                          value: type,
                          label: Text(
                            label,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) => _switchMode(s.first),
                  ),
                  const SizedBox(height: 10),
                  MutedText(_hint(active.length, shareTotal), size: 13),
                  const SizedBox(height: 6),
                  for (final p in _people) _personRow(p, split),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: split.balanced ? greenSoft : coralSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _mode == SplitType.percent &&
                                    split.percentTotal != 100
                                ? 'Percents add up to ${_plain(split.percentTotal)}% of 100%'
                                : 'Split total ${money(split.splitTotal)} of ${money(_amount)}',
                            style: TextStyle(
                              color: split.balanced ? green : errorRed,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          split.balanced ? '✓ Balanced' : 'Doesn’t add up yet',
                          style: TextStyle(
                            color: split.balanced ? green : errorRed,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: canSave ? () => _save(canSave) : null,
              child: const Text('Save expense'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _personRow(Participant p, SplitResult split) {
    final included = _checked[p.id] ?? false;
    final isYou = p.id == _owner?.id;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: _mode == SplitType.shares && included && (_shares[p.id] ?? 1) > 1
            ? tealSoft
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Checkbox(
            value: included,
            onChanged: (v) => setState(() => _checked[p.id] = v ?? false),
          ),
          Avatar(name: p.name, size: 34, isYou: isYou),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isYou ? 'You' : p.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (_mode == SplitType.shares && included)
            Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: () => setState(
                    () => _shares[p.id] = ((_shares[p.id] ?? 1) - 1).clamp(
                      1,
                      999,
                    ),
                  ),
                ),
                Text(
                  '${_shares[p.id] ?? 1}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () =>
                      setState(() => _shares[p.id] = (_shares[p.id] ?? 1) + 1),
                ),
              ],
            ),
          if ((_mode == SplitType.exact || _mode == SplitType.percent) &&
              included)
            SizedBox(
              width: 76,
              child: TextField(
                controller: _values[p.id],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: amountFormatters,
                textAlign: TextAlign.right,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  prefixText: _mode == SplitType.exact ? '\$' : null,
                  suffixText: _mode == SplitType.percent ? '%' : null,
                ),
              ),
            ),
          SizedBox(
            width: 74,
            child: Text(
              included ? money(split.byPerson[p.id] ?? 0) : '—',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepTitle extends StatelessWidget {
  const _StepTitle(this.step, this.title);
  final int step;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: teal, shape: BoxShape.circle),
        child: Text(
          '$step',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    ],
  );
}
