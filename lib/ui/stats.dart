import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
import '../models/phone.dart';
import 'common.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late final _weeks = widget.state.db.weekly(DateTime.now());
  late final _top = widget.state.db.topRules();

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme;
    final date = DateFormat.Md(Localizations.localeOf(context).toLanguageTag());
    return Scaffold(
      appBar: AppBar(title: Text(l.stats)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.statsWeekly, style: t.titleMedium),
          const SizedBox(height: 8),
          FutureBuilder(
            future: _weeks,
            builder: (_, s) => _Bars([
              for (final (d, n) in s.data ?? const <(DateTime, int)>[])
                (l.statsWeek(date.format(d)), n),
            ]),
          ),
          const SizedBox(height: 24),
          Text(l.statsTop, style: t.titleMedium),
          const SizedBox(height: 8),
          FutureBuilder(
            future: _top,
            builder: (_, s) => _Bars([
              for (final (p, n) in s.data ?? const <(String, int)>[])
                (formatPhone(p), n),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Thanh ngang có nhãn và con số, đọc được bằng TalkBack.
class _Bars extends StatelessWidget {
  const _Bars(this.rows);
  final List<(String, int)> rows;

  @override
  Widget build(BuildContext context) {
    final max = rows.fold(0, (m, r) => r.$2 > m ? r.$2 : m);
    if (max == 0) return Text(context.l.statsEmpty);
    return Column(
      children: [
        for (final (label, n) in rows)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(label)),
                      Text('$n'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ExcludeSemantics(
                    child: LinearProgressIndicator(value: n / max),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
