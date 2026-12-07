import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/core/models.dart';
import 'package:hisaab/core/sms_parser.dart';
import 'package:hisaab/core/categories.dart';

void main() {
  final p = SmsParser();

  test('HDFC UPI multi-line sent', () {
    final t = p.parse('Sent Rs.30.00\nFrom HDFC Bank A/C *1234\nTo RAMESH KUMAR\nOn 07/12/26\nRef 634512987610\nNot You?\nCall 18002586161/SMS BLOCK UPI to 7308080808')!;
    expect(t.amount, 30);
    expect(t.direction, Direction.out);
    expect(t.account, '1234');
    expect(t.payeeName, 'RAMESH KUMAR');
    expect(t.ref, '634512987610');
    expect(t.type, TxnType.spend);
  });

  test('UPI debit to VPA', () {
    final t = p.parse('Rs.50.00 debited from A/c XX1234 on 07-12-26 to VPA 98xxxx4410@ybl. UPI Ref 634512987610.')!;
    expect(t.amount, 50);
    expect(t.method, Method.upi);
    expect(t.vpa, '98xxxx4410@ybl');
    expect(t.payeeKey, '98xxxx4410@ybl');
    expect(t.account, '1234');
  });

  test('SBI UPI without currency symbol', () {
    final t = p.parse('Dear UPI user A/C X7790 debited by 40.0 on date 07Dec26 trf to RAMESH Refno 634512987611. If not u? call 1800111109. -SBI')!;
    expect(t.amount, 40);
    expect(t.account, '7790');
    expect(t.payeeName, 'RAMESH');
    expect(t.ref, '634512987611');
  });

  test('ICICI credit card spend ignores available limit', () {
    final t = p.parse('INR 1,299.00 spent using ICICI Bank Card XX4321 on 07-Dec-26 on AMAZON. Avl Limit: INR 1,20,000.00. If not you, call 1800 2662/SMS BLOCK 4321 to 9215676766.')!;
    expect(t.amount, 1299);
    expect(t.method, Method.creditCard);
    expect(t.account, '4321');
    expect(t.payeeName, 'AMAZON');
    expect(t.type, TxnType.spend);
  });

  test('HDFC card spend at merchant', () {
    final t = p.parse('Rs.214 spent on HDFC Bank Credit Card x8812 at UBER INDIA on 2026-12-07:09:40:11. Not You? To Block+Reissue Call 18002586161')!;
    expect(t.amount, 214);
    expect(t.method, Method.creditCard);
    expect(t.payeeName, 'UBER INDIA');
    expect(guessCategory(t.payeeName, t.vpa), 'Travel');
  });

  test('money received from friend', () {
    final t = p.parse('Rs.650.00 credited to A/c XX1234 on 07-12-26 by VPA shubham@okaxis (UPI Ref No 634512987612).')!;
    expect(t.direction, Direction.inflow);
    expect(t.type, TxnType.received);
    expect(t.vpa, 'shubham@okaxis');
  });

  test('Axis UPI path format', () {
    final t = p.parse('INR 500.00 debited\nA/c no. XX5678\n07-12-26, 10:15:00\nUPI/P2M/634512987613/SWIGGY\nNot you? SMS BLOCKUPI Cust ID to 919951860002\nAxis Bank')!;
    expect(t.amount, 500);
    expect(t.account, '5678');
    expect(t.payeeName, 'SWIGGY');
    expect(t.ref, '634512987613');
  });

  test('credit card bill payment received on card', () {
    final t = p.parse('Dear Customer, Payment of INR 18,540.00 has been received towards your ICICI Bank Credit Card XX4321 on 05-Dec-26. Thank you.')!;
    expect(t.type, TxnType.cardBill);
    expect(t.amount, 18540);
  });

  test('card bill paid from bank via CRED', () {
    final t = p.parse('Rs.17200.00 debited from A/c XX1234 on 05-12-26 to VPA cred.club@axisbank. UPI Ref 634512987699.')!;
    expect(t.type, TxnType.cardBill);
  });

  test('refund credited', () {
    final t = p.parse('Refund of Rs.389.00 credited to your A/c XX1234 from SWIGGY on 06-12-26.')!;
    expect(t.type, TxnType.refund);
    expect(t.direction, Direction.inflow);
  });

  test('ATM withdrawal', () {
    final t = p.parse('Rs.2000.00 withdrawn at ATM S1AW0123 from A/c XX1234 on 02-12-26. Avl Bal Rs.45,210.00')!;
    expect(t.method, Method.cash);
    expect(t.amount, 2000);
  });

  test('PNB style debit then credit picks debit', () {
    final t = p.parse('Your a/c no. XXXXXXXX1234 is debited for Rs.30.00 on 07-12-2026 and credited to a/c no. XXXXXXXX9876 (UPI Ref no 634512987615)')!;
    expect(t.direction, Direction.out);
    expect(t.amount, 30);
    expect(t.ref, '634512987615');
  });

  test('Kotak sent to handle', () {
    final t = p.parse('Sent Rs.30.00 from Kotak Bank AC X1234 to canteen@ybl on 07-12-26.UPI Ref 634512987614. Not you, https://kotak.com/KBANKT/Fraud')!;
    expect(t.vpa, 'canteen@ybl');
    expect(t.account, '1234');
    expect(guessCategory(t.payeeName, t.vpa), 'Food');
  });

  test('salary credit via NEFT', () {
    final t = p.parse('Rs 85,000.00 credited to A/c XX1234 on 01-12-26 by NEFT from ACME TECHNOLOGIES PVT LTD. Avl Bal Rs 1,02,340.50')!;
    expect(t.type, TxnType.received);
    expect(t.method, Method.netBanking);
    expect(t.amount, 85000);
  });

  test('skips OTP, requests, reminders and balance alerts', () {
    expect(p.parse('123456 is your OTP for txn of Rs.500 at AMAZON. Do not share.'), isNull);
    expect(p.parse('shubham@okaxis has requested money of Rs.200 on Google Pay.'), isNull);
    expect(p.parse('Your ICICI Credit Card XX4321 statement: Total Amount Due Rs.18,540, due date 10-Dec-26.'), isNull);
    expect(p.parse('Available balance in A/c XX1234 is Rs.45,210.00 as on 07-12-26.'), isNull);
    expect(p.parse('Get a pre-approved loan of Rs 5,00,000. Apply now!'), isNull);
  });

  test('bank sender detection', () {
    expect(looksLikeBankSender('AX-HDFCBK'), isTrue);
    expect(looksLikeBankSender('JD-SBIUPI-S'), isTrue);
    expect(looksLikeBankSender('+919876543210'), isFalse);
  });
}
