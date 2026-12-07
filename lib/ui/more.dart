import 'package:material_ui/material_ui.dart';

import '../core/categories.dart';
import '../core/models.dart';
import '../data/repo.dart';
import '../data/sms_source.dart';
import 'common.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final r = Repo.i;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
      const Text('More', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Card2(
        padding: EdgeInsets.zero,
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.credit_card),
            title: const Text('Accounts and cards'),
            subtitle: Text('${r.accounts.length} found in your messages'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountsPage())),
          ),
          ListTile(
            leading: const Icon(Icons.add_card),
            title: const Text('Add a cash spend'),
            onTap: () => showCashSheet(context),
          ),
          ListTile(
            leading: const Icon(Icons.sms_outlined),
            title: const Text('Data sources'),
            subtitle: const Text('SMS, Gmail, re-scan old messages'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SourcesPage())),
          ),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: const Text("Messages I couldn't read"),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UnreadPage())),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      const Card2(
        color: C.tealSoft,
        child: Text(
          'Everything stays on this phone. Hisaab has no account and no server, and the app does not even have internet permission.',
          style: TextStyle(fontSize: 13),
        ),
      ),
      const SizedBox(height: 16),
      TextButton(
        style: TextButton.styleFrom(foregroundColor: C.orangeText),
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Delete all data?'),
              content: const Text('This removes every transaction, payee name and account label from this phone. Your SMS are not touched.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
              ],
            ),
          );
          if (ok == true) await r.wipeAll();
        },
        child: const Text('Delete all data'),
      ),
    ]);
  }
}

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Accounts and cards')),
        body: ListenableBuilder(
          listenable: Repo.i,
          builder: (context, _) {
            final r = Repo.i;
            final now = DateTime.now();
            final month = between(r.all, Periods.startOfMonth(now), now.add(const Duration(days: 1))).toList();
            final accts = r.accounts.values.toList()..sort((a, b) => a.kind.compareTo(b.kind));
            return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
              const Text('Tap one to give it a name you recognise.', style: TextStyle(color: C.muted)),
              const SizedBox(height: 12),
              for (final a in accts) ...[
                _AccountCard(
                  a: a,
                  spent: month.where((t) => t.account == a.last4 && t.isSpend).fold(0.0, (s, t) => s + t.amount),
                  billPaid: month.where((t) => t.account == a.last4 && t.type == TxnType.cardBill).fold(0.0, (s, t) => s + t.amount),
                  count: month.where((t) => t.account == a.last4).length,
                ),
                const SizedBox(height: 12),
              ],
              const Card2(
                color: C.tealSoft,
                child: Text(
                    'Credit card bills are never counted twice. A card purchase counts on the day you buy, and paying the bill later shows here only.',
                    style: TextStyle(fontSize: 13)),
              ),
            ]);
          },
        ),
      );
}

class _AccountCard extends StatelessWidget {
  final Account a;
  final double spent;
  final double billPaid;
  final int count;
  const _AccountCard({required this.a, required this.spent, required this.billPaid, required this.count});
  @override
  Widget build(BuildContext context) {
    final card = a.kind == 'card';
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        final c = TextEditingController(text: a.label);
        final name = await showDialog<String>(
          context: context,
          builder: (d) => AlertDialog(
            title: Text('Name XX${a.last4}'),
            content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'e.g. HDFC salary account')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save')),
            ],
          ),
        );
        if (name != null && name.isNotEmpty) await Repo.i.renameAccount(a.last4, name);
      },
      child: Card2(
        color: card ? C.ink : Colors.white,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(a.label,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: card ? C.bg : C.ink))),
            Text(card ? 'CARD · XX${a.last4}' : 'BANK · XX${a.last4}',
                style: TextStyle(fontSize: 12, color: card ? const Color(0xFFC9CBCF) : C.muted)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _kv('Spent this month', rupees(spent), card)),
            Expanded(child: _kv(card ? 'Bill paid this month' : 'Transactions', card ? rupees(billPaid) : '$count', card)),
          ]),
        ]),
      ),
    );
  }

  Widget _kv(String k, String v, bool dark) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: TextStyle(fontSize: 12, color: dark ? const Color(0xFFC9CBCF) : C.muted)),
        Text(v, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: dark ? C.bg : C.ink)),
      ]);
}

