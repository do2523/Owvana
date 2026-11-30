// The app's data lives in MongoDB. This keeps a copy in memory so screens stay simple
// (a port of frontend/src/store.ts):
//  - loadOwnerData() / loadLink() fill it from the backend
//  - every method that changes something updates the copy right away, then sends the change
//    to the backend. if the backend says no, the copy is reloaded and an error is shown.

import 'dart:math';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'api.dart';
import 'models.dart';
import 'utils.dart';

const tagColors = ['#2b7f9e', '#e4703a', '#8a5a8c', '#14a08f', '#c94f7c'];

/// ids are made here so a new thing can show up before the backend answers.
/// 24 hex characters = a valid MongoDB ObjectId, the backend keeps the one we send
String newId() {
  final rand = Random.secure();
  return List.generate(
    12,
    (_) => rand.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

/// idle = nothing loaded, loading = waiting on the backend, owner = a logged in user's data,
/// link = a participant's private link, failed = couldn't reach the backend
enum Status { idle, loading, owner, link, failed }

class Store extends ChangeNotifier {
  Store(this._api);
  final Api _api;

  User? user;
  List<Group> groups = [];
  List<Participant> participants = [];
  List<Category> categories = [];
  List<Expense> expenses = [];
  List<ExpenseSplit> expenseSplits = [];
  List<Payment> payments = [];

  Status status = Status.idle;
  String syncError = '';
  String _linkToken = '';
  Future<void> _queue = Future.value();

  bool get hasToken => _api.token != null;
  bool get loggedIn => hasToken && user != null;
  String get linkToken => _linkToken;

  void _clear() {
    user = null;
    groups = [];
    participants = [];
    categories = [];
    expenses = [];
    expenseSplits = [];
    payments = [];
  }

  void dismissSyncError() {
    syncError = '';
    notifyListeners();
  }

  // ---- loading + syncing with the backend ----

  List<T> _list<T>(dynamic raw, T Function(Map<String, dynamic>) make) =>
      ((raw as List?) ?? const [])
          .map((e) => make(e as Map<String, dynamic>))
          .toList();

  void _fill(Map<String, dynamic> d) {
    participants = _list(d['participants'], Participant.fromJson);
    categories = _list(d['categories'], Category.fromJson);
    expenses = _list(d['expenses'], Expense.fromJson);
    expenseSplits = _list(d['expense_splits'], ExpenseSplit.fromJson);
    payments = _list(d['payments'], Payment.fromJson);
  }

  /// loads the logged in user's groups, people, expenses and payments
  Future<void> loadOwnerData({bool force = false}) async {
    if (!hasToken) return;
    if (status == Status.loading || (status == Status.owner && !force)) return;
    status = Status.loading;
    notifyListeners();

    final res = await _api.get('/data');
    if (res.status == 401) {
      // token is old or the account is gone
      await _api.clearToken();
      _clear();
      status = Status.idle;
    } else if (!res.ok) {
      status = Status.failed;
    } else {
      final d = res.data;
      user = User.fromJson(d['user'] as Map<String, dynamic>);
      groups = _list(d['groups'], Group.fromJson);
      _fill(d);
      status = Status.owner;
    }
    notifyListeners();
  }

  /// loads what one participant is allowed to see from their private link
  Future<void> loadLink(String token, {bool force = false}) async {
    if (status == Status.loading ||
        (status == Status.link && _linkToken == token && !force)) {
      return;
    }
    status = Status.loading;
    notifyListeners();

    final res = await _api.get('/link/${Uri.encodeComponent(token)}');
    if (res.ok) {
      user = null;
      groups = [Group.fromJson(res.data['group'] as Map<String, dynamic>)];
      _fill(res.data);
    } else if (res.status == 404) {
      _clear();
    } else {
      status = Status.failed;
      notifyListeners();
      return;
    }
    _linkToken = token;
    status = Status.link;
    notifyListeners();
  }

  Future<void> _reload() => status == Status.link
      ? loadLink(_linkToken, force: true)
      : loadOwnerData(force: true);

  /// changes go to the backend one at a time, in order, so a group exists before its people are added
  void _sync(Future<ApiResult> Function() task) {
    _queue = _queue.then((_) async {
      try {
        final res = await task();
        if (!res.ok) throw res.message ?? 'The server rejected that change.';
      } catch (error) {
        syncError = error is String && error.isNotEmpty
            ? error
            : 'Couldn’t save that change. Check your connection.';
        await _reload();
      }
    });
  }

  /// a brand new login. forget whatever was loaded before
  Future<void> beginSession(String token) async {
    await _api.saveToken(token);
    _clear();
    status = Status.idle;
    _linkToken = '';
    syncError = '';
    notifyListeners();
  }

  Future<void> logOut() async {
    await _api.clearToken();
    _clear();
    status = Status.idle;
    _linkToken = '';
    syncError = '';
    _queue = Future.value();
    notifyListeners();
  }

  /// permanently deletes the account and everything in it. returns a message if it didn't work
  Future<String> deleteAccount() async {
    final id = user?.id;
    if (id == null) return 'You’re not logged in.';
    final res = await _api.delete('/deleteUser/$id');
    if (!res.ok) {
      return res.message ?? 'Couldn’t delete your account. Try again.';
    }
    await logOut();
    return '';
  }

  /// leave a private link page without logging anyone in
  void leaveLink() {
    _clear();
    status = Status.idle;
    _linkToken = '';
    notifyListeners();
  }

  // ---- accounts ----

  /// returns a message if it didn't work. waits for the backend because the email might already be taken
  Future<String> updateProfile(String name, String email) async {
    final res = await _api.put('/updateProfile', {
      'name': name,
      'email': email,
    });
    if (!res.ok || res.data['user'] == null) {
      return res.message ?? 'Couldn’t save your profile.';
    }

    final updated = User.fromJson(res.data['user'] as Map<String, dynamic>);
    user = updated;
    for (final p in participants.where((p) => p.userId == updated.id)) {
      p.name = updated.name;
      p.email = updated.email;
    }
    notifyListeners();
    return '';
  }

  // ---- groups ----

  Group? groupById(String id) {
    for (final g in groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  Group createGroup(String name) {
    final u = user;
    final group = Group(
      id: newId(),
      name: name,
      ownerId: u?.id ?? '',
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
    // the owner needs a participant row too so they can have a share of expenses
    final owner = Participant(
      id: newId(),
      name: u?.name ?? 'You',
      email: u?.email,
      groupId: group.id,
      accessToken: 'pending-${newId()}',
      userId: u?.id,
    );
    groups.add(group);
    participants.add(owner);
    notifyListeners();

    _sync(() async {
      final res = await _api.post('/createGroup', {
        '_id': group.id,
        'participant_id': owner.id,
        'name': name,
      });
      final p = res.data['participant'];
      if (res.ok && p is Map<String, dynamic>) {
        _takeToken(owner.id, (p['access_token'] ?? '') as String);
      }
      return res;
    });
    return group;
  }

  void updateGroup(String groupId, String name, String scene) {
    final group = groupById(groupId);
    if (group == null) return;
    group.name = name;
    group.scene = scene;
    notifyListeners();
    _sync(
      () => _api.put('/updateGroup/$groupId', {'name': name, 'scene': scene}),
    );
  }

  void deleteGroup(String groupId) {
    final ownerId = groupById(groupId)?.ownerId ?? user?.id ?? '';
    final expenseIds = expenses
        .where((e) => e.groupId == groupId)
        .map((e) => e.id)
        .toSet();
    groups.removeWhere((g) => g.id == groupId);
    participants.removeWhere((p) => p.groupId == groupId);
    categories.removeWhere((c) => c.groupId == groupId);
    expenses.removeWhere((e) => e.groupId == groupId);
    expenseSplits.removeWhere((s) => expenseIds.contains(s.expenseId));
    payments.removeWhere((p) => p.groupId == groupId);
    notifyListeners();
    _sync(() => _api.delete('/deleteGroup/$ownerId/$groupId'));
  }

  /// the backend picks the real private link token, swap it in when it answers
  void _takeToken(String participantId, String token) {
    if (token.isEmpty) return;
    for (final p in participants) {
      if (p.id == participantId) {
        p.accessToken = token;
        notifyListeners();
        return;
      }
    }
  }

  // ---- participants ----

  Participant addToGroup(String groupId, String name, [String? email]) {
    final cleanEmail = (email == null || email.isEmpty) ? null : email;
    final participant = Participant(
      id: newId(),
      name: name,
      email: cleanEmail,
      groupId: groupId,
      accessToken: 'pending-${newId()}',
    );
    participants.add(participant);
    notifyListeners();

    _sync(() async {
      final res = await _api.put('/addToGroup/$groupId', {
        '_id': participant.id,
        'name': name,
        'email': cleanEmail,
      });
      final p = res.data['participant'];
      if (res.ok && p is Map<String, dynamic>) {
        _takeToken(participant.id, (p['access_token'] ?? '') as String);
      }
      return res;
    });
    return participant;
  }

  void updateParticipant(String id, String name, [String? email]) {
    final participant = participants.where((p) => p.id == id).firstOrNull;
    if (participant == null) return;
    final cleanEmail = (email == null || email.isEmpty) ? null : email;
    participant.name = name;
    participant.email = cleanEmail;
    notifyListeners();
    _sync(
      () => _api.put('/updateParticipant/$id', {
        'name': name,
        'email': cleanEmail,
      }),
    );
  }

  /// can't remove someone who has money attached or the totals would stop adding up
  bool removeFromGroup(String id) {
    final inUse =
        expenseSplits.any((s) => s.participantId == id) ||
        payments.any((p) => p.participantId == id || p.toParticipantId == id) ||
        expenses.any((e) => e.paidBy == id);
    if (inUse) return false;
    participants.removeWhere((p) => p.id == id);
    notifyListeners();
    _sync(() => _api.delete('/removeFromGroup/$id'));
    return true;
  }

  // ---- categories ----

  List<Category> groupCategories(String groupId) => categories
      .where((c) => c.groupId == null || c.groupId == groupId)
      .toList();

  Category createCategory(String groupId, String name, String color) {
    final category = Category(
      id: newId(),
      name: name,
      groupId: groupId,
      color: color,
    );
    categories.add(category);
    notifyListeners();
    _sync(
      () => _api.post('/createCategory', {
        '_id': category.id,
        'name': name,
        'group_id': groupId,
        'color': color,
      }),
    );
    return category;
  }

  void renameCategory(String id, String name) {
    final category = categories.where((c) => c.id == id).firstOrNull;
    if (category == null || category.groupId == null) return;
    category.name = name;
    notifyListeners();
    _sync(() => _api.put('/renameCategory/$id', {'name': name}));
  }

  void deleteCategory(String id) {
    final category = categories.where((c) => c.id == id).firstOrNull;
    if (category == null || category.groupId == null) return;
    final groupId = category.groupId;
    categories.removeWhere((c) => c.id == id);
    for (final e in expenses.where((e) => e.categoryId == id)) {
      e.categoryId = null;
    }
    notifyListeners();
    _sync(() => _api.delete('/deleteCategory/$groupId/$id'));
  }

  // ---- expenses ----

  /// works out what each person owes and if it adds up to the total
  SplitResult computeSplit(double total, SplitType type, List<SplitRow> rows) {
    final active = rows.where((r) => r.included).toList();
    var amounts = <double>[];

    switch (type) {
      case SplitType.equal:
        amounts = allocate(total, active.map((_) => 1.0).toList());
      case SplitType.shares:
        amounts = allocate(
          total,
          active.map((r) => max(0.0, r.value)).toList(),
        );
      case SplitType.percent:
        amounts = allocate(
          (total * sumCents(active.map((r) => r.value))) / 100,
          active.map((r) => max(0.0, r.value)).toList(),
        );
      case SplitType.exact:
        amounts = active.map((r) => round2(r.value)).toList();
    }

    final splitTotal = sumCents(amounts);
    final percentTotal = sumCents(active.map((r) => r.value));
    final balanced =
        active.isNotEmpty &&
        total > 0 &&
        splitTotal == round2(total) &&
        (type != SplitType.percent || percentTotal == 100);

    final byPerson = <String, double>{};
    for (var i = 0; i < active.length; i++) {
      byPerson[active[i].participantId] = amounts[i];
    }
    return SplitResult(
      byPerson: byPerson,
      splitTotal: splitTotal,
      percentTotal: percentTotal,
      balanced: balanced,
    );
  }

  /// createExpense + splitExpense from the API list happen together here
  void saveExpense({
    String? expenseId,
    required String groupId,
    required String title,
    required double totalAmount,
    required String expenseDate,
    required String paidBy,
    String? categoryId,
    required SplitType splitType,
    required List<SplitRow> rows,
  }) {
    final byPerson = computeSplit(totalAmount, splitType, rows).byPerson;
    final id = expenseId ?? newId();
    final existing = expenses.where((e) => e.id == id).firstOrNull;

    if (existing != null) {
      existing
        ..title = title
        ..totalAmount = totalAmount
        ..expenseDate = expenseDate
        ..paidBy = paidBy
        ..categoryId = categoryId
        ..splitType = splitType;
    } else {
      expenses.add(
        Expense(
          id: id,
          groupId: groupId,
          categoryId: categoryId,
          title: title,
          paidBy: paidBy,
          totalAmount: totalAmount,
          expenseDate: expenseDate,
          createdAt: DateTime.now().toUtc().toIso8601String(),
          splitType: splitType,
        ),
      );
    }

    expenseSplits.removeWhere((s) => s.expenseId == id);
    final splits = rows
        .where((r) => r.included)
        .map(
          (r) => ExpenseSplit(
            id: newId(),
            expenseId: id,
            participantId: r.participantId,
            amountOwed: byPerson[r.participantId] ?? 0,
            splitValue: r.value,
          ),
        )
        .toList();
    expenseSplits.addAll(splits);
    notifyListeners();

    _sync(
      () => _api.post('/saveExpense', {
        '_id': id,
        'group_id': groupId,
        'title': title,
        'total_amount': totalAmount,
        'expense_date': expenseDate,
        'paid_by': paidBy,
        'category_id': categoryId,
        'split_type': splitType.name,
        'splits': splits.map((s) => s.toJson()).toList(),
      }),
    );
  }

  void deleteExpense(String id) {
    expenses.removeWhere((e) => e.id == id);
    expenseSplits.removeWhere((s) => s.expenseId == id);
    notifyListeners();
    _sync(() => _api.delete('/deleteExpense/$id'));
  }

  // ---- payments ----

  /// participant taps "I sent it"
  void sendPayment(
    Participant from,
    String toId,
    double amount,
    String method, [
    String note = '',
  ]) {
    final payment = Payment(
      id: newId(),
      participantId: from.id,
      toParticipantId: toId,
      groupId: from.groupId,
      amount: amount,
      status: 'sent',
      paymentMethod: method,
      transactionId: note.isEmpty ? null : note,
      sentAt: DateTime.now().toUtc().toIso8601String(),
    );
    payments.add(payment);
    notifyListeners();
    _sync(
      () => _api
          .post('/link/${Uri.encodeComponent(from.accessToken)}/sendPayment', {
            '_id': payment.id,
            'to_participant_id': toId,
            'amount': amount,
            'payment_method': method,
            'transaction_id': payment.transactionId,
          }),
    );
  }

  void confirmPayment(String id, String newStatus) {
    final payment = payments.where((p) => p.id == id).firstOrNull;
    if (payment == null) return;
    payment.status = newStatus;
    if (newStatus == 'confirmed') {
      payment.paidAt = DateTime.now().toUtc().toIso8601String();
    }
    notifyListeners();

    // on a private link the link is the login, otherwise it's the owner confirming
    final path = status == Status.link
        ? '/link/${Uri.encodeComponent(_linkToken)}/confirmPayment/$id'
        : '/confirmPayment/$id';
    _sync(() => _api.post(path, {'status': newStatus}));
  }

  /// owner got cash in person, counts as confirmed right away
  void recordPayment(
    Participant from,
    double amount,
    String method, [
    String note = '',
  ]) {
    final now = DateTime.now().toUtc().toIso8601String();
    final payment = Payment(
      id: newId(),
      participantId: from.id,
      groupId: from.groupId,
      amount: amount,
      status: 'confirmed',
      paymentMethod: method,
      transactionId: note.isEmpty ? null : note,
      sentAt: now,
      paidAt: now,
      recordedByOwner: true,
    );
    payments.add(payment);
    notifyListeners();
    _sync(
      () => _api.post('/recordPayment', {
        '_id': payment.id,
        'participant_id': from.id,
        'amount': amount,
        'payment_method': method,
        'transaction_id': payment.transactionId,
      }),
    );
  }

  // ---- numbers for the screens ----

  Participant? participantById(String id) =>
      participants.where((p) => p.id == id).firstOrNull;

  Participant? ownerParticipant(String groupId) {
    final group = groupById(groupId);
    return participants
        .where((p) => p.groupId == groupId && p.userId == group?.ownerId)
        .firstOrNull;
  }

  String participantName(String id) => participantById(id)?.name ?? '';

  String paymentTo(Payment p) =>
      p.toParticipantId ?? ownerParticipant(p.groupId)?.id ?? '';

  /// who owes who in a group. everyone on an expense owes the person who paid for it,
  /// and if 2 people owe each other it cancels out so only the difference is left
  List<Debt> groupDebts(String groupId) {
    final peopleIds = participants
        .where((p) => p.groupId == groupId)
        .map((p) => p.id)
        .toList();
    final groupPayments = payments.where((p) => p.groupId == groupId).toList();
    final cents = <String, int>{};
    String key(String a, String b) => '$a|$b';

    for (final expense in expenses.where((e) => e.groupId == groupId)) {
      for (final split in expenseSplits.where(
        (s) => s.expenseId == expense.id && s.participantId != expense.paidBy,
      )) {
        final k = key(split.participantId, expense.paidBy);
        cents[k] = (cents[k] ?? 0) + (split.amountOwed * 100).round();
      }
    }

    int paid(String from, String to, String status) => groupPayments
        .where(
          (p) =>
              p.participantId == from &&
              paymentTo(p) == to &&
              p.status == status,
        )
        .fold(0, (sum, p) => sum + (p.amount * 100).round());

    final debts = <Debt>[];
    for (var i = 0; i < peopleIds.length; i++) {
      for (var j = i + 1; j < peopleIds.length; j++) {
        final a = peopleIds[i];
        final b = peopleIds[j];
        final expenseNet = (cents[key(a, b)] ?? 0) - (cents[key(b, a)] ?? 0);
        final net =
            expenseNet - paid(a, b, 'confirmed') + paid(b, a, 'confirmed');
        final direction = net != 0 ? net : expenseNet;
        if (direction == 0) continue;
        final from = direction > 0 ? a : b;
        final to = direction > 0 ? b : a;
        final confirmed = paid(from, to, 'confirmed');
        final remaining = net.abs();
        debts.add(
          Debt(
            from: from,
            to: to,
            owed: (remaining + confirmed) / 100,
            confirmed: confirmed / 100,
            waiting: paid(from, to, 'sent') / 100,
            remaining: remaining / 100,
          ),
        );
      }
    }
    return debts;
  }

  List<Debt> debtsFrom(String participantId) {
    final person = participantById(participantId);
    return person == null
        ? []
        : groupDebts(
            person.groupId,
          ).where((d) => d.from == participantId && d.owed > 0).toList();
  }

  List<Debt> debtsTo(String participantId) {
    final person = participantById(participantId);
    return person == null
        ? []
        : groupDebts(
            person.groupId,
          ).where((d) => d.to == participantId && d.owed > 0).toList();
  }

  Balance _toBalance(List<Debt> debts) {
    final owed = sumCents(debts.map((d) => d.owed));
    final confirmed = sumCents(debts.map((d) => d.confirmed));
    final waiting = sumCents(debts.map((d) => d.waiting));
    final balance = sumCents(debts.map((d) => d.remaining));
    final status = waiting > 0
        ? 'sent'
        : owed == 0
        ? 'none'
        : balance == 0
        ? 'confirmed'
        : 'unpaid';
    return Balance(
      owed: owed,
      confirmed: confirmed,
      waiting: waiting,
      balance: balance,
      status: status,
    );
  }

  /// everything this person owes everyone. sent payments don't count until confirmed
  Balance participantBalance(String participantId) =>
      _toBalance(debtsFrom(participantId));

  /// just what [from] owes [to]
  Balance pairBalance(String from, String to) =>
      _toBalance(debtsFrom(from).where((d) => d.to == to).toList());

  /// their own part of every expense, ignoring who paid
  double participantShare(String participantId) => sumCents(
    expenseSplits
        .where((s) => s.participantId == participantId)
        .map((s) => s.amountOwed),
  );

  static const _ongoingDays = 30;

  GroupStats groupStats(String groupId) {
    final groupExpenses = expenses.where((e) => e.groupId == groupId).toList();
    final people = participants.where((p) => p.groupId == groupId).toList();
    final owner = ownerParticipant(groupId);
    final others = people
        .where((p) => p.id != owner?.id)
        .map((p) => pairBalance(p.id, owner?.id ?? ''))
        .toList();
    final dates = groupExpenses.map((e) => e.expenseDate).toList()..sort();
    final last = dates.isEmpty ? null : dates.last;

    final confirmed = sumCents(others.map((b) => b.confirmed));
    final waiting = sumCents(others.map((b) => b.waiting));
    return GroupStats(
      people: people.length,
      expenseCount: groupExpenses.length,
      total: sumCents(groupExpenses.map((e) => e.totalAmount)),
      owed: sumCents(others.map((b) => b.owed)),
      confirmed: confirmed,
      waiting: waiting,
      sent: sumCents([confirmed, waiting]),
      stillOwed: sumCents(others.map((b) => b.balance)),
      start: dates.isEmpty ? null : dates.first,
      end: last,
      // no end date in the database so "ongoing" just means something was added recently
      ongoing:
          last != null &&
          DateTime.now().difference(toDate(last)).inDays < _ongoingDays,
    );
  }
}
