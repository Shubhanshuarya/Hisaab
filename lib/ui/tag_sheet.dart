import 'package:material_ui/material_ui.dart';

import '../core/categories.dart';
import '../core/models.dart';
import '../data/repo.dart';
import 'common.dart';

/// Name a payee once; every past and future payment to them follows.
Future<void> showTagSheet(BuildContext context, Txn t) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.bg,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: _TagSheet(t),
      ),
    );

class _TagSheet extends StatefulWidget {
  final Txn t;
  const _TagSheet(this.t);
  @override
  State<_TagSheet> createState() => _TagSheetState();
}

class _TagSheetState extends State<_TagSheet> {
  late final TextEditingController name;
  late String category;
  late bool person;
  late bool counts;

  @override
  void initState() {
    super.initState();
    final rule = Repo.i.rules[widget.t.payeeKey];
    name = TextEditingController(text: rule?.name ?? (widget.t.category == uncategorized ? '' : widget.t.payeeName));
    category = rule?.category ?? widget.t.category;
    if (!categories.contains(category)) category = uncategorized;
    person = rule?.isPerson ?? false;
    counts = rule?.countsAsSpend ?? true;
  }

  @override
  Widget build(BuildContext context) {
    final same = Repo.i.all.where((x) => x.payeeKey == widget.t.payeeKey).toList();
    final total = same.fold(0.0, (a, x) => a + x.amount);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          const Text('Tag this payee', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(widget.t.payeeKey, style: const TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 16),
          TextField(
            controller: name,
            decoration: const InputDecoration(
              labelText: 'Name',
              hintText: 'e.g. Canteen · Ramesh',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Category', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in categories)
              ChoiceChip(
                label: Text(c),
                selected: c == category,
                onSelected: (_) => setState(() {
                  category = c;
                  if (c == 'Family' || c == 'Friends') {
                    person = true;
                    counts = false;
                  }
                }),
              ),
          ]),
          const SizedBox(height: 12),
          Card2(
            padding: EdgeInsets.zero,
            child: Column(children: [
              SwitchListTile(
                value: person,
                onChanged: (v) => setState(() => person = v),
                title: const Text('This is a person'),
                subtitle: const Text('Shows them on the People tab with money sent and received'),
              ),
              SwitchListTile(
                value: counts,
                onChanged: (v) => setState(() => counts = v),
                title: const Text('Count as spending'),
                subtitle: const Text('Turn off for money to family or your own accounts'),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Text('Applies to ${same.length} payment${same.length == 1 ? '' : 's'} so far (${rupees(total)}) and every future one.',
              style: const TextStyle(fontSize: 12, color: C.muted)),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: () async {
                final n = name.text.trim().isEmpty ? widget.t.payeeName : name.text.trim();
                await Repo.i.saveRule(PayeeRule(
                  key: widget.t.payeeKey,
                  name: n,
                  category: category,
                  isPerson: person,
                  countsAsSpend: counts,
                ));
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ),
        ]),
      ),
    );
  }
}
