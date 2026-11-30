import 'package:flutter_test/flutter_test.dart';
import 'package:owvana_mobile/api.dart';
import 'package:owvana_mobile/models.dart';
import 'package:owvana_mobile/store.dart';
import 'package:owvana_mobile/utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _cents(List<double> xs) =>
    xs.fold<int>(0, (s, x) => s + (x * 100).round()).toDouble();

Future<Store> _store() async {
  SharedPreferences.setMockInitialValues({});
  await Api.instance.init();
  return Store(Api.instance);
}

Participant _person(String id, {String? userId}) => Participant(
  id: id,
  name: id,
  groupId: 'g',
  accessToken: 't$id',
  userId: userId,
);

Expense _expense(String id, double total, String paidBy) => Expense(
  id: id,
  groupId: 'g',
  title: id,
  paidBy: paidBy,
  totalAmount: total,
  expenseDate: '2026-01-01',
  createdAt: '2026-01-01T00:00:00Z',
  splitType: SplitType.equal,
);

ExpenseSplit _split(String expense, String who, double amount) => ExpenseSplit(
  id: '$expense$who',
  expenseId: expense,
  participantId: who,
  amountOwed: amount,
  splitValue: 1,
);

Payment _payment(String from, String to, double amount, String status) =>
    Payment(
      id: '$from$to$amount$status',
      participantId: from,
      toParticipantId: to,
      groupId: 'g',
      amount: amount,
      status: status,
      paymentMethod: 'Cash',
    );

void main() {
  group('allocate', () {
    test('equal split divides evenly', () {
      expect(allocate(120, [1, 1, 1]), [40, 40, 40]);
    });

    test('\$100 / 3 people keeps every cent', () {
      final parts = allocate(100, [1, 1, 1]);
      expect(parts, [33.34, 33.33, 33.33]);
      expect(_cents(parts), 10000);
    });

    test('\$0.01 / 3 people gives the cent to one person', () {
      expect(allocate(0.01, [1, 1, 1]), [0.01, 0, 0]);
    });
  });

  group('computeSplit', () {
    test('equal: only included people owe, and it balances', () async {
      final store = await _store();
      final r = store.computeSplit(50.01, SplitType.equal, [
        SplitRow(participantId: 'a', included: true, value: 1),
        SplitRow(participantId: 'b', included: true, value: 1),
        SplitRow(participantId: 'c', included: false, value: 1),
      ]);
      expect(r.byPerson, {'a': 25.01, 'b': 25});
      expect(r.balanced, isTrue);
    });

    test('shares: 2:1 split of \$90', () async {
      final store = await _store();
      final r = store.computeSplit(90, SplitType.shares, [
        SplitRow(participantId: 'a', included: true, value: 2),
        SplitRow(participantId: 'b', included: true, value: 1),
      ]);
      expect(r.byPerson, {'a': 60, 'b': 30});
      expect(r.balanced, isTrue);
    });

    test('percent has to add up to 100', () async {
      final store = await _store();
      List<SplitRow> rows(double a, double b) => [
        SplitRow(participantId: 'a', included: true, value: a),
        SplitRow(participantId: 'b', included: true, value: b),
      ];
      expect(
        store.computeSplit(100, SplitType.percent, rows(60, 40)).balanced,
        isTrue,
      );
      expect(
        store.computeSplit(100, SplitType.percent, rows(60, 30)).balanced,
        isFalse,
      );
    });

    test('exact is unbalanced until it matches the total', () async {
      final store = await _store();
      List<SplitRow> rows(double a, double b) => [
        SplitRow(participantId: 'a', included: true, value: a),
        SplitRow(participantId: 'b', included: true, value: b),
      ];
      expect(
        store.computeSplit(30, SplitType.exact, rows(10, 20)).balanced,
        isTrue,
      );
      expect(
        store.computeSplit(30, SplitType.exact, rows(10, 10)).balanced,
        isFalse,
      );
    });
  });

  group('balances', () {
    // owner paid $90 for owner, a and b
    Future<Store> setup() async {
      final store = await _store();
      store.user = User(
        id: 'u',
        name: 'Owner',
        email: 'o@x.com',
        emailVerified: true,
        createdAt: '',
      );
      store.groups = [
        Group(id: 'g', name: 'Trip', ownerId: 'u', createdAt: ''),
      ];
      store.participants = [
        _person('owner', userId: 'u'),
        _person('a'),
        _person('b'),
      ];
      store.expenses = [_expense('e1', 90, 'owner')];
      store.expenseSplits = [
        _split('e1', 'owner', 30),
        _split('e1', 'a', 30),
        _split('e1', 'b', 30),
      ];
      return store;
    }

    test('everyone owes the person who paid', () async {
      final store = await setup();
      expect(store.pairBalance('a', 'owner').owed, 30);
      expect(store.pairBalance('a', 'owner').status, 'unpaid');
      expect(store.groupStats('g').stillOwed, 60);
    });

    test('a sent payment waits, a confirmed one lowers the balance', () async {
      final store = await setup();
      store.payments = [_payment('a', 'owner', 10, 'sent')];
      var b = store.pairBalance('a', 'owner');
      expect(b.balance, 30);
      expect(b.waiting, 10);
      expect(b.status, 'sent');

      store.payments = [_payment('a', 'owner', 30, 'confirmed')];
      b = store.pairBalance('a', 'owner');
      expect(b.balance, 0);
      expect(b.status, 'confirmed');
    });

    test('a disputed payment goes back to unpaid', () async {
      final store = await setup();
      store.payments = [_payment('a', 'owner', 30, 'disputed')];
      expect(store.pairBalance('a', 'owner').status, 'unpaid');
      expect(store.pairBalance('a', 'owner').balance, 30);
    });

    test('debts between two people cancel out', () async {
      final store = await setup();
      store.expenses = [_expense('e1', 60, 'a'), _expense('e2', 40, 'b')];
      store.expenseSplits = [
        _split('e1', 'a', 30),
        _split('e1', 'b', 30),
        _split('e2', 'a', 20),
        _split('e2', 'b', 20),
      ];
      final debts = store
          .groupDebts('g')
          .where((d) => d.from == 'b' || d.to == 'b')
          .toList();
      expect(debts, hasLength(1));
      expect(debts.single.from, 'b');
      expect(debts.single.to, 'a');
      expect(debts.single.remaining, 10);
    });

    test('someone on an expense can not be removed', () async {
      final store = await setup();
      expect(store.removeFromGroup('a'), isFalse);
    });
  });

  group('helpers', () {
    test('tokenFromLink handles full links and bare tokens', () {
      expect(tokenFromLink('https://copproject.us/p/abc123'), 'abc123');
      expect(tokenFromLink('  abc123  '), 'abc123');
      expect(tokenFromLink('https://example.com/nothing'), '');
    });

    test('passwordProblem names the first missing rule', () {
      expect(passwordProblem('short'), contains('8 characters'));
      expect(passwordProblem('Abcdefg1!'), '');
    });

    test('amount formatter keeps two decimals', () {
      final f = AmountFormatter();
      final out = f.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '12.3456x'),
      );
      expect(out.text, '12.34');
    });
  });
}
