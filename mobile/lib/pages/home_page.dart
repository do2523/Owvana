import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets.dart';
import 'group_page.dart';

/// bottom navigation: Groups (dashboard) and Profile
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const SyncErrorBanner(),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: const [DashboardPage(), ProfilePage()],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        backgroundColor: Colors.white,
        indicatorColor: tealSoft,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'Groups',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _ActivityItem {
  _ActivityItem(this.id, this.date, this.kind, this.name, this.amount);
  final String id;
  final String date;
  final String kind; // confirmed | disputed | expense
  final String name;
  final double amount;
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final user = store.user;
    final groups = store.groups.where((g) => g.ownerId == user?.id).toList();
    final groupIds = groups.map((g) => g.id).toSet();
    final stats = groups.map((g) => store.groupStats(g.id)).toList();
    final stillOwed = sumCents(stats.map((s) => s.stillOwed));
    final waiting = sumCents(stats.map((s) => s.waiting));
    final confirmed = sumCents(stats.map((s) => s.confirmed));

    // only payments coming to you, friends confirm their own
    final comingToMe = store.payments
        .where(
          (p) =>
              groupIds.contains(p.groupId) &&
              store.paymentTo(p) == store.ownerParticipant(p.groupId)?.id,
        )
        .toList();
    final pending = comingToMe.where((p) => p.status == 'sent').toList()
      ..sort((a, b) => (b.sentAt ?? '').compareTo(a.sentAt ?? ''));

    String personName(String id) => firstName(store.participantName(id));
    final activity = <_ActivityItem>[
      for (final p in comingToMe.where((p) => p.status != 'sent'))
        _ActivityItem(
          p.id,
          (p.status == 'confirmed' ? p.paidAt : p.sentAt) ?? '',
          p.status,
          personName(p.participantId),
          p.amount,
        ),
      for (final e in store.expenses.where((e) => groupIds.contains(e.groupId)))
        _ActivityItem(e.id, e.createdAt, 'expense', e.title, e.totalAmount),
    ]..sort((a, b) => b.date.compareTo(a.date));
    final recent = activity.take(5).toList();

    return Scaffold(
      appBar: AppBar(title: const Logo()),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newGroup(context),
        icon: const Icon(Icons.add),
        label: const Text('New group'),
      ),
      body: RefreshIndicator(
        onRefresh: () => store.loadOwnerData(force: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Text(
              'Hey ${firstName(user?.name ?? 'there')}, ${stillOwed > 0 ? 'you’re owed ${money(stillOwed)}' : 'you’re all settled up'}',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 92,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _StatCard(
                    icon: Icons.attach_money,
                    fg: errorRed,
                    bg: coralSoft,
                    label: 'Still owed to you',
                    amount: stillOwed,
                  ),
                  _StatCard(
                    icon: Icons.schedule,
                    fg: amber,
                    bg: amberSoft,
                    label: 'Sent, waiting on you',
                    amount: waiting,
                  ),
                  _StatCard(
                    icon: Icons.check,
                    fg: green,
                    bg: greenSoft,
                    label: 'Confirmed',
                    amount: confirmed,
                  ),
                ],
              ),
            ),
            if (pending.isNotEmpty) ...[
              const SizedBox(height: 20),
              Panel(
                color: const Color(0xFFFFF8EC),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionTitle(
                      'Needs confirmation',
                      trailing: _CountPill(pending.length),
                    ),
                    const SizedBox(height: 8),
                    for (final p in pending)
                      PendingPaymentRow(payment: p, showGroup: true),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            const SectionTitle('Your groups'),
            const SizedBox(height: 10),
            if (groups.isEmpty)
              Panel(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const MutedText(
                      'No groups yet. Create one for your next trip and add the people going.',
                      center: true,
                      size: 15,
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => _newGroup(context),
                      child: const Text('Create a group'),
                    ),
                  ],
                ),
              ),
            for (final g in groups)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _GroupCard(group: g),
              ),
            const SizedBox(height: 10),
            const SectionTitle('Recent activity'),
            const SizedBox(height: 10),
            Panel(
              child: recent.isEmpty
                  ? const MutedText('No activity yet.')
                  : Column(
                      children: [
                        for (final item in recent)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: switch (item.kind) {
                                    'confirmed' => _bold(
                                      'You confirmed ',
                                      '${item.name}’s ${money(item.amount)}',
                                    ),
                                    'disputed' => _bold(
                                      'You disputed ',
                                      '${item.name}’s ${money(item.amount)}',
                                    ),
                                    _ => _bold(
                                      'You added ',
                                      '${item.name} · ${money(item.amount)}',
                                    ),
                                  },
                                ),
                                const SizedBox(width: 8),
                                MutedText(shortDate(item.date), size: 13),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bold(String plain, String bold) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: plain),
        TextSpan(
          text: bold,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
    style: const TextStyle(fontSize: 14, height: 1.35),
  );

  void _newGroup(BuildContext context) {
    final name = TextEditingController();
    final store = context.read<Store>();
    final nav = Navigator.of(context);
    showSheet(
      context,
      title: 'New group',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MutedText('Give it a name, then add the people going.'),
            const SizedBox(height: 14),
            Field(
              label: 'Group name',
              controller: name,
              hint: 'Miami Spring Break',
              maxLength: 100,
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
            FilledButton(
              onPressed: name.text.trim().isEmpty
                  ? null
                  : () {
                      final group = store.createGroup(name.text.trim());
                      Navigator.pop(ctx);
                      // straight to the people tab so you can invite everyone
                      nav.push(
                        MaterialPageRoute(
                          builder: (_) =>
                              GroupPage(groupId: group.id, initialTab: 1),
                        ),
                      );
                    },
              child: const Text('Create group'),
            ),
          ],
        ),
      ),
    ).whenComplete(name.dispose);
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.fg,
    required this.bg,
    required this.label,
    required this.amount,
  });
  final IconData icon;
  final Color fg;
  final Color bg;
  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      margin: const EdgeInsets.only(right: 12),
      child: Panel(
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: fg, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(color: muted, fontSize: 12.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    money(amount),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: BoxDecoration(
      color: coral,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      '$count',
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
    ),
  );
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});
  final Group group;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final stats = store.groupStats(group.id);
    final owed = stats.owed;
    final allConfirmed = owed > 0 && stats.confirmed >= owed;
    final confirmedPct = owed > 0
        ? (stats.confirmed / owed * 100).clamp(0, 100).toDouble()
        : 0.0;
    final sentPct = owed > 0
        ? (stats.waiting / owed * 100).clamp(0, 100 - confirmedPct).toDouble()
        : 0.0;
    final range = stats.ongoing
        ? 'Ongoing'
        : (stats.start != null ? dateRange(stats.start!, stats.end!) : null);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => GroupPage(groupId: group.id))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SceneBanner(
              scene: sceneFor(group.id, group.scene),
              height: 96,
              child: Align(
                alignment: Alignment.topRight,
                child: range == null
                    ? null
                    : Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          range,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: MutedText(
                          '${stats.people} ${stats.people == 1 ? 'person' : 'people'} · ${stats.expenseCount} ${stats.expenseCount == 1 ? 'expense' : 'expenses'}',
                        ),
                      ),
                      Text(
                        money(stats.total),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ProgressBar(
                    confirmedPct: allConfirmed ? 100 : confirmedPct,
                    sentPct: allConfirmed ? 0 : sentPct,
                  ),
                  const SizedBox(height: 8),
                  if (allConfirmed)
                    Row(
                      children: [
                        const Icon(Icons.check, size: 15, color: green),
                        const SizedBox(width: 4),
                        const Text(
                          'All confirmed',
                          style: TextStyle(
                            color: green,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        MutedText(money(stats.confirmed), size: 13),
                      ],
                    )
                  else if (owed == 0)
                    const MutedText('Nobody owes you here yet', size: 13)
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Confirmed ${money(stats.confirmed)}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: green,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Sent ${money(stats.sent)}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: amber,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Taylor sent $20 · Venmo" with confirm/dispute buttons, used on the dashboard, payments tab and link page
class PendingPaymentRow extends StatelessWidget {
  const PendingPaymentRow({
    super.key,
    required this.payment,
    this.showGroup = false,
  });
  final Payment payment;
  final bool showGroup;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final name = store.participantName(payment.participantId);
    final group = store.groupById(payment.groupId);
    final note = payment.transactionId;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(name: name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: firstName(name),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const TextSpan(text: ' sent '),
                          TextSpan(
                            text: money(payment.amount),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: ' · ${payment.paymentMethod}'),
                        ],
                      ),
                    ),
                    MutedText(
                      [
                        if (showGroup && group != null) group.name,
                        if (payment.sentAt != null) timeAgo(payment.sentAt!),
                      ].join(' · '),
                      size: 13,
                    ),
                    if (note != null && note.isNotEmpty)
                      MutedText('Note: “$note”', size: 13),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 40),
                  ),
                  onPressed: () =>
                      store.confirmPayment(payment.id, 'confirmed'),
                  child: const Text('Confirm received'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 40),
                  ),
                  onPressed: () => store.confirmPayment(payment.id, 'disputed'),
                  child: const Text('Dispute'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _email;
  String _saved = '';
  String _error = '';
  String _resetStatus = '';
  String _deleteError = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<Store>().user;
    final parts = (user?.name ?? '').split(' ');
    _first = TextEditingController(text: parts.first);
    _last = TextEditingController(text: parts.skip(1).join(' '));
    _email = TextEditingController(text: user?.email ?? '');
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saved = '';
      _error = '';
    });
    if (!emailPattern.hasMatch(_email.text.trim())) {
      setState(() => _error = 'That email doesn’t look right.');
      return;
    }
    setState(() => _saving = true);
    final problem = await context.read<Store>().updateProfile(
      '${_first.text.trim()} ${_last.text.trim()}'.trim(),
      _email.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (problem.isEmpty) {
        _saved = 'Saved.';
      } else {
        _error = problem;
      }
    });
  }

  Future<void> _sendReset() async {
    final store = context.read<Store>();
    final address = store.user?.email ?? '';
    setState(() => _resetStatus = '');
    final res = await Api.instance.sendResetLink(address);
    if (!mounted) return;
    setState(
      () => _resetStatus = res.ok
          ? 'Reset link sent to $address.'
          : (res.message ?? 'Couldn’t send the link. Try again later.'),
    );
  }

  /// required by Apple for apps that let people create an account
  Future<void> _deleteAccount() async {
    final store = context.read<Store>();
    final ok = await confirmDialog(
      context,
      title: 'Delete your account?',
      message:
          'This permanently deletes your account, your groups, their expenses and payments. Everyone’s private links stop working. You can’t undo this.',
      confirmLabel: 'Yes, delete everything',
      cancelLabel: 'Keep my account',
    );
    if (!ok) return;
    setState(() => _deleteError = '');
    final error = await store.deleteAccount();
    if (mounted && error.isNotEmpty) setState(() => _deleteError = error);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final user = store.user;
    return Scaffold(
      appBar: AppBar(title: const Text('Your profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Panel(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Avatar(name: user?.name ?? '', size: 72, isYou: true),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? '',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (user != null)
                            MutedText('Joined ${longDate(user.createdAt)}'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Field(
                        label: 'First name',
                        controller: _first,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Field(label: 'Last name', controller: _last),
                    ),
                  ],
                ),
                Field(
                  label: 'Email',
                  controller: _email,
                  keyboard: TextInputType.emailAddress,
                  onChanged: (_) => setState(() {}),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: user?.emailVerified == true
                      ? const Row(
                          children: [
                            Icon(Icons.check_circle, size: 16, color: green),
                            SizedBox(width: 6),
                            Text(
                              'Email verified',
                              style: TextStyle(color: green, fontSize: 13),
                            ),
                          ],
                        )
                      : const Row(
                          children: [
                            Icon(Icons.error_outline, size: 16, color: amber),
                            SizedBox(width: 6),
                            Text(
                              'Email not verified',
                              style: TextStyle(color: amber, fontSize: 13),
                            ),
                          ],
                        ),
                ),
                FormError(_error),
                FilledButton(
                  onPressed:
                      (_saving ||
                          _first.text.trim().isEmpty ||
                          _email.text.trim().isEmpty)
                      ? null
                      : _save,
                  child: Text(_saving ? 'Saving...' : 'Save changes'),
                ),
                FormStatus(_saved),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Password'),
                const SizedBox(height: 4),
                const MutedText('We’ll email you a link to set a new one.'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _sendReset,
                  child: const Text('Send reset link'),
                ),
                FormStatus(_resetStatus),
              ],
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: errorRed),
            onPressed: () => context.read<Store>().logOut(),
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: errorRed),
            onPressed: _deleteAccount,
            child: const Text('Delete my account'),
          ),
          if (_deleteError.isNotEmpty) FormError(_deleteError),
        ],
      ),
    );
  }
}
