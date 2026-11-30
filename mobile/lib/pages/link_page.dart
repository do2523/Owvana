import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets.dart';
import 'home_page.dart' show PendingPaymentRow;
import 'payment_forms.dart';

/// the private page people open from their link. no login on purpose.
/// It gets its own Store so opening it never touches a logged in owner's data.
class ParticipantLinkPage extends StatelessWidget {
  const ParticipantLinkPage({
    super.key,
    required this.token,
    this.preview = false,
  });
  final String token;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => Store(Api.instance)..loadLink(token),
      child: _LinkBody(token: token, preview: preview),
    );
  }
}

class _LinkBody extends StatelessWidget {
  const _LinkBody({required this.token, required this.preview});
  final String token;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();

    Widget plain(Widget child) => Scaffold(appBar: AppBar(), body: child);

    if (store.status != Status.link && store.status != Status.failed) {
      return plain(
        const CenteredMessage(message: 'Loading your share...', loading: true),
      );
    }
    if (store.status == Status.failed) {
      return plain(
        CenteredMessage(
          title: 'Can’t reach the server',
          message:
              'Check your connection and the server address, then try again.',
          action: 'Try again',
          onAction: () => store.loadLink(token, force: true),
        ),
      );
    }

    final me = store.participants
        .where((p) => p.accessToken == token)
        .firstOrNull;
    final group = me == null ? null : store.groupById(me.groupId);
    if (me == null || group == null) {
      return plain(
        const CenteredMessage(
          title: 'That link didn’t work',
          message:
              'It may have been removed. Ask whoever sent it for a new one.',
        ),
      );
    }

    final owner = store.ownerParticipant(group.id);
    final balance = store.participantBalance(me.id);
    final iOwe = store.debtsFrom(me.id).where((d) => d.remaining > 0).toList();
    final owedToMe = store
        .debtsTo(me.id)
        .where((d) => d.remaining > 0)
        .toList();
    String nameOf(String id) => firstName(store.participantName(id));
    final categories = store.groupCategories(group.id);
    final paidPct = balance.owed > 0
        ? (balance.confirmed / balance.owed * 100).clamp(0, 100).toDouble()
        : 0.0;

    final rows = store.expenseSplits
        .where((s) => s.participantId == me.id)
        .map(
          (s) => (
            split: s,
            expense: store.expenses
                .where((e) => e.id == s.expenseId)
                .firstOrNull,
          ),
        )
        .where((r) => r.expense != null)
        .toList();
    final payments =
        store.payments
            .where(
              (p) => p.participantId == me.id || store.paymentTo(p) == me.id,
            )
            .toList()
          ..sort((a, b) => (b.sentAt ?? '').compareTo(a.sentAt ?? ''));
    final toConfirm = payments
        .where((p) => p.status == 'sent' && store.paymentTo(p) == me.id)
        .toList();

    String paidByName(String id) =>
        id == me.id ? 'you' : firstName(store.participantName(id));

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => store.loadLink(token, force: true),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            SyncErrorBanner(key: ValueKey(store.syncError)),
            SceneBanner(
              scene: sceneFor(group.id, group.scene),
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.of(context).padding.top + 8,
                20,
                24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (Navigator.of(context).canPop())
                        IconButton(
                          padding: EdgeInsets.zero,
                          alignment: Alignment.centerLeft,
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      const Logo(light: true),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          preview ? 'Preview' : 'Private link',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '${owner?.name ?? 'Your'}’s group',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    group.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hi ${firstName(me.name)}, here’s your share of the trip.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (toConfirm.isNotEmpty) ...[
                    Panel(
                      color: const Color(0xFFFFF8EC),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionTitle('Did this money arrive?'),
                          for (final p in toConfirm)
                            PendingPaymentRow(payment: p),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Panel(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'You still owe',
                          style: TextStyle(color: muted, fontSize: 13),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                money(balance.balance),
                                style: const TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1,
                                ),
                              ),
                            ),
                            StatusBadge(balance.status),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ProgressBar(confirmedPct: paidPct, height: 10),
                        if (iOwe.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          for (final d in iOwe)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Expanded(child: Text(nameOf(d.to))),
                                  Text(
                                    money(d.remaining),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        const SizedBox(height: 10),
                        MutedText(
                          'You owed ${money(balance.owed)} and ${money(balance.confirmed)} of it is confirmed',
                          size: 13,
                        ),
                        const Divider(height: 32),
                        SendPaymentForm(me: me),
                      ],
                    ),
                  ),
                  if (owedToMe.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionTitle('Owed to you'),
                          const SizedBox(height: 6),
                          for (final d in owedToMe)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Expanded(child: Text(nameOf(d.from))),
                                  Text(
                                    money(d.remaining),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionTitle(
                          'Your share of each expense',
                          trailing: MutedText(
                            '${rows.length} ${rows.length == 1 ? 'expense' : 'expenses'}',
                            size: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (rows.isEmpty)
                          const MutedText('Nothing added for you yet.'),
                        for (final r in rows)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.expense!.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          if (categories
                                                  .where(
                                                    (c) =>
                                                        c.id ==
                                                        r.expense!.categoryId,
                                                  )
                                                  .firstOrNull !=
                                              null) ...[
                                            CategoryTag(
                                              category: categories.firstWhere(
                                                (c) =>
                                                    c.id ==
                                                    r.expense!.categoryId,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                          Flexible(
                                            child: MutedText(
                                              '${money(r.expense!.totalAmount)} · paid by ${paidByName(r.expense!.paidBy)}',
                                              size: 12.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  money(r.split.amountOwed),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const Divider(height: 24),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Your total share',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              money(store.participantShare(me.id)),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionTitle('Your payments'),
                        const SizedBox(height: 8),
                        if (payments.isEmpty)
                          const MutedText('No payments yet.'),
                        for (final p in payments)
                          Builder(
                            builder: (_) {
                              final incoming = store.paymentTo(p) == me.id;
                              final other = nameOf(
                                incoming ? p.participantId : store.paymentTo(p),
                              );
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${incoming ? 'From' : 'To'} $other · ${money(p.amount)} · ${p.paymentMethod} · ${shortDate(p.paidAt ?? p.sentAt ?? '')}',
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusBadge(
                                      p.status,
                                      label: switch (p.status) {
                                        'confirmed' =>
                                          'Confirmed${incoming ? '' : ' by $other'}',
                                        'sent' =>
                                          'Waiting on ${incoming ? 'you' : other}',
                                        _ =>
                                          incoming
                                              ? 'You said it didn’t arrive'
                                              : '$other says it didn’t arrive',
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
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
}
