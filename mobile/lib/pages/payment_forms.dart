import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets.dart';

/// "I sent it" form, used on the private link page and by the owner on the payments tab
class SendPaymentForm extends StatefulWidget {
  const SendPaymentForm({super.key, required this.me});
  final Participant me;

  @override
  State<SendPaymentForm> createState() => _SendPaymentFormState();
}

class _SendPaymentFormState extends State<SendPaymentForm> {
  String _toId = '';
  final _amount = TextEditingController();
  final _method = TextEditingController(text: 'Venmo');
  final _note = TextEditingController();
  String _error = '';
  String _sentTo = '';

  @override
  void dispose() {
    _amount.dispose();
    _method.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit(Store store, ({String to, double left}) target) {
    setState(() {
      _error = '';
      _sentTo = '';
    });
    final value = round2(
      double.tryParse(
            _amount.text.isEmpty ? target.left.toString() : _amount.text,
          ) ??
          0,
    );
    if (value <= 0) {
      setState(() => _error = 'Enter an amount above \$0.');
      return;
    }
    if (value > target.left) {
      setState(
        () => _error = 'You only have ${money(target.left)} left to send.',
      );
      return;
    }
    store.sendPayment(
      widget.me,
      target.to,
      value,
      _method.text.trim().isEmpty ? 'Other' : _method.text.trim(),
      _note.text.trim(),
    );
    setState(() {
      _sentTo = firstName(store.participantName(target.to));
      _amount.clear();
      _note.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    // whatever isn't already waiting on a confirm is what they can still send
    final targets = store
        .debtsFrom(widget.me.id)
        .map((d) => (to: d.to, left: round2(d.remaining - d.waiting)))
        .where((d) => d.left > 0)
        .toList();
    final target =
        targets.where((d) => d.to == _toId).firstOrNull ?? targets.firstOrNull;
    final sentMessage = FormStatus(
      _sentTo.isEmpty ? '' : 'Sent. $_sentTo will get a note to confirm it.',
    );

    if (target == null) {
      final stillOwes = store
          .debtsFrom(widget.me.id)
          .any((d) => d.remaining > 0);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Panel(
            color: tealSoft,
            child: Text(
              stillOwes
                  ? 'You’ve marked everything as sent. Waiting on them to confirm.'
                  : 'You’re all paid up. Nothing left to send.',
            ),
          ),
          sentMessage,
        ],
      );
    }

    final toFirst = firstName(store.participantName(target.to));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Paid someone? Let them know.'),
        const SizedBox(height: 14),
        Dropdown<String>(
          label: 'Who did you pay?',
          value: target.to,
          options: [
            for (final d in targets)
              (
                d.to,
                '${firstName(store.participantName(d.to))} · ${money(d.left)} left',
              ),
          ],
          onChanged: (v) => setState(() {
            _toId = v;
            _amount.clear();
          }),
        ),
        Row(
          children: [
            Expanded(
              child: Field(
                label: 'Amount',
                controller: _amount,
                hint: target.left.toStringAsFixed(2),
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                formatters: amountFormatters,
                prefix: '\$ ',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Field(label: 'Method', controller: _method, maxLength: 50),
            ),
          ],
        ),
        Field(
          label: 'Note (optional)',
          controller: _note,
          hint: 'e.g. Venmo note or reference',
          maxLength: 255,
        ),
        FormError(_error),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: coral),
          onPressed: () => _submit(store, target),
          child: const Text('I sent it'),
        ),
        const SizedBox(height: 8),
        MutedText(
          'What you owe goes down once $toFirst confirms the money arrived.',
          center: true,
          size: 13,
        ),
        sentMessage,
      ],
    );
  }
}

/// owner got cash in person, counts as confirmed right away
class RecordPaymentForm extends StatefulWidget {
  const RecordPaymentForm({super.key, required this.group});
  final Group group;

  @override
  State<RecordPaymentForm> createState() => _RecordPaymentFormState();
}

class _RecordPaymentFormState extends State<RecordPaymentForm> {
  String _fromId = '';
  final _amount = TextEditingController();
  final _method = TextEditingController(text: 'Cash');
  final _note = TextEditingController();
  String _error = '';
  String _saved = '';

  @override
  void dispose() {
    _amount.dispose();
    _method.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final owner = store.ownerParticipant(widget.group.id);
    final people = store.participants
        .where((p) => p.groupId == widget.group.id && p.id != owner?.id)
        .toList();
    final from =
        people.where((p) => p.id == _fromId).firstOrNull ?? people.firstOrNull;
    final balance = from == null
        ? 0.0
        : store.pairBalance(from.id, owner?.id ?? '').balance;

    void submit() {
      setState(() {
        _error = '';
        _saved = '';
      });
      final value = round2(double.tryParse(_amount.text) ?? 0);
      if (from == null) return;
      if (value <= 0) {
        setState(() => _error = 'Enter an amount above \$0.');
        return;
      }
      if (value > balance) {
        setState(
          () => _error = '${firstName(from.name)} only owes ${money(balance)}.',
        );
        return;
      }
      store.recordPayment(
        from,
        value,
        _method.text.trim().isEmpty ? 'Cash' : _method.text.trim(),
        _note.text.trim(),
      );
      setState(() {
        _saved = 'Saved ${money(value)} from ${firstName(from.name)}.';
        _amount.clear();
        _note.clear();
      });
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Record a payment'),
          const SizedBox(height: 4),
          const MutedText(
            'For money you got in person, like cash. It counts as confirmed right away.',
          ),
          const SizedBox(height: 14),
          Dropdown<String>(
            label: 'From',
            value: from?.id,
            options: [
              for (final p in people)
                (
                  p.id,
                  '${firstName(p.name)} · owes ${money(store.pairBalance(p.id, owner?.id ?? '').balance)}',
                ),
            ],
            onChanged: (v) => setState(() {
              _fromId = v;
              _amount.clear();
            }),
          ),
          Row(
            children: [
              Expanded(
                child: Field(
                  label: 'Amount',
                  controller: _amount,
                  hint: balance.toStringAsFixed(2),
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  formatters: amountFormatters,
                  prefix: '\$ ',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Field(
                  label: 'Method',
                  controller: _method,
                  maxLength: 50,
                ),
              ),
            ],
          ),
          Field(
            label: 'Note (optional)',
            controller: _note,
            hint: 'e.g. paid at the airport',
            maxLength: 255,
          ),
          FormError(_error),
          FilledButton(
            onPressed: (from == null || _amount.text.isEmpty) ? null : submit,
            child: const Text('Save payment'),
          ),
          FormStatus(_saved),
        ],
      ),
    );
  }
}
