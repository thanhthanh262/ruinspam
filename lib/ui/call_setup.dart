import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/call_plan.dart';
import '../models/phone.dart';
import '../services/call_directory.dart';
import 'common.dart';
import 'theme.dart';

/// Xin quyền chặn. Android có hộp thoại riêng; trên iPhone người dùng phải tự
/// bật trong Cài đặt nên cần một màn hướng dẫn.
Future<void> grantBlocking(BuildContext context, AppState state) async {
  final d = state.directory;
  if (d == null) return state.requestRole();
  await Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => CallSetupScreen(directory: d)),
  );
}

/// Lý do iPhone không chặn được một quy tắc, theo ngôn ngữ người dùng.
String gapText(BuildContext context, RuleGap gap) => switch (gap) {
  RuleGap.tooWide => context.l.iosTooWide,
  RuleGap.noRoom => context.l.iosNoRoom,
};

/// Các công tắc phải bật trong Cài đặt của iPhone, và bật tới đâu rồi.
class CallSetupScreen extends StatelessWidget {
  const CallSetupScreen({super.key, required this.directory});
  final CallDirectory directory;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      title: l.iosSetupTitle,
      body: ListenableBuilder(
        listenable: directory,
        builder: (_, _) {
          final d = directory;
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: pagePadding(context),
                  children: [
                    Text(l.iosSetupIntro),
                    SectionTitle(l.iosSetupSteps),
                    NoteRow(Icons.looks_one_outlined, l.iosSetupStep1),
                    NoteRow(Icons.looks_two_outlined, l.iosSetupStep2),
                    NoteRow(Icons.looks_3_outlined, l.iosSetupStep3),
                    SectionTitle(l.iosSetupSwitches),
                    TileGroup([
                      for (final (i, name) in d.needed.indexed)
                        _tile(context, name, l.iosBlockList(i + 1)),
                      _tile(context, CallDirectory.nameList, l.iosNameList),
                    ]),
                    if (d.loading) NoteRow(Icons.hourglass_empty, l.iosLoading),
                    if (d.plan.gaps.isNotEmpty) ...[
                      SectionTitle(l.iosGaps),
                      TileGroup([
                        for (final MapEntry(:key, :value)
                            in d.plan.gaps.entries)
                          ListTile(
                            leading: const IconBadge(Icons.warning_amber),
                            title: Text(formatPhone(key)),
                            subtitle: Text(gapText(context, value)),
                          ),
                      ]),
                    ],
                    SectionTitle(l.iosLimits),
                    NoteRow(Icons.info_outline, l.iosLimitContacts),
                    NoteRow(Icons.info_outline, l.iosLimitLog),
                  ],
                ),
              ),
              BottomActions([
                FilledButton(
                  onPressed: d.openSettings,
                  child: Text(l.iosOpenSettings),
                ),
              ]),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, String name, String title) {
    final l = context.l;
    final on = directory.enabled.contains(name);
    final failed = on && directory.failed.contains(name);
    return ListTile(
      leading: IconBadge(
        failed
            ? Icons.error_outline
            : on
            ? Icons.check_circle_outline
            : Icons.radio_button_unchecked,
      ),
      title: Text(title),
      subtitle: Text(
        failed
            ? l.iosListFailed
            : on
            ? l.iosListOn
            : l.iosListOff,
      ),
    );
  }
}
