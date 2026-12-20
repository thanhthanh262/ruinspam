import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../models/phone.dart';
import 'common.dart';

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
    final rows = <Object>[
      for (final (day, entries) in groupByDay(state.log)) ...[day, ...entries],
    ];
    return RefreshIndicator(
      onRefresh: state.resume,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: rows.length + 1,
        itemBuilder: (_, i) {
          if (i == rows.length) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: TextButton(
                onPressed: () => _clear(context),
                child: Text(l.logClear),
              ),
            );
          }
          final row = rows[i];
          if (row is DateTime) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Semantics(
                header: true,
                child: Text(
                  days.format(row),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            );
          }
          final e = row as BlockEntry;
          return ListTile(
            title: Text(formatPhone(e.number)),
            subtitle: Text(
              l.logRule(hours.format(e.time), formatPhone(e.pattern)),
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
          );
        },
      ),
    );
  }
}
