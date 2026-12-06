enum CustodyEntryKind {
  deposit,
  withdrawal;

  String get databaseValue => name;

  String get label => this == deposit ? 'Uang masuk' : 'Uang keluar';

  static CustodyEntryKind fromValue(String value) => value == 'withdrawal'
      ? CustodyEntryKind.withdrawal
      : CustodyEntryKind.deposit;
}

class CustodyAccount {
  const CustodyAccount({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  final String id;
  final String name;
  final DateTime createdAt;

  CustodyAccount copyWith({String? name}) =>
      CustodyAccount(id: id, name: name ?? this.name, createdAt: createdAt);

  factory CustodyAccount.fromMap(Map<String, dynamic> map) => CustodyAccount(
    id: map['id'] as String,
    name: map['name'] as String,
    createdAt: DateTime.parse(map['created_at'] as String).toLocal(),
  );
}

class CustodyEntry {
  const CustodyEntry({
    required this.id,
    required this.accountId,
    required this.kind,
    required this.amount,
    required this.date,
    this.note = '',
  });

  final String id;
  final String accountId;
  final CustodyEntryKind kind;
  final double amount;
  final DateTime date;
  final String note;

  CustodyEntry copyWith({
    CustodyEntryKind? kind,
    double? amount,
    DateTime? date,
    String? note,
  }) => CustodyEntry(
    id: id,
    accountId: accountId,
    kind: kind ?? this.kind,
    amount: amount ?? this.amount,
    date: date ?? this.date,
    note: note ?? this.note,
  );

  factory CustodyEntry.fromMap(Map<String, dynamic> map) => CustodyEntry(
    id: map['id'] as String,
    accountId: map['account_id'] as String,
    kind: CustodyEntryKind.fromValue(map['entry_type'] as String),
    amount: _toDouble(map['amount']),
    date: DateTime.parse(map['entry_date'] as String),
    note: map['note'] as String? ?? '',
  );
}

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}
