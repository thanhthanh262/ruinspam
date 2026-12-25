import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../models/phone.dart';
import 'common.dart';
import 'log_tab.dart';
import 'theme.dart';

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
    final t = Theme.of(context);
    final date = DateFormat.Md(Localizations.localeOf(context).toLanguageTag());
    Widget card(Widget child) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
    return AppPage(
      title: l.stats,
      body: ListView(
        padding: pagePadding(context),
        children: [
          _WeekCard(widget.state.log),
          SectionTitle(l.statsWeekly),
          card(
            FutureBuilder(
              future: _weeks,
              builder: (_, s) {
                final weeks = s.data ?? const <(DateTime, int)>[];
                if (weeks.every((w) => w.$2 == 0)) return Text(l.statsEmpty);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ColumnChart([
                      for (final (d, n) in weeks) (date.format(d), n),
                    ]),
                    const SizedBox(height: 8),
                    Text(
                      l.statsWeekHint,
                      style: t.textTheme.bodySmall!.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SectionTitle(l.statsTop),
          card(
            FutureBuilder(
              future: _top,
              builder: (_, s) => _Bars([
                for (final (p, n) in s.data ?? const <(String, int)>[])
                  (formatPhone(p), n),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Số cuộc gọi bị chặn trong 7 ngày, tính cả hôm nay.
class _WeekCard extends StatelessWidget {
  const _WeekCard(this.log);
  final List<BlockEntry> log;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final weekday = DateFormat.E(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final days = lastDays(log, DateTime.now());
    final total = days.fold(0, (s, d) => s + d.$2);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            MergeSemantics(
              child: Row(
                children: [
                  const IconBadge(Icons.bar_chart),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(context.l.weekTitle, style: t.titleSmall),
                  ),
                  const SizedBox(width: 12),
                  Text('$total', style: t.titleLarge),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ColumnChart([for (final (d, n) in days) (weekday.format(d), n)]),
          ],
        ),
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
                    child: LinearProgressIndicator(
                      value: n / max,
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(5),
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
