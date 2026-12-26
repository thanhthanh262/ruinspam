import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/native.dart';
import '../services/store.dart';
import 'account_screen.dart';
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

  /// Tài khoản đứng đầu: người cài lại app đăng nhập là có lại quy tắc cũ, khỏi
  /// phải làm bước thêm quy tắc.
  late final _steps = [
    if (widget.state.communityOn && widget.state.email == null) _Step.account,
    _Step.intro,
    _Step.role,
    _Step.rule,
  ];

  void _next() {
    final s = widget.state;
    final restored = s.rules.isNotEmpty || s.blockedNumbers.isNotEmpty;
    if (_steps[_page + 1] == _Step.rule && restored) {
      s.finishOnboarding();
    } else {
      setState(() => _page++);
    }
  }

  Future<void> _account({required bool signUp}) async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AccountScreen(state: widget.state, signUp: signUp),
      ),
    );
    if (ok == true && mounted) _next();
  }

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
    final step = _steps[_page];
    final held = s.role == RoleStatus.held;
    final (icon, title, hint, body) = switch (step) {
      _Step.account => (
        'desk',
        l.onbAccountTitle,
        l.onbAccountHint,
        l.onbAccountBody,
      ),
      _Step.intro => ('mobile', l.onbTitle1, l.onbHint1, l.onbBody1),
      _Step.role => ('shield', l.onbTitle2, l.onbHint2, l.onbBody2),
      _Step.rule => ('plus', l.onbTitle3, l.onbHint3, l.onbBody3),
    };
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
                    _Dots(_page, _steps.length),
                    const SizedBox(height: 20),
                    if (step == _Step.role && held)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          l.onbRoleDone,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: t.colorScheme.primary),
                        ),
                      ),
                    FilledButton(
                      onPressed: switch (step) {
                        _Step.account => () => _account(signUp: true),
                        _Step.role when !held => s.requestRole,
                        _Step.rule => _addRule,
                        _ => _next,
                      },
                      child: Text(switch (step) {
                        _Step.account => l.accountSignUp,
                        _Step.role when !held => l.roleGrant,
                        _Step.rule => l.ruleAdd,
                        _ => l.next,
                      }),
                    ),
                    if (step == _Step.account) ...[
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => _account(signUp: false),
                        child: Text(l.accountSignIn),
                      ),
                    ],
                    if (step != _Step.intro)
                      TextButton(
                        onPressed: step == _Step.rule
                            ? s.finishOnboarding
                            : _next,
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

enum _Step { account, intro, role, rule }

/// Đang ở bước nào.
class _Dots extends StatelessWidget {
  const _Dots(this.page, this.count);
  final int page;
  final int count;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        for (var i = 0; i < count; i++)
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
