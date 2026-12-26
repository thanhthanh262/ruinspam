import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/native.dart';
import '../services/store.dart';
import 'call_setup.dart';
import 'common.dart';
import 'rule_edit.dart';
import 'theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _page = 0;

  Future<void> _addRule() async {
    await openRuleEditor(context, widget.state, widget.store);
    if (mounted && widget.state.rules.isNotEmpty) {
      await widget.state.finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final s = widget.state;
    final t = Theme.of(context);
    void next() => setState(() => _page++);
    final ios = !s.hasCallLog;
    final held = s.role == RoleStatus.held;
    final (icon, title, hint, body) = [
      ('mobile', l.onbTitle1, l.onbHint1, ios ? l.iosOnbBody1 : l.onbBody1),
      ('shield', l.onbTitle2, l.onbHint2, ios ? l.iosOnbBody2 : l.onbBody2),
      ('plus', l.onbTitle3, l.onbHint3, l.onbBody3),
    ][_page];
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _page--);
      },
      child: AppPage(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) => SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Center(child: SolidIcon(icon, size: 190)),
                          const SizedBox(height: 32),
                          Headline(title, hint),
                          const SizedBox(height: 14),
                          Text(
                            body,
                            style: TextStyle(
                              color: t.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Dots(_page),
                    const SizedBox(height: 20),
                    if (_page == 1 && held)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          l.onbRoleDone,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: t.colorScheme.primary),
                        ),
                      ),
                    FilledButton(
                      onPressed: switch (_page) {
                        0 => next,
                        1 => held ? next : () => grantBlocking(context, s),
                        _ => _addRule,
                      },
                      child: Text(switch (_page) {
                        1 when !held => ios ? l.iosSetupOpen : l.roleGrant,
                        2 => l.ruleAdd,
                        _ => l.next,
                      }),
                    ),
                    if (_page > 0)
                      TextButton(
                        onPressed: _page == 1 ? next : s.finishOnboarding,
                        child: Text(l.skip),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Đang ở bước nào trong ba bước.
class _Dots extends StatelessWidget {
  const _Dots(this.page);
  final int page;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        for (var i = 0; i < 3; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: i == page ? 22 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == page
                  ? Theme.of(context).colorScheme.primary
                  : context.colors.barMuted,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    ),
  );
}
