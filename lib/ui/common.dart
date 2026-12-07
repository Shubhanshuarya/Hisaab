import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';

class C {
  static const bg = Color(0xFFF6F5F1);
  static const ink = Color(0xFF17181A);
  static const muted = Color(0xFF5B5E63);
  static const line = Color(0xFFEEEDE8);
  static const teal = Color(0xFF0F5F58);
  static const tealSoft = Color(0xFFDCEFEC);
  static const tealBar = Color(0xFFB9DDD7);
  static const orange = Color(0xFFC2410C);
  static const orangeText = Color(0xFF9A3412);
  static const orangeSoft = Color(0xFFFBE7DC);
  static const grey = Color(0xFFE4E3DE);
}

ThemeData appTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.teal, primary: C.teal, surface: C.bg),
    scaffoldBackgroundColor: C.bg,
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(backgroundColor: C.bg, foregroundColor: C.ink, elevation: 0, scrolledUnderElevation: 0),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: C.tealSoft),
  );
}

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inr2 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

String rupees(double v, {bool paise = false}) {
  if (paise && v != v.roundToDouble()) return _inr2.format(v);
  return _inr.format(v.round());
}

String whenLabel(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(t.year, t.month, t.day);
  final time = DateFormat('h:mm a').format(t);
  if (d == today) return 'Today $time';
  if (d == today.subtract(const Duration(days: 1))) return 'Yesterday $time';
  if (t.year == now.year) return '${DateFormat('d MMM').format(t)}, $time';
  return DateFormat('d MMM yyyy').format(t);
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'[\s·@._-]+')).where((p) => p.isNotEmpty && RegExp(r'[A-Za-z]').hasMatch(p[0])).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts[0][0].toUpperCase();
  return (parts[0][0] + parts[1][0]).toUpperCase();
}

class Card2 extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  const Card2({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
        child: child,
      );
}

class Avatar extends StatelessWidget {
  final String text;
  final bool highlight;
  final bool unknown;
  final bool round;
  const Avatar(this.text, {super.key, this.highlight = false, this.unknown = false, this.round = false});
  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: unknown ? C.orangeSoft : (highlight ? C.tealSoft : C.grey),
          borderRadius: BorderRadius.circular(round ? 19 : 10),
        ),
        child: Text(unknown ? '?' : text,
            style: TextStyle(
                fontWeight: FontWeight.w700, fontSize: 13, color: unknown ? C.orangeText : (highlight ? C.teal : C.ink))),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
          ?trailing,
        ]),
      );
}

class Bar extends StatelessWidget {
  final double fraction;
  final Color color;
  final double height;
  const Bar(this.fraction, {super.key, this.color = C.teal, this.height = 8});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: LinearProgressIndicator(
          value: fraction.clamp(0, 1).toDouble(),
          minHeight: height,
          backgroundColor: C.line,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      );
}

/// Segmented control styled like the mockup.
class Segments extends StatelessWidget {
  final List<String> items;
  final int selected;
  final ValueChanged<int> onTap;
  const Segments({super.key, required this.items, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xFFE9E8E3), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onTap(i),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: i == selected ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(9)),
                  child: Text(items[i],
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: i == selected ? FontWeight.w600 : FontWeight.w500,
                          color: i == selected ? C.ink : C.muted)),
                ),
              ),
            ),
        ]),
      );
}

/// One transaction row.
class TxnTile extends StatelessWidget {
  final Txn t;
  final VoidCallback? onTap;
  const TxnTile(this.t, {super.key, this.onTap});
  @override
  Widget build(BuildContext context) {
    final unknown = t.category == 'Uncategorized';
    final inflow = t.direction == Direction.inflow;
    final sub = unknown ? 'Unnamed · tap to tag' : '${t.category} · ${whenLabel(t.time)}';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Avatar(initials(t.payeeName), highlight: t.isSpend && !unknown, unknown: unknown),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.payeeName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: unknown ? C.orangeText : C.muted)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${inflow ? '+' : ''}${rupees(t.amount, paise: true)}',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: inflow ? C.teal : C.ink)),
            if (!t.isSpend) Text(t.type.label, style: const TextStyle(fontSize: 11, color: C.muted)),
          ]),
        ]),
      ),
    );
  }
}

/// Time ranges used everywhere.
class Periods {
  static DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime startOfWeek(DateTime d) => startOfDay(d).subtract(Duration(days: d.weekday - 1));
  static DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month);
  static DateTime startOfYear(DateTime d) => DateTime(d.year);
}

double sumSpend(Iterable<Txn> ts) => ts.fold(0.0, (a, t) => a + t.spendValue);

Iterable<Txn> between(Iterable<Txn> ts, DateTime from, DateTime to) =>
    ts.where((t) => !t.time.isBefore(from) && t.time.isBefore(to));
