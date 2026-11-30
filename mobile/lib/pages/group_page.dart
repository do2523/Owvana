import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets.dart';
import 'expense_form_page.dart';
import 'group_tabs.dart';

const splitLabels = {
  SplitType.equal: 'Equal',
  SplitType.exact: 'Exact',
  SplitType.percent: 'Percent',
  SplitType.shares: 'Shares',
};

/// banner + tabs that are on every group screen
class GroupPage extends StatefulWidget {
  const GroupPage({super.key, required this.groupId, this.initialTab = 0});
  final String groupId;
  final int initialTab;

  @override
  State<GroupPage> createState() => _GroupPageState();
}

class _GroupPageState extends State<GroupPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 4,
    vsync: this,
    initialIndex: widget.initialTab,
  )..addListener(() => setState(() {}));

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final group = store.groupById(widget.groupId);
    // the group was deleted, nothing to show
    if (group == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      });
      return const Scaffold(body: SizedBox.shrink());
    }

    final scene = sceneFor(group.id, group.scene);
    final style = sceneStyles[scene]!;
    final stats = store.groupStats(group.id);
    final owner = store.ownerParticipant(group.id);
    final people = store.participants
        .where((p) => p.groupId == group.id)
        .toList();

    return Scaffold(
      floatingActionButton: _tabs.index == 0
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ExpenseFormPage(groupId: group.id),
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Add expense'),
              backgroundColor: style.accent,
            )
          : null,
      body: Column(
        children: [
          const SyncErrorBanner(),
          SceneBanner(
            scene: scene,
            padding: EdgeInsets.fromLTRB(
              4,
              MediaQuery.of(context).padding.top +
                  (store.syncError.isEmpty ? 4 : 0),
              8,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const Spacer(),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => showEditGroup(context, group),
                      child: const Text('Edit or delete'),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 8, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${stats.ongoing ? 'Ongoing · ' : (stats.start != null ? '${dateRange(stats.start!, stats.end!, withYear: true)} · ' : '')}you’re the owner',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 13,
                              ),
                            ),
                          ),
                          for (final p in people.take(5))
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Avatar(
                                name: p.name,
                                size: 26,
                                isYou: p.id == owner?.id,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white70,
                  indicatorColor: Colors.white,
                  dividerColor: Colors.transparent,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                  tabs: const [
                    Tab(text: 'Expenses'),
                    Tab(text: 'People'),
                    Tab(text: 'Payments'),
                    Tab(text: 'Categories'),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                ExpensesTab(group: group),
                ParticipantsTab(group: group),
                PaymentsTab(group: group),
                CategoriesTab(group: group),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// edit sheet: rename, pick a background, or delete the group
void showEditGroup(BuildContext context, Group group) {
  final store = context.read<Store>();
  final name = TextEditingController(text: group.name);
  var scene = sceneFor(group.id, group.scene);
  final stats = store.groupStats(group.id);

  showSheet(
    context,
    title: 'Edit group',
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Field(
            label: 'Group name',
            controller: name,
            maxLength: 100,
            onChanged: (_) => setState(() {}),
          ),
          const Text(
            'Background',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (key, label) in sceneOptions)
                GestureDetector(
                  onTap: () => setState(() => scene = key),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          gradient: LinearGradient(
                            colors: sceneStyles[key]!.colors,
                          ),
                          border: Border.all(
                            color: scene == key ? teal : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: scene == key
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 20,
                              )
                            : null,
                      ),
                      const SizedBox(height: 3),
                      Text(label, style: const TextStyle(fontSize: 11.5)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: name.text.trim().isEmpty
                ? null
                : () {
                    store.updateGroup(group.id, name.text.trim(), scene);
                    Navigator.pop(ctx);
                  },
            child: const Text('Save'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: errorRed),
            onPressed: () async {
              final ok = await confirmDialog(
                ctx,
                title: 'Delete ${group.name}?',
                message:
                    'This permanently deletes the group, its ${stats.expenseCount} ${stats.expenseCount == 1 ? 'expense' : 'expenses'} and all of its payments. Everyone’s private links stop working too. You can’t undo this.',
                confirmLabel: 'Yes, delete it',
                cancelLabel: 'Keep group',
              );
              if (ok) {
                store.deleteGroup(group.id);
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Delete group'),
          ),
        ],
      ),
    ),
  ).whenComplete(name.dispose);
}

// ---------- expenses tab ----------

class ExpensesTab extends StatefulWidget {
  const ExpensesTab({super.key, required this.group});
  final Group group;

  @override
  State<ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends State<ExpensesTab> {
  String _search = '';
  String _paidBy = '';
  String _sort = 'newest';
  String _categoryId = '';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final group = widget.group;
    final stats = store.groupStats(group.id);
    final owner = store.ownerParticipant(group.id);
    final people = store.participants
        .where((p) => p.groupId == group.id)
        .toList();
    final categories = store.groupCategories(group.id);
    final all = store.expenses.where((e) => e.groupId == group.id).toList();

    String label(String id) =>
        id == owner?.id ? 'You' : firstName(store.participantName(id));

    final filtered =
        all
            .where(
              (e) =>
                  e.title.toLowerCase().contains(_search.trim().toLowerCase()),
            )
            .where((e) => _paidBy.isEmpty || e.paidBy == _paidBy)
            .where((e) => _categoryId.isEmpty || e.categoryId == _categoryId)
            .toList()
          ..sort((a, b) {
            switch (_sort) {
              case 'oldest':
                return a.expenseDate.compareTo(b.expenseDate);
              case 'highest':
                return b.totalAmount.compareTo(a.totalAmount);
              case 'lowest':
                return a.totalAmount.compareTo(b.totalAmount);
              default:
                final byDate = b.expenseDate.compareTo(a.expenseDate);
                return byDate != 0
                    ? byDate
                    : b.createdAt.compareTo(a.createdAt);
            }
          });

    // chart numbers, biggest category first
    final breakdown =
        categories
            .map(
              (c) => (
                category: c,
                amount: sumCents(
                  all
                      .where((e) => e.categoryId == c.id)
                      .map((e) => e.totalAmount),
                ),
              ),
            )
            .where((row) => row.amount > 0)
            .toList()
          ..sort((a, b) => b.amount.compareTo(a.amount));
    final uncategorized = sumCents(
      all.where((e) => e.categoryId == null).map((e) => e.totalAmount),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        SizedBox(
          height: 120,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _Tile(
                label: 'Total spent',
                amount: stats.total,
                sub:
                    '${stats.expenseCount} ${stats.expenseCount == 1 ? 'expense' : 'expenses'}',
              ),
              _Tile(
                label: 'Marked sent',
                amount: stats.sent,
                sub: '${money(stats.waiting)} waiting on you',
                color: amber,
              ),
              _Tile(
                label: 'Confirmed',
                amount: stats.confirmed,
                sub: 'of ${money(stats.owed)} owed to you',
                color: green,
              ),
              _Tile(
                label: 'Still owed',
                amount: stats.stillOwed,
                sub: 'owed minus confirmed',
                color: errorRed,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          decoration: const InputDecoration(
            hintText: 'Search expenses',
            prefixIcon: Icon(Icons.search),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _search = v),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Mini<String>(
                label: 'Paid by',
                value: _paidBy,
                options: [
                  ('', 'Anyone'),
                  for (final p in people) (p.id, label(p.id)),
                ],
                onChanged: (v) => setState(() => _paidBy = v),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Mini<String>(
                label: 'Sort',
                value: _sort,
                options: const [
                  ('newest', 'Newest first'),
                  ('oldest', 'Oldest first'),
                  ('highest', 'Highest amount'),
                  ('lowest', 'Lowest amount'),
                ],
                onChanged: (v) => setState(() => _sort = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: _categoryId.isEmpty,
                  onSelected: (_) => setState(() => _categoryId = ''),
                ),
              ),
              for (final c in categories)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(c.name),
                    selected: _categoryId == c.id,
                    backgroundColor: tagBackground(hexColor(c.color)),
                    selectedColor: hexColor(c.color).withValues(alpha: 0.4),
                    labelStyle: TextStyle(
                      color: tagForeground(hexColor(c.color)),
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide.none,
                    onSelected: (_) => setState(
                      () => _categoryId = _categoryId == c.id ? '' : c.id,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (all.isEmpty)
          Panel(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const MutedText('No expenses yet.', size: 15),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ExpenseFormPage(groupId: group.id),
                    ),
                  ),
                  child: const Text('Add the first one'),
                ),
              ],
            ),
          )
        else if (filtered.isEmpty)
          const Panel(
            child: Center(
              child: MutedText('Nothing matches those filters.', size: 15),
            ),
          )
        else
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < filtered.length; i++) ...[
                  if (i > 0) const Divider(),
                  _ExpenseRow(
                    expense: filtered[i],
                    group: group,
                    paidByLabel: label(filtered[i].paidBy),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 20),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Spending by category'),
              const SizedBox(height: 10),
              if (breakdown.isEmpty && uncategorized == 0)
                const MutedText('Add an expense to see this.')
              else ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: SizedBox(
                    height: 14,
                    child: Row(
                      children: [
                        for (final row in breakdown)
                          Expanded(
                            flex: (row.amount * 100).round(),
                            child: Container(
                              color: hexColor(row.category.color),
                            ),
                          ),
                        if (uncategorized > 0)
                          Expanded(
                            flex: (uncategorized * 100).round(),
                            child: Container(color: const Color(0xFFC6CAD6)),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final row in breakdown)
                  _LegendRow(
                    color: hexColor(row.category.color),
                    name: row.category.name,
                    amount: row.amount,
                  ),
                if (uncategorized > 0)
                  _LegendRow(
                    color: const Color(0xFFC6CAD6),
                    name: 'No category',
                    amount: uncategorized,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.amount,
    required this.sub,
    this.color,
  });
  final String label;
  final double amount;
  final String sub;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 170,
      margin: const EdgeInsets.only(right: 10),
      child: Panel(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(color: muted, fontSize: 12.5)),
            Text(
              money(amount),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: color,
              ),
            ),
            Text(
              sub,
              style: const TextStyle(color: muted, fontSize: 11.5),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _Mini<T> extends StatelessWidget {
  const _Mini({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final String label;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: options.any((o) => o.$1 == value) ? value : null,
      isExpanded: true,
      isDense: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: [
        for (final o in options)
          DropdownMenuItem<T>(
            value: o.$1,
            child: Text(o.$2, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => v == null ? null : onChanged(v),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.name,
    required this.amount,
  });
  final Color color;
  final String name;
  final double amount;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(name)),
        Text(
          money(amount),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({
    required this.expense,
    required this.group,
    required this.paidByLabel,
  });
  final Expense expense;
  final Group group;
  final String paidByLabel;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final category = store.categories
        .where((c) => c.id == expense.categoryId)
        .firstOrNull;
    final count = store.expenseSplits
        .where((s) => s.expenseId == expense.id)
        .length;
    return InkWell(
      onTap: () => _showDetails(context),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  MutedText(
                    '${shortDate(expense.expenseDate)} · paid by $paidByLabel · ${splitLabels[expense.splitType]} · $count',
                  ),
                  if (category != null) ...[
                    const SizedBox(height: 6),
                    CategoryTag(category: category),
                  ],
                ],
              ),
            ),
            Text(
              money(expense.totalAmount),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetails(BuildContext context) {
    final store = context.read<Store>();
    final owner = store.ownerParticipant(group.id);
    String label(String id) =>
        id == owner?.id ? 'You' : store.participantName(id);
    final splits = store.expenseSplits
        .where((s) => s.expenseId == expense.id)
        .toList();
    const howSplit = {
      SplitType.equal: 'split equally',
      SplitType.exact: 'split by exact amounts',
      SplitType.percent: 'split by percent',
      SplitType.shares: 'split by shares',
    };

    showSheet(
      context,
      title: expense.title,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            money(expense.totalAmount),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          MutedText(
            'Paid by ${label(expense.paidBy).toLowerCase() == 'you' ? 'you' : label(expense.paidBy)} · ${howSplit[expense.splitType]} · ${longDate(expense.expenseDate)}',
          ),
          const SizedBox(height: 14),
          const Text(
            'Who owes what',
            style: TextStyle(fontWeight: FontWeight.w700, color: teal),
          ),
          for (final s in splits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(child: Text(label(s.participantId))),
                  Text(
                    money(s.amountOwed),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      ExpenseFormPage(groupId: group.id, expenseId: expense.id),
                ),
              );
            },
            child: const Text('Edit this expense'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: errorRed),
            onPressed: () async {
              final ok = await confirmDialog(
                ctx,
                title: 'Delete ${expense.title}?',
                message:
                    'This takes ${money(expense.totalAmount)} off the group total and off everyone’s share. You can’t undo this.',
                confirmLabel: 'Yes, delete it',
                cancelLabel: 'Keep expense',
              );
              if (ok) {
                store.deleteExpense(expense.id);
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Delete expense'),
          ),
        ],
      ),
    );
  }
}
