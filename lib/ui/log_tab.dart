import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../models/phone.dart';
import '../services/store.dart';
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

/// Hỏi lại rồi xoá mọi số đã ghi.
Future<void> confirmClearLog(
  BuildContext context,
  AppState state, {
  required String question,
}) async {
  final l = context.l;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(question),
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

class LogTab extends StatefulWidget {
  const LogTab({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  @override
  State<LogTab> createState() => _LogTabState();
}

class _LogTabState extends State<LogTab> {
  bool _all = false;
  AppState get state => widget.state;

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
            padding: pagePadding(context).copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  Headline(l.tabLog, l.headLogHint),
                  Segments(
                    [l.logBlocked, l.logAll],
                    selected: _all ? 1 : 0,
                    onSelected: (i) => setState(() => _all = i == 1),
                  ),
                ],
              ),
            ),
          ),
          if (groups.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: 'mobile',
                title: _all ? l.recentEmptyTitle : l.logEmptyTitle,
                body: _all ? l.recentEmptyBody : l.logEmptyBody,
              ),
            )
          else
            SliverPadding(
              padding: pagePadding(context).copyWith(top: 0),
              sliver: SliverList.builder(
                itemCount: groups.length + 1,
                itemBuilder: (_, i) {
                  if (i == groups.length) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: TextButton(
                        onPressed: () => confirmClearLog(
                          context,
                          state,
                          question: l.logClearConfirm,
                        ),
                        child: Text(l.logClear),
                      ),
                    );
                  }
                  final (day, rows) = groups[i];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionTitle(_dayTitle(day, days)),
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

  String _dayTitle(DateTime day, DateFormat days) {
    final l = context.l;
    final ago = DateUtils.dateOnly(DateTime.now()).difference(day).inDays;
    return switch (ago) {
      0 => l.today,
      1 => l.yesterday,
      _ => days.format(day),
    };
  }

  void _open(String number) => openReport(
    context,
    state,
    store: widget.store,
    number: number,
    fromLog: true,
  );

  Widget _blocked(BlockEntry e, DateFormat hours) {
    final l = context.l;
    final c = state.callerOf(e.number);
    return ListTile(
      leading: const IconBadge(Icons.block),
      title: Text(callerTitle(l, c, e.number)),
      subtitle: Text(
        [
          if (c != null) callerSubtitle(l, c),
          l.logRule(hours.format(e.time), formatPhone(e.pattern)),
        ].join('\n'),
      ),
      onTap: () => _open(e.number),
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
      leading: IconBadge(ring ? Icons.call_received : Icons.block),
      title: Text(known ? callerTitle(l, c, number) : l.seenNoNumber),
      subtitle: Text(
        [
          if (c != null) callerSubtitle(l, c),
          '${hours.format(e.time)} · ${ring ? l.logUnblocked : l.logWasBlocked}',
        ].join('\n'),
      ),
      trailing: known ? const Icon(Icons.edit_outlined) : null,
      onTap: known ? () => _open(number) : null,
    );
  }
}
