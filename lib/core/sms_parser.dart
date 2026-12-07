import 'models.dart';

/// Reads Indian bank, card and UPI alert messages.
///
/// Returns null for anything that is not a completed money movement:
/// OTPs, offers, balance alerts, payment requests, reminders.
class SmsParser {
  static final _skip = RegExp(
    r'\botp\b|one[ -]?time password|verification code|'
    r'requested money|collect request|has requested|'
    r'will be debited|is due|due date|minimum amount due|total amount due|'
    r'pre-?approved|eligible for|apply now|offer|cashback of upto|'
    r'failed|declined|unsuccessful|reversed? (?:will|shall)',
    caseSensitive: false,
  );

  static final _currencyAmount = RegExp(
    r'(?:rs\.?|inr|₹)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)',
    caseSensitive: false,
  );
  static final _byAmount = RegExp(
    r'(?:debited|credited)\s+(?:by|for|with)\s+(?:rs\.?|inr|₹)?\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)',
    caseSensitive: false,
  );

  static final _debitWords = RegExp(
    r'\b(debited|spent|sent|paid|withdrawn|withdrawal|purchase|debit)\b',
    caseSensitive: false,
  );
  static final _creditWords = RegExp(
    r'\b(credited|received|deposited|refund(?:ed)?|reversed|credit of)\b',
    caseSensitive: false,
  );

  static final _account = RegExp(
    r'(?:a/?c|acct|account|card|ac)(?:\s*(?:no\.?|number|ending(?: with)?))?[\s:.\-]*'
    r'(?:[x*]+|\.{2,})\s*([0-9]{3,4})\b',
    caseSensitive: false,
  );
  static final _accountEnding = RegExp(r'ending (?:with )?([0-9]{4})', caseSensitive: false);

  static final _vpa = RegExp(r'\b([a-z0-9][a-z0-9.\-_]{1,}@[a-z][a-z0-9]{1,})\b', caseSensitive: false);

  static final _ref = RegExp(
    r'(?:upi\s*ref(?:erence)?(?:\s*no)?|ref(?:erence)?(?:\s*no)?|refno|utr(?:\s*no)?|rrn|txn\s*id)[\s:.#-]*([0-9]{6,})',
    caseSensitive: false,
  );
  static final _upiPath = RegExp(r'upi/(?:p2[am]|[a-z]+)/([0-9]{6,})/([^/\n]+?)(?:/|\s{2,}|\.|\s+not|\s*$)', caseSensitive: false);

  ParsedTxn? parse(String body, {String? sender}) {
    final text = body.replaceAll('\r', '');
    final lower = text.toLowerCase();
    if (_skip.hasMatch(text)) {
      // A real "refund credited" message can mention "failed"; keep those.
      final isRefund = RegExp(r'refund|reversed', caseSensitive: false).hasMatch(text) &&
          RegExp(r'credited', caseSensitive: false).hasMatch(text);
      if (!isRefund) return null;
    }

    final amount = _amount(text);
    if (amount == null || amount <= 0) return null;

    final d = _debitWords.firstMatch(text);
    final c = _creditWords.firstMatch(text);
    if (d == null && c == null) return null;
    final Direction dir;
    if (d != null && c != null) {
      dir = d.start <= c.start ? Direction.out : Direction.inflow;
    } else {
      dir = d != null ? Direction.out : Direction.inflow;
    }

    final method = _method(lower);
    final account = _account.firstMatch(text)?.group(1) ?? _accountEnding.firstMatch(text)?.group(1);
    String? vpa = _vpa.firstMatch(text)?.group(1)?.toLowerCase();
    if (vpa != null && RegExp(r'\.(com|in|net|org)$').hasMatch(vpa)) vpa = null; // e-mail, not UPI

    String? ref = _ref.firstMatch(text)?.group(1);
    String? name;
    final upiPath = _upiPath.firstMatch(text);
    if (upiPath != null) {
      ref ??= upiPath.group(1);
      name = upiPath.group(2);
    }
    name ??= _payeeName(text, dir);
    name = _clean(name);

    var type = dir == Direction.out ? TxnType.spend : TxnType.received;
    final isCardBill = _isCardBill(lower, name, vpa, dir);
    if (isCardBill) {
      type = TxnType.cardBill;
    } else if (dir == Direction.inflow &&
        RegExp(r'refund|reversed|reversal|cashback', caseSensitive: false).hasMatch(text)) {
      type = TxnType.refund;
    } else if (method == Method.creditCard && dir == Direction.inflow) {
      type = TxnType.refund; // money back onto a card that isn't a bill payment
    }

    var m = method;
    if (RegExp(r'\batm\b|cash withdrawal|withdrawn', caseSensitive: false).hasMatch(text) && dir == Direction.out) {
      m = Method.cash;
      name ??= 'ATM withdrawal';
    }

    return ParsedTxn(
      amount: amount,
      direction: dir,
      method: m,
      type: type,
      account: account,
      vpa: vpa,
      payeeName: name,
      ref: ref,
    );
  }

