// Field names match the JSON the backend sends. Same shapes as frontend/src/store.ts.

double _num(dynamic v) => v == null ? 0 : (v as num).toDouble();

class User {
  User({
    required this.id,
    required this.name,
    required this.email,
    required this.emailVerified,
    required this.createdAt,
  });
  final String id;
  String name;
  String email;
  bool emailVerified;
  final String createdAt;

  factory User.fromJson(Map<String, dynamic> j) => User(
    id: j['_id'] as String,
    name: (j['name'] ?? '') as String,
    email: (j['email'] ?? '') as String,
    emailVerified: j['email_verified'] == true,
    createdAt: (j['created_at'] ?? '') as String,
  );
}

class Group {
  Group({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.createdAt,
    this.scene,
  });
  final String id;
  String name;
  final String ownerId;
  final String createdAt;
  String? scene;

  factory Group.fromJson(Map<String, dynamic> j) => Group(
    id: j['_id'] as String,
    name: (j['name'] ?? '') as String,
    ownerId: (j['owner_id'] ?? '') as String,
    createdAt: (j['created_at'] ?? '') as String,
    scene: j['scene'] as String?,
  );
}

class Participant {
  Participant({
    required this.id,
    required this.name,
    this.email,
    required this.groupId,
    required this.accessToken,
    this.userId,
  });
  final String id;
  String name;
  String? email;
  final String groupId;
  String accessToken;
  final String? userId;

  factory Participant.fromJson(Map<String, dynamic> j) => Participant(
    id: j['_id'] as String,
    name: (j['name'] ?? '') as String,
    email: j['email'] as String?,
    groupId: (j['group_id'] ?? '') as String,
    accessToken: (j['access_token'] ?? '') as String,
    userId: j['user_id'] as String?,
  );
}

class Category {
  Category({
    required this.id,
    required this.name,
    required this.groupId,
    required this.color,
  });
  final String id;
  String name;
  final String? groupId; // null = default category every group gets
  final String color;

  factory Category.fromJson(Map<String, dynamic> j) => Category(
    id: j['_id'] as String,
    name: (j['name'] ?? '') as String,
    groupId: j['group_id'] as String?,
    color: (j['color'] ?? '#2b7f9e') as String,
  );
}

enum SplitType { equal, exact, percent, shares }

SplitType splitTypeFrom(String? s) => SplitType.values.firstWhere(
  (t) => t.name == s,
  orElse: () => SplitType.equal,
);

class Expense {
  Expense({
    required this.id,
    required this.groupId,
    this.categoryId,
    required this.title,
    required this.paidBy,
    required this.totalAmount,
    required this.expenseDate,
    required this.createdAt,
    required this.splitType,
  });
  final String id;
  final String groupId;
  String? categoryId;
  String title;
  String paidBy;
  double totalAmount;
  String expenseDate; // yyyy-mm-dd
  final String createdAt;
  SplitType splitType;

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
    id: j['_id'] as String,
    groupId: (j['group_id'] ?? '') as String,
    categoryId: j['category_id'] as String?,
    title: (j['title'] ?? '') as String,
    paidBy: (j['paid_by'] ?? '') as String,
    totalAmount: _num(j['total_amount']),
    expenseDate: (j['expense_date'] ?? '') as String,
    createdAt: (j['created_at'] ?? '') as String,
    splitType: splitTypeFrom(j['split_type'] as String?),
  );
}

class ExpenseSplit {
  ExpenseSplit({
    required this.id,
    required this.expenseId,
    required this.participantId,
    required this.amountOwed,
    required this.splitValue,
  });
  final String id;
  final String expenseId;
  final String participantId;
  final double amountOwed;
  final double splitValue;

  factory ExpenseSplit.fromJson(Map<String, dynamic> j) => ExpenseSplit(
    id: j['_id'] as String,
    expenseId: (j['expense_id'] ?? '') as String,
    participantId: (j['participant_id'] ?? '') as String,
    amountOwed: _num(j['amount_owed']),
    splitValue: _num(j['split_value']),
  );

  Map<String, dynamic> toJson() => {
    '_id': id,
    'expense_id': expenseId,
    'participant_id': participantId,
    'amount_owed': amountOwed,
    'split_value': splitValue,
  };
}

/// sent = marked as sent, waiting on the receiver. confirmed / disputed = the receiver answered
class Payment {
  Payment({
    required this.id,
    required this.participantId,
    this.toParticipantId,
    required this.groupId,
    required this.amount,
    required this.status,
    required this.paymentMethod,
    this.transactionId,
    this.sentAt,
    this.paidAt,
    this.recordedByOwner = false,
  });
  final String id;
  final String participantId;
  final String? toParticipantId; // blank = the owner
  final String groupId;
  final double amount;
  String status;
  final String paymentMethod;
  final String? transactionId;
  final String? sentAt;
  String? paidAt;
  final bool recordedByOwner;

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
    id: j['_id'] as String,
    participantId: (j['participant_id'] ?? '') as String,
    toParticipantId: j['to_participant_id'] as String?,
    groupId: (j['group_id'] ?? '') as String,
    amount: _num(j['amount']),
    status: (j['status'] ?? 'sent') as String,
    paymentMethod: (j['payment_method'] ?? '') as String,
    transactionId: j['transaction_id'] as String?,
    sentAt: j['sent_at'] as String?,
    paidAt: j['paid_at'] as String?,
    recordedByOwner: j['recorded_by_owner'] == true,
  );
}

class Debt {
  Debt({
    required this.from,
    required this.to,
    required this.owed,
    required this.confirmed,
    required this.waiting,
    required this.remaining,
  });
  final String from;
  final String to;
  final double owed;
  final double confirmed;
  final double waiting;
  final double remaining;
}

class Balance {
  Balance({
    required this.owed,
    required this.confirmed,
    required this.waiting,
    required this.balance,
    required this.status,
  });
  final double owed;
  final double confirmed;
  final double waiting;
  final double balance;
  final String status; // unpaid | sent | confirmed | none
}

class SplitRow {
  SplitRow({
    required this.participantId,
    required this.included,
    required this.value,
  });
  final String participantId;
  final bool included;
  final double value;
}

class SplitResult {
  SplitResult({
    required this.byPerson,
    required this.splitTotal,
    required this.percentTotal,
    required this.balanced,
  });
  final Map<String, double> byPerson;
  final double splitTotal;
  final double percentTotal;
  final bool balanced;
}

class GroupStats {
  GroupStats({
    required this.people,
    required this.expenseCount,
    required this.total,
    required this.owed,
    required this.confirmed,
    required this.waiting,
    required this.sent,
    required this.stillOwed,
    required this.start,
    required this.end,
    required this.ongoing,
  });
  final int people;
  final int expenseCount;
  final double total;
  final double owed;
  final double confirmed;
  final double waiting;
  final double sent;
  final double stillOwed;
  final String? start;
  final String? end;
  final bool ongoing;
}
