import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../models/phone.dart';
import 'common.dart';
import 'report_screen.dart';
import 'theme.dart';

/// Gom nhật ký (đã sắp mới nhất trước) theo ngày.
List<(DateTime, List<BlockEntry>)> groupByDay(Iterable<BlockEntry> log) {
  final out = <(DateTime, List<BlockEntry>)>[];
  for (final e in log) {
    final day = DateUtils.dateOnly(e.time);
    if (out.isEmpty || out.last.$1 != day) out.add((day, []));
    out.last.$2.add(e);
  }
  return out;
}

/// Số cuộc gọi bị chặn mỗi ngày trong [count] ngày gần nhất, cũ nhất trước.
List<(DateTime, int)> lastDays(
  Iterable<BlockEntry> log,
  DateTime now, {
  int count = 7,
}) {
  final byDay = <DateTime, int>{};
  for (final e in log) {
    byDay.update(DateUtils.dateOnly(e.time), (n) => n + 1, ifAbsent: () => 1);
  }
  return [
    for (var i = count - 1; i >= 0; i--)
      if (DateTime(now.year, now.month, now.day - i) case final d)
        (d, byDay[d] ?? 0),
  ];
}

class LogTab extends StatelessWidget {
  const LogTab({super.key, required this.state});
  final AppState state;

  Future<void> _clear(BuildContext context) async {
    final l = context.l;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.logClearConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (ok ?? false) await state.clearLog();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final days = DateFormat.yMMMEd(locale);
    final hours = DateFormat.Hm(locale);
    if (state.log.isEmpty) {
      return RefreshIndicator(
        onRefresh: state.resume,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              child: EmptyState(
                icon: Icons.history,
                title: l.logEmptyTitle,
                body: l.logEmptyBody,
              ),
            ),
          ],
        ),
      );
    }
    final groups = groupByDay(state.log);
    return RefreshIndicator(
      onRefresh: state.resume,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: pagePadding(context),
        itemCount: groups.length + 1,
        itemBuilder: (_, i) {
          if (i == groups.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: TextButton(
                onPressed: () => _clear(context),
                child: Text(l.logClear),
              ),
            );
          }
          final (day, entries) = groups[i];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(days.format(day)),
              TileGroup([
                for (final e in entries)
                  ListTile(
                    leading: const IconBadge(Icons.phone_disabled),
                    title: Text(formatPhone(e.number)),
                    subtitle: Text(
                      l.logRule(hours.format(e.time), formatPhone(e.pattern)),
                    ),
                    onTap: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ReportScreen(
                          state: state,
                          number: e.number,
                          fromLog: true,
                        ),
                      ),
                    ),
                    trailing: state.whitelist.contains(e.number)
                        ? null
                        : IconButton(
                            tooltip: l.allowNumber,
                            icon: const Icon(Icons.check_circle_outline),
                            onPressed: () async {
                              await state.allow(e.number);
                              if (context.mounted) {
                                context.toast(l.allowed(formatPhone(e.number)));
                              }
                            },
                          ),
                  ),
              ]),
            ],
          );
        },
      ),
    );
  }
}