  double? _amount(String text) {
    // Prefer the amount nearest a debit/credit word, ignoring "Avl Bal"/"limit" amounts.
    final candidates = <({double v, int pos})>[];
    for (final m in [..._byAmount.allMatches(text), ..._currencyAmount.allMatches(text)]) {
      final before = text.substring(0, m.start).toLowerCase();
      final tail = before.length > 20 ? before.substring(before.length - 20) : before;
      if (RegExp(r'(bal(ance)?|limit|avl\.?|available)[\s:.]*(is\s*)?$').hasMatch(tail.trim())) continue;
      final v = double.tryParse(m.group(1)!.replaceAll(',', ''));
      if (v != null) candidates.add((v: v, pos: m.start));
    }
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => a.pos.compareTo(b.pos));
    return candidates.first.v;
  }

  Method _method(String lower) {
    if (lower.contains('credit card') || lower.contains('avl limit') || lower.contains('available limit') ||
        lower.contains('avl lmt')) {
      return Method.creditCard;
    }
    if (lower.contains('debit card') || RegExp(r'\bpos\b').hasMatch(lower)) return Method.debitCard;
    if (RegExp(r'\bupi\b|\bvpa\b|@[a-z]{2,}').hasMatch(lower)) return Method.upi;
    if (RegExp(r'\b(neft|imps|rtgs|net ?banking|\bib\b)').hasMatch(lower)) return Method.netBanking;
    if (RegExp(r'wallet|paytm balance|amazon pay balance').hasMatch(lower)) return Method.wallet;
    if (RegExp(r'\bcard\b').hasMatch(lower) && RegExp(r'spent|purchase|used').hasMatch(lower)) {
      return Method.creditCard;
    }
    return Method.other;
  }

  bool _isCardBill(String lower, String? name, String? vpa, Direction dir) {
    final payee = '${name ?? ''} ${vpa ?? ''}'.toLowerCase();
    if (dir == Direction.inflow &&
        lower.contains('card') &&
        RegExp(r'payment (?:of .{0,30})?(?:has been )?received|received (?:a )?payment|thank you for (?:the |your )?payment|payment .{0,40}credited')
            .hasMatch(lower)) {
      return true;
    }
    if (dir == Direction.out &&
        (RegExp(r'credit card (?:bill|payment)|cc (?:bill|payment)|towards (?:your )?.{0,25}credit card').hasMatch(lower) ||
            RegExp(r'(^|[^a-z])cred([^a-z]|$)|cred\.club|billdesk.*card|card bill').hasMatch(payee))) {
      return true;
    }
    return false;
  }

  String? _payeeName(String text, Direction dir) {
    final patterns = dir == Direction.out
        ? [
            RegExp(r'\btrf to\s+(.+?)(?:\s+ref|\s+refno|\.|\n|$)', caseSensitive: false),
            RegExp(r'^to\s+(?:vpa\s+)?(.+)$', caseSensitive: false, multiLine: true),
            RegExp(r'\b(?:at|to)\s+(?:vpa\s+)?([A-Za-z0-9][A-Za-z0-9 .&\-_@*]{1,40}?)(?:\s+on\b|\s+ref|\s+upi|\s+via|\s+using|\s*\(|\.\s|\.$|\n|,|$)', caseSensitive: false),
            RegExp(r'\bon\s+\d{1,2}[-/ ]?\w{2,3}[-/ ]?\d{2,4}\s+on\s+([A-Za-z0-9][A-Za-z0-9 .&\-_*]{1,40}?)(?:\.|\n|,|$)', caseSensitive: false),
          ]
        : [
            RegExp(r'^from\s+(?:vpa\s+)?(.+)$', caseSensitive: false, multiLine: true),
            RegExp(r'\b(?:by|from)\s+(?:vpa\s+)?([A-Za-z0-9][A-Za-z0-9 .&\-_@]{1,40}?)(?:\s+on\b|\s+ref|\s+upi|\s*\(|\.\s|\.$|\n|,|$)', caseSensitive: false),
          ];
    for (final p in patterns) {
      for (final m in p.allMatches(text)) {
        final v = m.group(1)!.trim();
        if (_isNoise(v)) continue;
        return v;
      }
    }
    return null;
  }

  bool _isNoise(String v) {
    final l = v.toLowerCase();
    return l.isEmpty ||
        RegExp(r'^(your|you|a/?c|ac|account|acct|the|card|hdfc|icici|sbi|axis|kotak|bank|upi|neft|imps|rtgs)\b').hasMatch(l) ||
        RegExp(r'^[x*]+\d+$').hasMatch(l) ||
        RegExp(r'^\d').hasMatch(l) ||
        l.startsWith('block') ||
        l.startsWith('call');
  }

  String? _clean(String? s) {
    if (s == null) return null;
    var v = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    v = v.replaceAll(RegExp(r'^(vpa|mr\.?|ms\.?|mrs\.?)\s+', caseSensitive: false), '');
    v = v.replaceAll(RegExp(r'[.,;:\-]+$'), '').trim();
    if (v.isEmpty) return null;
    if (v.contains('@')) return null; // handled as VPA
    return v;
  }
}

/// True if the sender looks like a bank/business header (e.g. "AX-HDFCBK"),
/// not a personal phone number.
bool looksLikeBankSender(String? address) {
  if (address == null) return false;
  final a = address.trim().toUpperCase();
  if (RegExp(r'^\+?\d{6,}$').hasMatch(a)) return false;
  return RegExp(r'^[A-Z]{2}-[A-Z0-9]{3,9}(-[A-Z])?$').hasMatch(a) || RegExp(r'^[A-Z0-9]{5,9}$').hasMatch(a);
}
