import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets.dart';
import 'home_page.dart' show PendingPaymentRow;
import 'link_page.dart';
import 'payment_forms.dart';

// ---------- participants tab ----------

class ParticipantsTab extends StatefulWidget {
  const ParticipantsTab({super.key, required this.group});
  final Group group;

  @override
  State<ParticipantsTab> createState() => _ParticipantsTabState();
}

class _ParticipantsTabState extends State<ParticipantsTab> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  String _error = '';
  String _justAdded = '';

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  void _add() {
    setState(() => _error = '');
    if (_email.text.trim().isNotEmpty &&
        !emailPattern.hasMatch(_email.text.trim())) {
      setState(() => _error = 'That email doesn’t look right.');
      return;
    }
    final added = context.read<Store>().addToGroup(
      widget.group.id,
      _name.text.trim(),
      _email.text.trim(),
    );
    setState(() {
      _justAdded = added.id;
      _name.clear();
      _email.clear();
    });
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final owner = store.ownerParticipant(widget.group.id);
    final people = store.participants
        .where((p) => p.groupId == widget.group.id && p.id != owner?.id)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle('Add a participant'),
              const SizedBox(height: 12),
              Field(
                label: 'Name',
                controller: _name,
                hint: 'e.g. Taylor Brooks',
                maxLength: 100,
                onChanged: (_) => setState(() {}),
              ),
              Field(
                label: 'Email (optional, so you can email their link)',
                controller: _email,
                keyboard: TextInputType.emailAddress,
              ),
              FormError(_error),
              FilledButton(
                onPressed: _name.text.trim().isEmpty ? null : _add,
                child: const Text('Add and create link'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          color: purpleSoft,
          child: const Row(
            children: [
              Icon(Icons.lock_outline, color: purple),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Each person gets their own private link. No account needed, and it only shows their share.',
                  style: TextStyle(color: purple, fontSize: 13.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text:
                    '${people.length} ${people.length == 1 ? 'participant' : 'participants'} ',
              ),
              const TextSpan(
                text: '+ you (owner)',
                style: TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (people.isEmpty)
          const Panel(
            child: MutedText(
              'Nobody here yet. Add the people going on the trip and send them their links.',
              size: 15,
            ),
          ),
        for (final p in people)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _PersonCard(
              person: p,
              group: widget.group,
              highlight: p.id == _justAdded,
            ),
          ),
      ],
    );
  }
}

class _PersonCard extends StatefulWidget {
  const _PersonCard({
    required this.person,
    required this.group,
    required this.highlight,
  });
  final Participant person;
  final Group group;
  final bool highlight;

  @override
  State<_PersonCard> createState() => _PersonCardState();
}

class _PersonCardState extends State<_PersonCard> {
  bool _editing = false;
  late final _name = TextEditingController(text: widget.person.name);
  late final _email = TextEditingController(text: widget.person.email ?? '');
  String _error = '';
  bool _copied = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  String get _link => '${Api.instance.webUrl}/p/${widget.person.accessToken}';

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _link));
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  /// opens their email app with the link filled in
  Future<void> _emailLink(String ownerName) async {
    final person = widget.person;
    final uri = Uri(
      scheme: 'mailto',
      path: person.email,
      query:
          'subject=${Uri.encodeComponent('Your share of ${widget.group.name}')}&body=${Uri.encodeComponent('Hi ${person.name},\n\n$ownerName added you to ${widget.group.name} on Owvana. Here’s your private link showing what you owe:\n\n$_link\n\nNo account needed.')}',
    );
    await launchUrl(uri);
  }

  void _saveEdit() {
    if (_name.text.trim().isEmpty) return;
    if (_email.text.trim().isNotEmpty &&
        !emailPattern.hasMatch(_email.text.trim())) {
      setState(() => _error = 'That email doesn’t look right.');
      return;
    }
    context.read<Store>().updateParticipant(
      widget.person.id,
      _name.text.trim(),
      _email.text.trim(),
    );
    setState(() {
      _error = '';
      _editing = false;
    });
  }

  void _remove() {
    if (!context.read<Store>().removeFromGroup(widget.person.id)) {
      setState(
        () => _error =
            '${widget.person.name} is on an expense or payment, so take them off those first.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final person = widget.person;
    final balance = store.participantBalance(person.id);
    final pending = person.accessToken.startsWith('pending-');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: widget.highlight ? teal : lineSoft,
          width: widget.highlight ? 2 : 1,
        ),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(name: person.name, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    MutedText(person.email ?? 'No email on file', size: 13),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Owes',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  Text(
                    money(balance.balance),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          StatusBadge(
            balance.status,
            label: balance.status == 'sent'
                ? 'Sent ${money(balance.waiting)} · check it'
                : null,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              pending ? 'Creating link…' : _link,
              style: const TextStyle(fontSize: 12.5, color: muted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 38)),
                onPressed: pending ? null : _copy,
                icon: Icon(_copied ? Icons.check : Icons.copy, size: 16),
                label: Text(_copied ? 'Copied' : 'Copy link'),
              ),
              if (person.email != null)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 38),
                  ),
                  onPressed: pending
                      ? null
                      : () => _emailLink(store.user?.name ?? 'Your friend'),
                  icon: const Icon(Icons.mail_outline, size: 16),
                  label: const Text('Email link'),
                ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 38),
                ),
                onPressed: pending
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ParticipantLinkPage(
                            token: person.accessToken,
                            preview: true,
                          ),
                        ),
                      ),
                icon: const Icon(Icons.visibility_outlined, size: 16),
                label: const Text('Preview'),
              ),
            ],
          ),
          if (_editing) ...[
            const SizedBox(height: 14),
            Field(label: 'Name', controller: _name),
            Field(
              label: 'Email',
              controller: _email,
              keyboard: TextInputType.emailAddress,
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _saveEdit,
                    child: const Text('Save'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _editing = false),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ] else
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _editing = true),
                  child: const Text('Edit'),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: errorRed),
                  onPressed: _remove,
                  child: const Text('Remove'),
                ),
              ],
            ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: FormError(_error),
            ),
        ],
      ),
    );
  }
}

