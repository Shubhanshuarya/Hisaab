import 'package:material_ui/material_ui.dart';

import 'data/repo.dart';
import 'ui/common.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Repo.i.init();
  runApp(const HisaabApp());
}

class HisaabApp extends StatelessWidget {
  const HisaabApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Hisaab',
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        home: const Shell(),
      );
}
