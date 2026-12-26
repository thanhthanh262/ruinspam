import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../services/store.dart';
import 'common.dart';
import 'log_tab.dart';
import 'lookup.dart';
import 'report_screen.dart';
import 'theme.dart';

/// Tab Nhật ký trên iPhone. iOS không cho app biết cuộc gọi nào đã tới hay đã
/// bị chặn, nên ở đây chỉ có các số người dùng tự chia sẻ từ app Điện thoại, và
/// cách xem phần còn lại trong app đó.
class SharedLogTab extends StatelessWidget {
  const SharedLogTab({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final time = DateFormat.Hm(locale).addPattern('·', ' ').add_MMMEd();
    final shared = state.recent.where((e) => e.number != null).toList();
    return ListView(
      padding: pagePadding(context),
      children: [
        Headline(l.tabLog, l.iosLogHint),
        const SizedBox(height: 8),
        if (shared.isNotEmpty) ...[
          SectionTitle(l.iosLogShared),
          TileGroup([for (final e in shared) _tile(context, e, time)]),
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: TextButton(
              onPressed: () => confirmClearLog(
                context,
                state,
                question: l.iosLogClearConfirm,
              ),
              child: Text(l.iosLogClear),
            ),
          ),
        ],
        SectionTitle(l.iosLogBlocked),
        Text(l.iosLogBlockedBody),
        SectionTitle(l.iosLogShare),
        NoteRow(Icons.looks_one_outlined, l.iosLogShareStep1),
        NoteRow(Icons.looks_two_outlined, l.iosLogShareStep2),
        NoteRow(Icons.looks_3_outlined, l.iosLogShareStep3),
      ],
    );
  }

  Widget _tile(BuildContext context, SeenEntry e, DateFormat time) {
    final l = context.l;
    final c = state.callerOf(e.number!);
    return ListTile(
      leading: const IconBadge(Icons.ios_share),
      title: Text(callerTitle(l, c, e.number!)),
      subtitle: Text(
        [if (c != null) callerSubtitle(l, c), time.format(e.time)].join('\n'),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openLookup(context, state, store: store, number: e.number!),
    );
  }
}