// ---------- payments tab ----------

class PaymentsTab extends StatelessWidget {
  const PaymentsTab({super.key, required this.group});
  final Group group;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final stats = store.groupStats(group.id);
    final owner = store.ownerParticipant(group.id);
    final people = store.participants
        .where((p) => p.groupId == group.id && p.id != owner?.id)
        .toList();
    final payments = store.payments
        .where((p) => p.groupId == group.id)
        .toList();
    final pending = payments
        .where((p) => p.status == 'sent' && store.paymentTo(p) == owner?.id)
        .toList();
    final history = [...payments]
      ..sort((a, b) => (b.sentAt ?? '').compareTo(a.sentAt ?? ''));
    String shortName(String id) =>
        id == owner?.id ? 'you' : firstName(store.participantName(id));
    final iOwe = owner == null
        ? <Debt>[]
        : store.debtsFrom(owner.id).where((d) => d.remaining > 0).toList();

    String historyLine(Payment p) {
      if (p.recordedByOwner) {
        return 'Recorded by you ${shortDate(p.paidAt ?? '')}';
      }
      if (p.status == 'confirmed') {
        return 'Confirmed ${shortDate(p.paidAt ?? '')}';
      }
      final to = store.paymentTo(p);
      if (p.status == 'disputed') {
        return 'Marked sent ${shortDate(p.sentAt ?? '')} · ${to == owner?.id ? 'you said it never arrived' : '${shortName(to)} said it never arrived'}';
      }
      if (to != owner?.id) {
        return 'Marked sent ${shortDate(p.sentAt ?? '')} · waiting on ${shortName(to)} to confirm';
      }
      return 'Marked sent ${shortDate(p.sentAt ?? '')}';
    }

    final confirmedPct = stats.owed > 0
        ? (stats.confirmed / stats.owed * 100).clamp(0, 100).toDouble()
        : 0.0;
    final sentPct = stats.owed > 0
        ? (stats.waiting / stats.owed * 100)
              .clamp(0, 100 - confirmedPct)
              .toDouble()
        : 0.0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (pending.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Panel(
              color: const Color(0xFFFFF8EC),
              child: Column(
                children: [
                  for (final p in pending) PendingPaymentRow(payment: p),
                ],
              ),
            ),
          ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Summary(
                    label: 'Marked sent',
                    amount: stats.sent,
                    color: amber,
                  ),
                  _Summary(
                    label: 'Confirmed',
                    amount: stats.confirmed,
                    color: green,
                  ),
                  _Summary(label: 'Owed to you', amount: stats.owed),
                ],
              ),
              const SizedBox(height: 14),
              ProgressBar(
                confirmedPct: confirmedPct,
                sentPct: sentPct,
                height: 10,
              ),
              const SizedBox(height: 8),
              const MutedText(
                'Only confirmed payments lower someone’s balance.',
                size: 13,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: SectionTitle('Balances'),
              ),
              if (people.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: MutedText(
                    'Add people to the group to see their balances.',
                  ),
                ),
              for (final p in people) ...[
                const Divider(),
                Builder(
                  builder: (_) {
                    final b = store.pairBalance(p.id, owner?.id ?? '');
                    return Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Avatar(name: p.name, size: 38),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  firstName(p.name),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                MutedText(
                                  'Owed ${money(b.owed)} · confirmed ${money(b.confirmed)}',
                                  size: 12.5,
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                money(b.balance),
                                style: TextStyle(
                                  fontWeight: b.balance > 0
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: b.balance > 0 ? ink : muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              StatusBadge(b.status),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
        if (owner != null && iOwe.isNotEmpty) ...[
          const SizedBox(height: 14),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('You owe'),
                const SizedBox(height: 6),
                for (final d in iOwe)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(firstName(store.participantName(d.to))),
                        ),
                        Text(
                          money(d.remaining),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 28),
                SendPaymentForm(me: owner),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        RecordPaymentForm(group: group),
        const SizedBox(height: 14),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Payment history'),
              const SizedBox(height: 8),
              if (history.isEmpty) const MutedText('No payments yet.'),
              for (final p in history)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text:
                                        '${firstName(store.participantName(p.participantId))} to ${shortName(store.paymentTo(p))} · ${money(p.amount)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextSpan(text: ' · ${p.paymentMethod}'),
                                ],
                              ),
                            ),
                            MutedText(historyLine(p), size: 12.5),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(p.status),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle('How payments work'),
              SizedBox(height: 8),
              Text(
                '1. Whoever owes pays outside the app and taps “I sent it.”',
              ),
              SizedBox(height: 6),
              Text(
                '2. Whoever receives it confirms it arrived, or disputes it.',
              ),
              SizedBox(height: 6),
              Text('3. A disputed payment goes back to unpaid.'),
            ],
          ),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.label, required this.amount, this.color});
  final String label;
  final double amount;
  final Color? color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: muted, fontSize: 12)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            money(amount),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}

