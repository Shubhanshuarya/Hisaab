import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';
import '../data/sms_source.dart';
import 'common.dart';
import 'home.dart';
import 'more.dart';
import 'payees.dart';
import 'people.dart';
import 'reports.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int tab = 0;
  bool? hasSms;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && hasSms == true) Repo.i.syncSms();
  }

  Future<void> _check() async {
    final ok = await SmsSource.hasPermission();
    setState(() => hasSms = ok);
    if (ok) Repo.i.syncSms();
  }

  @override
  Widget build(BuildContext context) {
    if (hasSms == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (hasSms == false && Repo.i.all.isEmpty) return _Welcome(onDone: _check);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Repo.i,
          builder: (context, _) => IndexedStack(index: tab, children: [
            HomeScreen(onSeePayees: () => setState(() => tab = 1)),
            const PayeesScreen(),
            const ReportsScreen(),
            const PeopleScreen(),
            const MoreScreen(),
          ]),
        ),
      ),
      floatingActionButton: tab == 0
          ? FloatingActionButton(
              tooltip: 'Add a cash spend',
              backgroundColor: C.teal,
              foregroundColor: Colors.white,
              onPressed: () => showCashSheet(context),
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: 'Payees'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Reports'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'People'),
          NavigationDestination(icon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  final VoidCallback onDone;
  const _Welcome({required this.onDone});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Spacer(),
              const Text('Hisaab', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: C.teal)),
              const SizedBox(height: 8),
              const Text('Every rupee you spend, tracked from your bank SMS. On your phone only.',
                  style: TextStyle(fontSize: 18, height: 1.35)),
              const SizedBox(height: 24),
              for (final s in const [
                'Reads only bank, card and UPI messages',
                'No account, no server, no internet permission',
                'Name a payee once and every payment follows',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    const Icon(Icons.check_circle, color: C.teal, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s, style: const TextStyle(fontSize: 15))),
                  ]),
                ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () async {
                    await SmsSource.ensurePermission();
                    onDone();
                  },
                  child: const Text('Allow SMS access and import'),
                ),
              ),
              const SizedBox(height: 8),
              const Text('Your old messages are scanned once, then new ones each time you open the app.',
                  style: TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
        ),
      );
}