class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Data sources')),
        body: ListenableBuilder(
          listenable: Repo.i,
          builder: (context, _) {
            final r = Repo.i;
            return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
              Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('SMS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  const Text('New bank and UPI messages are read each time you open the app or pull down on Home. Works without internet.',
                      style: TextStyle(fontSize: 13, color: C.muted)),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: r.importing
                        ? null
                        : () async {
                            if (!await SmsSource.ensurePermission()) return;
                            final res = await r.syncSms(full: true);
                            if (res != null && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                  content: Text('Checked ${res.scanned} messages, added ${res.added} new transactions.')));
                            }
                          },
                    child: Text(r.importing ? 'Reading…' : 'Re-scan all old SMS'),
                  ),
                  if (r.lastError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(r.lastError!, style: const TextStyle(color: C.orangeText, fontSize: 12)),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              const Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Gmail', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  SizedBox(height: 6),
                  Text(
                      'Coming in the next version. It will read only bank and card emails, read-only, straight from your phone to Google.',
                      style: TextStyle(fontSize: 13, color: C.muted)),
                ]),
              ),
              const SizedBox(height: 12),
              const Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Duplicates', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  SizedBox(height: 6),
                  Text(
                      "The same payment is counted once, matched by reference number, or by amount and account within 10 minutes. Money moving between your own accounts is marked as a self transfer.",
                      style: TextStyle(fontSize: 13, color: C.muted)),
                ]),
              ),
            ]);
          },
        ),
      );
}

class UnreadPage extends StatelessWidget {
  const UnreadPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text("Couldn't read")),
        body: FutureBuilder(
          future: Repo.i.unreadMessages(),
          builder: (context, snap) {
            final rows = snap.data ?? [];
            if (rows.isEmpty) {
              return const Center(child: Text('Nothing here. Every money message was understood.', style: TextStyle(color: C.muted)));
            }
            return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
              const Text('These look like money messages but their format is new to the app. They are kept so a later version can read them.',
                  style: TextStyle(color: C.muted)),
              const SizedBox(height: 12),
              for (final m in rows) ...[
                Card2(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${m['sender'] ?? ''} · ${whenLabel(DateTime.fromMillisecondsSinceEpoch(m['ts'] as int))}',
                        style: const TextStyle(fontSize: 12, color: C.muted)),
                    const SizedBox(height: 4),
                    SelectableText(m['body'] as String, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
                  ]),
                ),
                const SizedBox(height: 8),
              ],
            ]);
          },
        ),
      );
}

Future<void> showCashSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.bg,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: const _CashSheet(),
      ),
    );

class _CashSheet extends StatefulWidget {
  const _CashSheet();
  @override
  State<_CashSheet> createState() => _CashSheetState();
}

class _CashSheetState extends State<_CashSheet> {
  final amount = TextEditingController();
  final what = TextEditingController();
  String category = 'Food';

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('Add a cash spend', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount (₹)', filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: what,
              decoration: const InputDecoration(labelText: 'What for, or to whom', filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in categories.where((c) => c != uncategorized))
                ChoiceChip(label: Text(c), selected: c == category, onSelected: (_) => setState(() => category = c)),
            ]),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () async {
                  final v = double.tryParse(amount.text.replaceAll(',', ''));
                  if (v == null || v <= 0) return;
                  await Repo.i.addCash(amount: v, what: what.text.trim().isEmpty ? 'Cash' : what.text.trim(), category: category);
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Add'),
              ),
            ),
          ]),
        ),
      );
}