// ---------- categories tab ----------

class CategoriesTab extends StatefulWidget {
  const CategoriesTab({super.key, required this.group});
  final Group group;

  @override
  State<CategoriesTab> createState() => _CategoriesTabState();
}

class _CategoriesTabState extends State<CategoriesTab> {
  final _name = TextEditingController();
  String _color = tagColors[4];
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool _isTaken(List<Category> categories, String value, [String? except]) =>
      categories.any(
        (c) => c.id != except && c.name.toLowerCase() == value.toLowerCase(),
      );

  void _add(List<Category> categories) {
    setState(() => _error = '');
    if (_isTaken(categories, _name.text.trim())) {
      setState(() => _error = 'This group already has that category.');
      return;
    }
    context.read<Store>().createCategory(
      widget.group.id,
      _name.text.trim(),
      _color,
    );
    setState(() => _name.clear());
    FocusScope.of(context).unfocus();
  }

  void _rename(Category c, List<Category> categories) {
    final controller = TextEditingController(text: c.name);
    final store = context.read<Store>();
    String error = '';
    showSheet(
      context,
      title: 'Rename category',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Field(
              label: 'Name',
              controller: controller,
              maxLength: 50,
              autofocus: true,
            ),
            FormError(error),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isEmpty) return;
                if (_isTaken(categories, value, c.id)) {
                  setState(
                    () => error = 'This group already has that category.',
                  );
                  return;
                }
                store.renameCategory(c.id, value);
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  Future<void> _delete(Category c) async {
    final store = context.read<Store>();
    final count = store.expenses.where((e) => e.categoryId == c.id).length;
    final ok = await confirmDialog(
      context,
      title: 'Delete ${c.name}?',
      message: count == 0
          ? 'No expenses use it.'
          : '$count ${count == 1 ? 'expense uses' : 'expenses use'} it. They’ll become uncategorized.',
      confirmLabel: 'Yes, delete it',
      cancelLabel: 'Keep it',
    );
    if (ok) store.deleteCategory(c.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final categories = store.groupCategories(widget.group.id);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle('New category for this group'),
              const SizedBox(height: 12),
              Field(
                label: 'Name',
                controller: _name,
                hint: 'Souvenirs',
                maxLength: 50,
                onChanged: (_) => setState(() {}),
              ),
              const Text(
                'Tag color',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final c in tagColors)
                    GestureDetector(
                      onTap: () => setState(() => _color = c),
                      child: Container(
                        width: 36,
                        height: 36,
                        margin: const EdgeInsets.only(right: 10),
                        decoration: BoxDecoration(
                          color: hexColor(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _color == c ? ink : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: _color == c
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              FormError(_error),
              FilledButton(
                onPressed: _name.text.trim().isEmpty
                    ? null
                    : () => _add(categories),
                child: const Text('Add category'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const MutedText(
          'Every group starts with the default categories. Add your own for this group.',
        ),
        const SizedBox(height: 10),
        for (final c in categories)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Builder(
              builder: (_) {
                final expenses = store.expenses
                    .where(
                      (e) =>
                          e.groupId == widget.group.id && e.categoryId == c.id,
                    )
                    .toList();
                final isDefault = c.groupId == null;
                return Panel(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CategoryTag(category: c),
                          const Spacer(),
                          if (isDefault)
                            const Text(
                              'Default',
                              style: TextStyle(color: muted, fontSize: 12.5),
                            )
                          else ...[
                            TextButton(
                              onPressed: () => _rename(c, categories),
                              child: const Text('Rename'),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: errorRed,
                              ),
                              onPressed: () => _delete(c),
                              child: const Text('Delete'),
                            ),
                          ],
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: MutedText(
                              '${expenses.length} ${expenses.length == 1 ? 'expense' : 'expenses'}${isDefault ? '' : ' · custom'}',
                              size: 13,
                            ),
                          ),
                          Text(
                            money(sumCents(expenses.map((e) => e.totalAmount))),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
