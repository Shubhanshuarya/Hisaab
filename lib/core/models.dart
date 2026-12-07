// Core data types shared by the parser, database and UI.

enum Direction { out, inflow }

enum Method { upi, debitCard, creditCard, netBanking, wallet, cash, other }

/// What a transaction means for your totals.
/// Only [spend] counts as spending; [refund] reduces it.
enum TxnType { spend, transfer, cardBill, received, refund }

extension MethodLabel on Method {
  String get label => switch (this) {
        Method.upi => 'UPI',
        Method.debitCard => 'Debit card',
        Method.creditCard => 'Credit card',
        Method.netBanking => 'Net banking',
        Method.wallet => 'Wallet',
        Method.cash => 'Cash',
        Method.other => 'Other',
      };
}

extension TxnTypeLabel on TxnType {
  String get label => switch (this) {
        TxnType.spend => 'Spend',
        TxnType.transfer => 'Transfer',
        TxnType.cardBill => 'Card bill',
        TxnType.received => 'Received',
        TxnType.refund => 'Refund',
      };
}

/// Result of reading one bank message, before any of your rules are applied.
class ParsedTxn {
  final double amount;
  final Direction direction;
  final Method method;
  final TxnType type;
  final String? account; // last 3-4 digits of account or card
  final String? vpa; // UPI handle, lower case
  final String? payeeName; // name or merchant as written in the message
  final String? ref; // UPI / bank reference number

  const ParsedTxn({
    required this.amount,
    required this.direction,
    required this.method,
    required this.type,
    this.account,
    this.vpa,
    this.payeeName,
    this.ref,
  });

  /// Stable key used to remember a payee: the UPI handle if there is one,
  /// otherwise the cleaned-up name.
  String get payeeKey {
    if (vpa != null) return vpa!;
    if (payeeName != null && payeeName!.isNotEmpty) {
      return payeeName!.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]+'), ' ').trim();
    }
    return 'UNKNOWN';
  }

  @override
  String toString() =>
      'ParsedTxn($amount ${direction.name} ${method.name} ${type.name} acct=$account vpa=$vpa name=$payeeName ref=$ref)';
}

/// A stored transaction, with your labels applied.
class Txn {
  final int id;
  final String source; // sms, gmail, manual
  final DateTime time;
  final double amount;
  final Direction direction;
  final Method method;
  final TxnType type;
  final String? account;
  final String payeeKey;
  final String payeeName;
  final String category;
  final String? body;

  const Txn({
    required this.id,
    required this.source,
    required this.time,
    required this.amount,
    required this.direction,
    required this.method,
    required this.type,
    required this.account,
    required this.payeeKey,
    required this.payeeName,
    required this.category,
    this.body,
  });

  bool get isSpend => type == TxnType.spend && direction == Direction.out;

  /// Signed amount for spending totals: spends add, refunds subtract.
  double get spendValue => switch (type) {
        TxnType.spend when direction == Direction.out => amount,
        TxnType.refund => -amount,
        _ => 0,
      };

  factory Txn.fromRow(Map<String, Object?> r) => Txn(
        id: r['id'] as int,
        source: r['source'] as String,
        time: DateTime.fromMillisecondsSinceEpoch(r['ts'] as int),
        amount: (r['amount'] as num).toDouble(),
        direction: Direction.values.byName(r['direction'] as String),
        method: Method.values.byName(r['method'] as String),
        type: TxnType.values.byName(r['type'] as String),
        account: r['account'] as String?,
        payeeKey: r['payee_key'] as String,
        payeeName: r['payee_name'] as String,
        category: r['category'] as String,
        body: r['body'] as String?,
      );
}

/// Your saved label for a payee. Applied to past and future payments.
class PayeeRule {
  final String key;
  final String name;
  final String category;
  final bool isPerson;
  final bool countsAsSpend;

  const PayeeRule({
    required this.key,
    required this.name,
    required this.category,
    this.isPerson = false,
    this.countsAsSpend = true,
  });

  Map<String, Object?> toRow() => {
        'key': key,
        'name': name,
        'category': category,
        'is_person': isPerson ? 1 : 0,
        'counts_spend': countsAsSpend ? 1 : 0,
      };

  factory PayeeRule.fromRow(Map<String, Object?> r) => PayeeRule(
        key: r['key'] as String,
        name: r['name'] as String,
        category: r['category'] as String,
        isPerson: (r['is_person'] as int) == 1,
        countsAsSpend: (r['counts_spend'] as int) == 1,
      );
}
