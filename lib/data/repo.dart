import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../core/categories.dart';
import '../core/models.dart';
import '../core/sms_parser.dart';
import 'db.dart';
import 'sms_source.dart';

class Account {
  final String last4;
  final String label;
  final String kind; // bank or card
  Account(this.last4, this.label, this.kind);
}

class ImportResult {
  final int scanned;
  final int added;
  final int duplicates;
  ImportResult(this.scanned, this.added, this.duplicates);
}

/// Everything the screens need. Keeps all transactions in memory (a few
/// thousand rows is tiny) and notifies listeners when anything changes.
class Repo extends ChangeNotifier {
  Repo._();
  static final Repo i = Repo._();

  final _parser = SmsParser();
  late Database _db;
  List<Txn> all = [];
  Map<String, PayeeRule> rules = {};
  Map<String, Account> accounts = {};
  bool importing = false;
  String? lastError;
  DateTime? lastSync;

  Future<void> init() async {
    _db = await AppDb.open();
    await reload();
  }

  Future<void> reload() async {
    final rows = await _db.query('txns', orderBy: 'ts DESC');
    all = rows.map(Txn.fromRow).toList();
    rules = {for (final r in await _db.query('payees')) r['key'] as String: PayeeRule.fromRow(r)};
    accounts = {
      for (final r in await _db.query('accounts'))
        r['last4'] as String: Account(r['last4'] as String, r['label'] as String, r['kind'] as String)
    };
    final ls = await _meta('last_sync');
    lastSync = ls == null ? null : DateTime.fromMillisecondsSinceEpoch(int.parse(ls));
    notifyListeners();
  }

  Future<String?> _meta(String k) async {
    final r = await _db.query('meta', where: 'k = ?', whereArgs: [k]);
    return r.isEmpty ? null : r.first['v'] as String?;
  }

  Future<void> _setMeta(String k, String v) =>
      _db.insert('meta', {'k': k, 'v': v}, conflictAlgorithm: ConflictAlgorithm.replace);

  /// Reads new SMS (or all of them when [full] is true) and stores transactions.
  Future<ImportResult?> syncSms({bool full = false}) async {
    if (importing) return null;
    if (!await SmsSource.hasPermission()) return null;
    importing = true;
    lastError = null;
    notifyListeners();
    try {
      final since = full ? 0 : int.tryParse(await _meta('last_sms_ts') ?? '') ?? 0;
      final msgs = await SmsSource.inbox(since: since);
      var added = 0, dup = 0, maxTs = since;
      for (final m in msgs) {
        final ts = m.date.millisecondsSinceEpoch;
        if (ts > maxTs) maxTs = ts;
        if (!looksLikeBankSender(m.address)) continue;
        final r = await addMessage(source: 'sms', sourceId: m.id, time: m.date, body: m.body, sender: m.address);
        if (r == 1) added++;
        if (r == 0) dup++;
      }
      await _setMeta('last_sms_ts', '$maxTs');
      await _setMeta('last_sync', '${DateTime.now().millisecondsSinceEpoch}');
      await reload();
      return ImportResult(msgs.length, added, dup);
    } catch (e) {
      lastError = '$e';
      return null;
    } finally {
      importing = false;
      notifyListeners();
    }
  }

