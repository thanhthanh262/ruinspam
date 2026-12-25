import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../models/phone.dart';
import 'common.dart';
import 'report_screen.dart';
import 'theme.dart';

/// Gom nhật ký (đã sắp mới nhất trước) theo ngày.
List<(DateTime, List<T>)> groupByDay<T>(
  Iterable<T> log,
  DateTime Function(T) timeOf,
) {
  final out = <(DateTime, List<T>)>[];
  for (final e in log) {
    final day = DateUtils.dateOnly(timeOf(e));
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

/// Số cuộc mỗi quy tắc đã chặn trong 7 ngày gần nhất, theo [BlockEntry.pattern].
Map<String, int> blockedByRule(Iterable<BlockEntry> log, DateTime now) {
  final from = DateTime(now.year, now.month, now.day - 6);
  final out = <String, int>{};
  for (final e in log) {
    if (e.time.isBefore(from)) continue;
    out.update(e.pattern, (n) => n + 1, ifAbsent: () => 1);
  }
  return out;
}

class LogTab extends StatefulWidget {
  const LogTab({super.key, required this.state});
  final AppState state;

  @override
  State<LogTab> createState() => _LogTabState();
}

class _LogTabState extends State<LogTab> {
  bool _all = false;
  AppState get state => widget.state;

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
    // Chỉ dựng dòng của ngày đang hiện trên màn hình.
    List<(DateTime, List<Widget> Function())> build<T>(
      List<T> log,
      DateTime Function(T) timeOf,
      Widget Function(T, DateFormat) row,
    ) => [
      for (final (day, items) in groupByDay(log, timeOf))
        (day, () => [for (final e in items) row(e, hours)]),
    ];
    final groups = _all
        ? build(state.recent, (e) => e.time, _seen)
        : build(state.log, (e) => e.time, _blocked);
    return RefreshIndicator(
      onRefresh: state.resume,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            sliver: SliverToBoxAdapter(
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: false, label: _segment(l.logBlocked)),
                  ButtonSegment(value: true, label: _segment(l.logAll)),
                ],
                selected: {_all},
                onSelectionChanged: (s) => setState(() => _all = s.single),
              ),
            ),
          ),
          if (groups.isEmpty)
            SliverFillRemaining(
              child: EmptyState(
                icon: Icons.history,
                title: _all ? l.recentEmptyTitle : l.logEmptyTitle,
                body: _all ? l.recentEmptyBody : l.logEmptyBody,
              ),
            )
          else
            SliverPadding(
              padding: pagePadding(context),
              sliver: SliverList.builder(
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
                  final (day, rows) = groups[i];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionTitle(days.format(day)),
                      TileGroup(rows()),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  /// Chữ phóng to thì thu lại cho vừa nửa màn hình, không cắt mất dòng.
  Widget _segment(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, softWrap: false));

  Widget _blocked(BlockEntry e, DateFormat hours) {
    final l = context.l;
    final c = state.callerOf(e.number);
    return ListTile(
      leading: const IconBadge(Icons.phone_disabled),
      title: Text(callerTitle(l, c, e.number)),
      subtitle: Text(
        [
          if (c != null) callerSubtitle(l, c),
          l.logRule(hours.format(e.time), formatPhone(e.pattern)),
        ].join('\n'),
      ),
      onTap: () => openReport(context, state, number: e.number, fromLog: true),
      trailing: state.whitelist.contains(e.number)
          ? null
          : IconButton(
              tooltip: l.allowNumber,
              icon: const Icon(Icons.check_circle_outline),
              onPressed: () async {
                await state.allow(e.number);
                if (mounted) {
                  context.toast(l.allowed(formatPhone(e.number)));
                }
              },
            ),
    );
  }

  Widget _seen(SeenEntry e, DateFormat hours) {
    final l = context.l;
    final number = e.number;
    final known = number != null && number.isNotEmpty;
    final c = known ? state.callerOf(number) : null;
    final ring =
        e.pattern == null || e.pattern == 'off' || e.pattern == 'allow';
    return ListTile(
      leading: IconBadge(ring ? Icons.call_received : Icons.phone_disabled),
      title: Text(known ? callerTitle(l, c, number) : l.seenNoNumber),
      subtitle: Text(
        [
          if (c != null) callerSubtitle(l, c),
          '${hours.format(e.time)} · ${ring ? l.logUnblocked : l.logWasBlocked}',
        ].join('\n'),
      ),
      trailing: known ? const Icon(Icons.edit_outlined) : null,
      onTap: known
          ? () => openReport(context, state, number: number, fromLog: true)
          : null,
    );
  }
}
