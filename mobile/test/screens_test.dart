import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:owvana_mobile/api.dart';
import 'package:owvana_mobile/models.dart';
import 'package:owvana_mobile/pages/auth_page.dart';
import 'package:owvana_mobile/pages/expense_form_page.dart';
import 'package:owvana_mobile/pages/group_page.dart';
import 'package:owvana_mobile/pages/home_page.dart';
import 'package:owvana_mobile/store.dart';
import 'package:owvana_mobile/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// a small trip: owner paid for dinner, Taylor sent money that is waiting to be confirmed
Future<Store> _seededStore() async {
  SharedPreferences.setMockInitialValues({'token': 'x'});
  await Api.instance.init();
  final store = Store(Api.instance);
  store.status = Status.owner;
  store.user = User(
    id: 'u',
    name: 'Jordan Moon',
    email: 'j@x.com',
    emailVerified: true,
    createdAt: '2026-01-02T00:00:00Z',
  );
  store.groups = [
    Group(
      id: 'g',
      name: 'Miami Spring Break',
      ownerId: 'u',
      createdAt: '2026-01-02T00:00:00Z',
    ),
  ];
  store.participants = [
    Participant(
      id: 'o',
      name: 'Jordan Moon',
      groupId: 'g',
      accessToken: 'tok-o',
      userId: 'u',
      email: 'j@x.com',
    ),
    Participant(
      id: 'a',
      name: 'Taylor Brooks',
      groupId: 'g',
      accessToken: 'tok-a',
      email: 't@x.com',
    ),
    Participant(id: 'b', name: 'Sam Lee', groupId: 'g', accessToken: 'tok-b'),
  ];
  store.categories = [
    Category(id: 'c1', name: 'Food', groupId: null, color: '#e4703a'),
  ];
  store.expenses = [
    Expense(
      id: 'e1',
      groupId: 'g',
      categoryId: 'c1',
      title: 'Sunset dinner',
      paidBy: 'o',
      totalAmount: 90,
      expenseDate: '2026-03-14',
      createdAt: '2026-03-14T20:00:00Z',
      splitType: SplitType.equal,
    ),
  ];
  store.expenseSplits = [
    ExpenseSplit(
      id: 's1',
      expenseId: 'e1',
      participantId: 'o',
      amountOwed: 30,
      splitValue: 1,
    ),
    ExpenseSplit(
      id: 's2',
      expenseId: 'e1',
      participantId: 'a',
      amountOwed: 30,
      splitValue: 1,
    ),
    ExpenseSplit(
      id: 's3',
      expenseId: 'e1',
      participantId: 'b',
      amountOwed: 30,
      splitValue: 1,
    ),
  ];
  store.payments = [
    Payment(
      id: 'p1',
      participantId: 'a',
      groupId: 'g',
      amount: 10,
      status: 'sent',
      paymentMethod: 'Venmo',
      sentAt: '2026-03-15T10:00:00Z',
    ),
  ];
  return store;
}

Widget _app(Store store, Widget home) => ChangeNotifierProvider.value(
  value: store,
  child: MaterialApp(theme: buildTheme(), home: home),
);

void main() {
  setUp(() {
    // a phone-sized screen
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  Future<void> useSmallPhone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('login screen shows and switches to sign up', (tester) async {
    await useSmallPhone(tester);
    SharedPreferences.setMockInitialValues({});
    await Api.instance.init();
    await tester.pumpWidget(_app(Store(Api.instance), const AuthPage()));
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.text('Sign up'));
    await tester.pump();
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('At least 8 characters'), findsOneWidget);
  });

  testWidgets(
    'dashboard shows what you are owed, the group and the pending payment',
    (tester) async {
      await useSmallPhone(tester);
      final store = await _seededStore();
      await tester.pumpWidget(_app(store, const HomePage()));
      await tester.pump();
      expect(find.textContaining('you’re owed \$60.00'), findsOneWidget);
      expect(find.text('Miami Spring Break'), findsOneWidget);
      expect(find.text('Needs confirmation'), findsOneWidget);
      expect(find.text('Confirm received'), findsOneWidget);
    },
  );

  testWidgets('group tabs render without errors', (tester) async {
    await useSmallPhone(tester);
    final store = await _seededStore();
    await tester.pumpWidget(_app(store, const GroupPage(groupId: 'g')));
    await tester.pump();
    expect(find.text('Sunset dinner'), findsOneWidget);

    for (final tab in ['People', 'Payments', 'Categories']) {
      await tester.tap(find.text(tab).first);
      await tester.pumpAndSettle();
    }
    expect(find.text('New category for this group'), findsOneWidget);
  });

  testWidgets('new expense only saves once the split balances', (tester) async {
    await useSmallPhone(tester);
    final store = await _seededStore();
    await tester.pumpWidget(_app(store, const ExpenseFormPage(groupId: 'g')));
    await tester.pump();

    final save = find.widgetWithText(FilledButton, 'Save expense');
    Future<void> scrollToSave() => tester.scrollUntilVisible(
      save,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    FilledButton saveButton() => tester.widget<FilledButton>(save);
    await scrollToSave();
    expect(saveButton().onPressed, isNull);

    await tester.scrollUntilVisible(
      find.widgetWithText(TextField, 'Total amount'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Total amount'),
      '100',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Boat tour',
    );
    await tester.pump();
    await scrollToSave();
    expect(find.text('✓ Balanced'), findsOneWidget);
    expect(saveButton().onPressed, isNotNull);
  });
}
