import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/categories.dart';
import '../core/models.dart';
import '../data/repo.dart';
import 'common.dart';
import 'home.dart';
import 'tag_sheet.dart';

class _Group {
  final String title;
  final String key;
  final List<Txn> txns = [];
  double total = 0;
  _Group(this.title, this.key);
}

class PayeesScreen extends StatefulWidget {
  const PayeesScreen({super.key});
  @override
  State<PayeesScreen> createState() => _PayeesScreenState();
}

class _PayeesScreenState extends State<PayeesScreen> {
  int view = 0; // 0 payee, 1 category
  DateTime month = Periods.startOfMonth(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final r = Repo.i;
    final end = DateTime(month.year, month.month + 1);
    final spends = between(r.all, month, end).where((t) => t.isSpend).toList();
    final total = sumSpend(between(r.all, month, end));
    final groups = <String, _Group>{};
    for (final t in spends) {
      final k = view == 0 ? t.payeeKey : t.category;
      final g = groups.putIfAbsent(k, () => _Group(view == 0 ? t.payeeName : t.category, k));
      g.txns.add(t);
      g.total += t.amount;
    }
    final list = groups.values.toList()..sort((a, b) => b.total.compareTo(a.total));
    final unknown = spends.where((t) => t.category == uncategorized).toList();
    final unknownPayees = unknown.map((t) => t.payeeKey).toSet().length;

    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
      Row(children: [
        IconButton(
            onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)),
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Previous month'),
        Expanded(
          child: Column(children: [
            Text(DateFormat('MMMM yyyy').format(month), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(rupees(total), style: const TextStyle(color: C.muted)),
          ]),
        ),
        IconButton(
            onPressed: month.isBefore(Periods.startOfMonth(DateTime.now()))
                ? () => setState(() => month = DateTime(month.year, month.month + 1))
                : null,
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Next month'),
      ]),
      const SizedBox(height: 12),
      Segments(items: const ['By payee', 'By category'], selected: view, onTap: (i) => setState(() => view = i)),
      const SizedBox(height: 16),
      if (unknown.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => showTagSheet(context, unknown.first),
            child: Card2(
              color: C.orangeSoft,
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Uncategorized · ${rupees(sumSpend(unknown))}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text('$unknownPayees payee${unknownPayees == 1 ? '' : 's'} with no name or a generic UPI ID. Tag them once and future payments follow.',
                        style: const TextStyle(fontSize: 12, color: C.orangeText)),
                  ]),
                ),
                const SizedBox(width: 8),
                const Text('Tag', style: TextStyle(fontWeight: FontWeight.w600, color: C.orangeText)),
              ]),
            ),
          ),
        ),
      if (list.isEmpty)
        const Card2(child: Text('No spending this month.', style: TextStyle(color: C.muted)))
      else
        Card2(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            for (final g in list)
              InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _GroupPage(g.title, g.txns))),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Avatar(initials(g.title), highlight: g.key != uncategorized, unknown: g.title == uncategorized),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(g.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                        Text(
                            view == 0
                                ? '${g.txns.first.category} · ${g.txns.length} payment${g.txns.length == 1 ? '' : 's'} · avg ${rupees(g.total / g.txns.length)}'
                                : '${g.txns.map((t) => t.payeeKey).toSet().length} payees · ${g.txns.length} payments',
                            style: const TextStyle(fontSize: 12, color: C.muted)),
                      ]),
                    ),
                    Text(rupees(g.total), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
          ]),
        ),
    ]);
  }
}

class _GroupPage extends StatelessWidget {
  final String title;
  final List<Txn> txns;
  const _GroupPage(this.title, this.txns);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListenableBuilder(
          listenable: Repo.i,
          builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
            Text('${txns.length} payments · ${rupees(txns.fold(0.0, (a, t) => a + t.amount))}',
                style: const TextStyle(color: C.muted)),
            const SizedBox(height: 12),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(children: [for (final t in txns) TxnTile(t, onTap: () => showTxnSheet(context, t))]),
            ),
          ]),
        ),
      );
}
