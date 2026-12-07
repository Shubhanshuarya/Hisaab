import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../data/repo.dart';
import 'common.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int p = 1; // 0 week, 1 month, 2 year

  @override
  Widget build(BuildContext context) {
    final all = Repo.i.all;
    final now = DateTime.now();
    late DateTime start, end, prevStart;
    late String periodLabel, prevWord;
    final bars = <({String label, double value, bool current})>[];

    if (p == 0) {
      start = Periods.startOfWeek(now);
      end = start.add(const Duration(days: 7));
      prevStart = start.subtract(const Duration(days: 7));
      periodLabel = '${DateFormat('d MMM').format(start)} to ${DateFormat('d MMM').format(end.subtract(const Duration(days: 1)))}';
      prevWord = 'last week';
      for (var i = 0; i < 7; i++) {
        final d = start.add(Duration(days: i));
        bars.add((
          label: DateFormat('E').format(d).substring(0, 1),
          value: sumSpend(between(all, d, d.add(const Duration(days: 1)))),
          current: Periods.startOfDay(now) == d
        ));
      }
    } else if (p == 1) {
      start = Periods.startOfMonth(now);
      end = DateTime(now.year, now.month + 1);
      prevStart = DateTime(now.year, now.month - 1);
      periodLabel = DateFormat('MMMM yyyy').format(start);
      prevWord = DateFormat('MMMM').format(prevStart);
      for (var i = 5; i >= 0; i--) {
        final m = DateTime(now.year, now.month - i);
        bars.add((label: DateFormat('MMM').format(m), value: sumSpend(between(all, m, DateTime(m.year, m.month + 1))), current: i == 0));
      }
    } else {
      start = DateTime(now.year);
      end = DateTime(now.year + 1);
      prevStart = DateTime(now.year - 1);
      periodLabel = '${now.year} so far';
      prevWord = '${now.year - 1}';
      for (var i = 3; i >= 0; i--) {
        final y = now.year - i;
        bars.add((label: '$y', value: sumSpend(between(all, DateTime(y), DateTime(y + 1))), current: i == 0));
      }
    }

    final cur = between(all, start, end).toList();
    final total = sumSpend(cur);
    final prev = sumSpend(between(all, prevStart, start));
    String delta = '';
    if (prev > 0) {
      final pct = ((total - prev) / prev * 100).round();
      delta = pct >= 0 ? '$pct% more than $prevWord' : '${-pct}% less than $prevWord';
    }

    final cats = <String, double>{};
    final methods = <Method, double>{};
    for (final t in cur.where((t) => t.isSpend)) {
      cats[t.category] = (cats[t.category] ?? 0) + t.amount;
      methods[t.method] = (methods[t.method] ?? 0) + t.amount;
    }
    final catList = cats.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final methodList = methods.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final moneyIn = cur.where((t) => t.type == TxnType.received).fold(0.0, (a, t) => a + t.amount);
    final transfers = cur.where((t) => t.type == TxnType.transfer && t.direction == Direction.out).fold(0.0, (a, t) => a + t.amount);
    final cardBills = cur.where((t) => t.type == TxnType.cardBill && t.direction == Direction.out).fold(0.0, (a, t) => a + t.amount);
    final maxBar = bars.fold(1.0, (a, b) => b.value > a ? b.value : a);

    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
      const Text('Reports', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Segments(items: const ['Week', 'Month', 'Year'], selected: p, onTap: (i) => setState(() => p = i)),
      const SizedBox(height: 16),
      Card2(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(periodLabel, style: const TextStyle(fontSize: 13, color: C.muted)),
          Text(rupees(total), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
          if (delta.isNotEmpty) Text(delta, style: const TextStyle(fontSize: 13, color: C.orangeText)),
          const SizedBox(height: 12),
          SizedBox(
            height: 150,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final b in bars)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Container(
                        height: (b.value / maxBar * 110).clamp(2, 110).toDouble(),
                        decoration: BoxDecoration(
                          color: b.current ? C.teal : C.tealBar,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(2)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(b.label, style: const TextStyle(fontSize: 11, color: C.muted)),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      _Breakdown('By category', [for (final e in catList) (e.key, e.value)]),
      const SizedBox(height: 16),
      _Breakdown('By payment method', [for (final e in methodList) (e.key.label, e.value)]),
      const SizedBox(height: 16),
      Card2(
        child: Column(children: [
          _row('Money in', moneyIn),
          _row('Sent to family and own accounts', transfers),
          _row('Credit card bills paid', cardBills),
          const SizedBox(height: 6),
          const Text('None of these are counted as spending.', style: TextStyle(fontSize: 12, color: C.muted)),
        ]),
      ),
    ]);
  }

  Widget _row(String k, double v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(fontSize: 13))),
          Text(rupees(v), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
      );
}

class _Breakdown extends StatelessWidget {
  final String title;
  final List<(String, double)> rows;
  const _Breakdown(this.title, this.rows);
  @override
  Widget build(BuildContext context) {
    final max = rows.isEmpty ? 1.0 : rows.first.$2;
    return Card2(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        if (rows.isEmpty) const Text('Nothing yet.', style: TextStyle(color: C.muted)),
        for (final r in rows) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Row(children: [
              Expanded(child: Text(r.$1, style: const TextStyle(fontSize: 13))),
              Text(rupees(r.$2), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
          ),
          Bar(r.$2 / max, height: 6, color: r.$1 == 'Uncategorized' ? C.orange : C.teal),
        ],
      ]),
    );
  }
}
