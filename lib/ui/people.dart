import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../data/repo.dart';
import 'common.dart';
import 'home.dart';
import 'tag_sheet.dart';

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final r = Repo.i;
    final people = r.rules.values.where((x) => x.isPerson).toList();
    final now = DateTime.now();
    final mStart = Periods.startOfMonth(now);
    final familyMonth = between(r.all, mStart, now.add(const Duration(days: 1)))
        .where((t) => t.direction == Direction.out && t.category == 'Family')
        .fold(0.0, (a, t) => a + t.amount);
    final receivedMonth = between(r.all, mStart, now.add(const Duration(days: 1)))
        .where((t) => t.type == TxnType.received)
        .fold(0.0, (a, t) => a + t.amount);

    final rows = <({PayeeRule p, double sent, double got, List<Txn> txns})>[];
    for (final p in people) {
      final txns = r.all.where((t) => t.payeeKey == p.key).toList();
      final sent = txns.where((t) => t.direction == Direction.out).fold(0.0, (a, t) => a + t.amount);
      final got = txns.where((t) => t.direction == Direction.inflow).fold(0.0, (a, t) => a + t.amount);
      rows.add((p: p, sent: sent, got: got, txns: txns));
    }
    rows.sort((a, b) => (b.sent + b.got).compareTo(a.sent + a.got));

    // Money in from someone you haven't tagged yet.
    final untagged = <String, Txn>{};
    for (final t in r.all.where((t) => t.type == TxnType.received && !r.rules.containsKey(t.payeeKey))) {
      untagged.putIfAbsent(t.payeeKey, () => t);
    }

    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
      const Text('People', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _tile('Received this month', rupees(receivedMonth), C.teal)),
        const SizedBox(width: 12),
        Expanded(child: _tile('Sent to family', rupees(familyMonth), C.ink, note: 'Not counted as spend')),
      ]),
      const SizedBox(height: 16),
      if (rows.isEmpty)
        const Card2(
          child: Text(
              'No people yet. Open any payment to a person, tap "Name or recategorise payee" and switch on "This is a person". Family members can be set to not count as spending.',
              style: TextStyle(color: C.muted)),
        )
      else
        Card2(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            for (final x in rows)
              InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _PersonPage(x.p, x.txns))),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Avatar(initials(x.p.name), round: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(x.p.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                        Text('${x.p.category} · sent ${rupees(x.sent)} · got ${rupees(x.got)}',
                            style: const TextStyle(fontSize: 12, color: C.muted)),
                      ]),
                    ),
                    Text(
                      x.sent >= x.got ? 'Net ${rupees(x.sent - x.got)} out' : 'Net ${rupees(x.got - x.sent)} in',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: x.sent >= x.got ? C.ink : C.teal),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      if (untagged.isNotEmpty) ...[
        const SectionTitle('Money received, not tagged yet'),
        Card2(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [for (final t in untagged.values.take(10)) TxnTile(t, onTap: () => showTagSheet(context, t))]),
        ),
      ],
    ]);
  }

  Widget _tile(String label, String value, Color color, {String? note}) => Card2(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 12, color: C.muted)),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
          if (note != null) Text(note, style: const TextStyle(fontSize: 11, color: C.muted)),
        ]),
      );
}

class _PersonPage extends StatelessWidget {
  final PayeeRule p;
  final List<Txn> txns;
  const _PersonPage(this.p, this.txns);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(p.name)),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
          Text(p.countsAsSpend ? 'Payments to ${p.name} count as spending.' : 'Payments to ${p.name} are not counted as spending.',
              style: const TextStyle(color: C.muted)),
          const SizedBox(height: 12),
          Card2(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [for (final t in txns) TxnTile(t, onTap: () => showTxnSheet(context, t))]),
          ),
        ]),
      );
}