  /// Parses one message and stores it. Returns 1 if added, 0 if it was a
  /// duplicate, -1 if it was not a transaction.
  Future<int> addMessage({
    required String source,
    required String sourceId,
    required DateTime time,
    required String body,
    String? sender,
  }) async {
    final p = _parser.parse(body, sender: sender);
    if (p == null) {
      final looksMoney = RegExp(r'(rs\.?|inr|₹)\s*\d', caseSensitive: false).hasMatch(body) &&
          RegExp(r'debit|credit|spent|sent|paid', caseSensitive: false).hasMatch(body) &&
          !RegExp(r'\botp\b', caseSensitive: false).hasMatch(body);
      if (looksMoney) {
        await _db.insert('unread', {'source_id': '$source:$sourceId', 'ts': time.millisecondsSinceEpoch, 'sender': sender, 'body': body},
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      return -1;
    }
    final ts = time.millisecondsSinceEpoch;
    if (await _isDuplicate(p, ts)) return 0;

    if (p.account != null && !accounts.containsKey(p.account)) {
      final kind = p.method == Method.creditCard || p.type == TxnType.cardBill && p.direction == Direction.inflow ? 'card' : 'bank';
      final label = kind == 'card' ? 'Card XX${p.account}' : 'A/c XX${p.account}';
      await _db.insert('accounts', {'last4': p.account, 'label': label, 'kind': kind}, conflictAlgorithm: ConflictAlgorithm.ignore);
      accounts[p.account!] = Account(p.account!, label, kind);
    }

    final key = p.payeeKey;
    final rule = rules[key];
    var type = p.type;
    String name;
    String category;
    if (rule != null) {
      name = rule.name;
      category = rule.category;
      type = _typeForRule(rule, p.direction, p.type);
    } else {
      name = knownMerchantName(p.payeeName, p.vpa) ?? p.payeeName ?? p.vpa ?? 'Unknown payee';
      category = switch (p.type) {
        TxnType.cardBill => 'Card bill',
        TxnType.received => 'Money in',
        TxnType.refund => guessCategory(p.payeeName, p.vpa) == uncategorized ? 'Refund' : guessCategory(p.payeeName, p.vpa),
        _ => p.method == Method.cash ? 'Cash' : guessCategory(p.payeeName, p.vpa),
      };
    }

    final id = await _db.insert(
      'txns',
      {
        'source': source,
        'source_id': sourceId,
        'ts': ts,
        'amount': p.amount,
        'direction': p.direction.name,
        'method': p.method.name,
        'type': type.name,
        'account': p.account,
        'payee_key': key,
        'payee_name': name,
        'vpa': p.vpa,
        'ref': p.ref,
        'category': category,
        'body': body,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (id == 0) return 0;
    await _matchSelfTransfer(id, p, ts);
    return 1;
  }

  TxnType _typeForRule(PayeeRule rule, Direction dir, TxnType parsed) {
    if (parsed == TxnType.cardBill || parsed == TxnType.refund) return parsed;
    if (dir == Direction.inflow) return TxnType.received;
    return rule.countsAsSpend ? TxnType.spend : TxnType.transfer;
  }

  Future<bool> _isDuplicate(ParsedTxn p, int ts) async {
    if (p.ref != null) {
      final r = await _db.query('txns',
          columns: ['id'], where: 'ref = ? AND amount = ? AND direction = ?', whereArgs: [p.ref, p.amount, p.direction.name], limit: 1);
      if (r.isNotEmpty) return true;
    }
    const win = 10 * 60 * 1000;
    final r = await _db.query('txns',
        columns: ['id'],
        where: 'amount = ? AND direction = ? AND IFNULL(account, "") = ? AND ts BETWEEN ? AND ?',
        whereArgs: [p.amount, p.direction.name, p.account ?? '', ts - win, ts + win],
        limit: 1);
    return r.isNotEmpty;
  }

  /// Same amount leaving one of your accounts and arriving in another within
  /// 10 minutes is a transfer to yourself, not spending.
  Future<void> _matchSelfTransfer(int id, ParsedTxn p, int ts) async {
    if (p.account == null || p.type == TxnType.cardBill) return;
    const win = 10 * 60 * 1000;
    final other = p.direction == Direction.out ? 'inflow' : 'out';
    final r = await _db.query('txns',
        columns: ['id'],
        where: 'amount = ? AND direction = ? AND account IS NOT NULL AND account != ? AND ts BETWEEN ? AND ? AND type IN ("spend","received")',
        whereArgs: [p.amount, other, p.account, ts - win, ts + win],
        limit: 1);
    if (r.isEmpty) return;
    await _db.update('txns', {'type': 'transfer', 'category': 'Self transfer', 'payee_name': 'Own account'},
        where: 'id IN (?, ?)', whereArgs: [id, r.first['id']]);
  }

  /// Save a label for a payee and apply it to all past payments.
  Future<void> saveRule(PayeeRule rule) async {
    await _db.insert('payees', rule.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
    final batch = _db.batch();
    batch.update('txns', {'payee_name': rule.name, 'category': rule.category},
        where: 'payee_key = ? AND type NOT IN ("cardBill")', whereArgs: [rule.key]);
    batch.update('txns', {'type': rule.countsAsSpend ? 'spend' : 'transfer'},
        where: 'payee_key = ? AND direction = "out" AND type IN ("spend","transfer") AND category != "Self transfer"',
        whereArgs: [rule.key]);
    await batch.commit(noResult: true);
    await reload();
  }

  Future<void> renameAccount(String last4, String label) async {
    await _db.update('accounts', {'label': label}, where: 'last4 = ?', whereArgs: [last4]);
    await reload();
  }

  Future<void> addCash({required double amount, required String what, required String category, DateTime? when}) async {
    await _db.insert('txns', {
      'source': 'manual',
      'source_id': '${DateTime.now().microsecondsSinceEpoch}',
      'ts': (when ?? DateTime.now()).millisecondsSinceEpoch,
      'amount': amount,
      'direction': 'out',
      'method': 'cash',
      'type': 'spend',
      'account': null,
      'payee_key': what.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]+'), ' ').trim(),
      'payee_name': what,
      'category': category,
    });
    await reload();
  }

  Future<void> deleteTxn(int id) async {
    await _db.delete('txns', where: 'id = ?', whereArgs: [id]);
    await reload();
  }

  Future<List<Map<String, Object?>>> unreadMessages() => _db.query('unread', orderBy: 'ts DESC', limit: 200);

  Future<void> wipeAll() async {
    for (final t in ['txns', 'payees', 'accounts', 'meta', 'unread']) {
      await _db.delete(t);
    }
    await reload();
  }

  String accountLabel(String? last4) => last4 == null ? 'Cash' : (accounts[last4]?.label ?? 'XX$last4');
}
