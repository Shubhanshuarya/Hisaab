import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/core/models.dart';
import 'package:hisaab/data/repo.dart';
import 'package:hisaab/ui/common.dart';
import 'package:hisaab/ui/home.dart';
import 'package:hisaab/ui/payees.dart';
import 'package:hisaab/ui/people.dart';
import 'package:hisaab/ui/reports.dart';
import 'package:material_ui/material_ui.dart';

Txn t(int id, double amt, String name, String cat, {TxnType type = TxnType.spend, Direction dir = Direction.out, int daysAgo = 0}) => Txn(
      id: id,
      source: 'sms',
      time: DateTime.now().subtract(Duration(days: daysAgo, minutes: id)),
      amount: amt,
      direction: dir,
      method: Method.upi,
      type: type,
      account: '1234',
      payeeKey: name.toUpperCase(),
      payeeName: name,
      category: cat,
      body: 'Rs.$amt debited from A/c XX1234',
    );

void main() {
  setUp(() {
    Repo.i.all = [
      for (var i = 0; i < 30; i++) t(i, 30 + i.toDouble(), 'Canteen Ramesh', 'Food', daysAgo: i % 5),
      t(100, 214, 'Uber', 'Travel'),
      t(101, 50, '98xxxx4410@ybl', 'Uncategorized'),
      t(102, 650, 'Shubham', 'Money in', type: TxnType.received, dir: Direction.inflow),
      t(103, 18540, 'CRED', 'Card bill', type: TxnType.cardBill),
      t(104, 1299, 'Amazon', 'Shopping', daysAgo: 40),
    ];
  });

  Future<void> pump(WidgetTester tester, Widget w) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    await tester.pumpWidget(MaterialApp(theme: appTheme(), home: Scaffold(body: w)));
    await tester.pump();
  }

  testWidgets('home shows month total and small spends', (tester) async {
    await pump(tester, HomeScreen(onSeePayees: () {}));
    expect(find.text('Spent this month'), findsOneWidget);
    expect(find.textContaining('payments under ₹100'), findsOneWidget);
  });

  testWidgets('payees groups and uncategorized banner', (tester) async {
    await pump(tester, const PayeesScreen());
    expect(find.text('Canteen Ramesh'), findsOneWidget);
    expect(find.text('Uncategorized · ₹50'), findsOneWidget);
    await tester.tap(find.text('By category'));
    await tester.pump();
    expect(find.text('Food'), findsOneWidget);
  });

  testWidgets('reports switch periods', (tester) async {
    await pump(tester, const ReportsScreen());
    for (final p in ['Week', 'Year', 'Month']) {
      await tester.tap(find.text(p));
      await tester.pump();
    }
    expect(find.text('By category'), findsOneWidget);
  });

  testWidgets('people screen empty state', (tester) async {
    await pump(tester, const PeopleScreen());
    expect(find.text('People'), findsOneWidget);
  });

  test('card bills and money in are not spending', () {
    expect(sumSpend(Repo.i.all.where((x) => x.payeeName == 'CRED')), 0);
    expect(sumSpend(Repo.i.all.where((x) => x.payeeName == 'Shubham')), 0);
  });
}
