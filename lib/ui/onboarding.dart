import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/native.dart';
import '../services/store.dart';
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
    final held = s.role == RoleStatus.held;
    final (icon, title, body) = [
      (Icons.phone_disabled, l.onbTitle1, l.onbBody1),
      (Icons.verified_user_outlined, l.onbTitle2, l.onbBody2),
      (Icons.playlist_add, l.onbTitle3, l.onbBody3),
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
                child: EmptyState(icon: icon, title: title, body: body),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                        1 => held ? next : s.requestRole,
                        _ => _addRule,
                      },
                      child: Text(switch (_page) {
                        1 when !held => l.roleGrant,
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
