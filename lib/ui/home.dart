import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../data/repo.dart';
import 'common.dart';
import 'tag_sheet.dart';

class HomeScreen extends StatelessWidget {
  final VoidCallback onSeePayees;
  const HomeScreen({super.key, required this.onSeePayees});

  @override
  Widget build(BuildContext context) {
    final r = Repo.i;
    final now = DateTime.now();
    final mStart = Periods.startOfMonth(now);
    final month = between(r.all, mStart, now.add(const Duration(days: 1))).toList();
    final week = between(r.all, Periods.startOfWeek(now), now.add(const Duration(days: 1)));
    final today = between(r.all, Periods.startOfDay(now), now.add(const Duration(days: 1)));

    final small = month.where((t) => t.isSpend && t.amount < 100).toList();
    final smallTotal = sumSpend(small);
    final byPayee = <String, double>{};
    for (final t in small) {
      byPayee[t.payeeName] = (byPayee[t.payeeName] ?? 0) + t.amount;
    }
    final topSmall = byPayee.entries.isEmpty ? null : (byPayee.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first;

    final cats = <String, double>{};
    for (final t in month.where((t) => t.isSpend)) {
      cats[t.category] = (cats[t.category] ?? 0) + t.amount;
    }
    final topCats = cats.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxCat = topCats.isEmpty ? 1.0 : topCats.first.value;
    final recent = r.all.take(15).toList();

    return RefreshIndicator(
      onRefresh: () => r.syncSms(),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        Row(children: [
          Expanded(child: Text(DateFormat('MMMM yyyy').format(now), style: const TextStyle(fontSize: 14, color: C.muted))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: C.tealSoft, borderRadius: BorderRadius.circular(99)),
            child: Text(
              r.importing ? 'Reading SMS…' : (r.lastSync == null ? 'Not synced yet' : 'Synced ${whenLabel(r.lastSync!)}'),
              style: const TextStyle(fontSize: 12, color: C.teal),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        const Text('Spent this month', style: TextStyle(fontSize: 14, color: C.muted)),
        Text(rupees(sumSpend(month)), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
        Text('${rupees(sumSpend(week))} this week · ${rupees(sumSpend(today))} today',
            style: const TextStyle(fontSize: 14, color: C.muted)),
        const SizedBox(height: 16),
        if (small.isNotEmpty)
          Card2(
            color: C.ink,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('SMALL SPENDS', style: TextStyle(fontSize: 12, color: Color(0xFFC9CBCF), letterSpacing: 0.8)),
              const SizedBox(height: 4),
              Text('${small.length} payments under ₹100 added up to ${rupees(smallTotal)}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.bg)),
              if (topSmall != null)
                Text('Most of it went to ${topSmall.key} (${rupees(topSmall.value)}).',
                    style: const TextStyle(fontSize: 13, color: Color(0xFFC9CBCF))),
            ]),
          ),
        if (topCats.isNotEmpty) ...[
          const SizedBox(height: 16),
          Card2(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Top categories', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              for (final c in topCats.take(4)) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 6),
                  child: Row(children: [
                    Expanded(child: Text(c.key, style: const TextStyle(fontSize: 13))),
                    Text(rupees(c.value), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ]),
                ),
                Bar(c.value / maxCat, color: c.key == 'Uncategorized' ? C.orange : C.teal),
              ],
            ]),
          ),
        ],
        const SizedBox(height: 8),
        SectionTitle('Recent', trailing: TextButton(onPressed: onSeePayees, child: const Text('See by payee'))),
        if (recent.isEmpty)
          const Card2(child: Text('No transactions yet. Pull down to read your SMS, or add a cash spend from More.', style: TextStyle(color: C.muted)))
        else
          Card2(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              for (final t in recent) TxnTile(t, onTap: () => showTxnSheet(context, t)),
            ]),
          ),
      ]),
    );
  }
}

/// Bottom sheet with the transaction details and the original message.
void showTxnSheet(BuildContext context, Txn t) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.bg,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.payeeName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${rupees(t.amount, paise: true)} · ${t.type.label} · ${t.method.label} · ${Repo.i.accountLabel(t.account)}',
              style: const TextStyle(color: C.muted)),
          Text(DateFormat('d MMM yyyy, h:mm a').format(t.time), style: const TextStyle(color: C.muted)),
          if (t.body != null) ...[
            const SizedBox(height: 12),
            Card2(child: Text(t.body!, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.4))),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  showTagSheet(context, t);
                },
                child: const Text('Name or recategorise payee'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Delete',
              onPressed: () async {
                Navigator.pop(context);
                await Repo.i.deleteTxn(t.id);
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
        ]),
      ),
    ),
  );
}
