import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/phone.dart';
import '../models/rule.dart';
import '../services/native.dart';
import '../services/store.dart';
import 'common.dart';
import 'rule_edit.dart';

class RulesTab extends StatelessWidget {
  const RulesTab({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final rules = state.rules;
    // Cả trang cuộn chung: với cỡ chữ lớn, phần đầu có thể cao hơn màn hình.
    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            if (state.role != RoleStatus.held) RoleBanner(state: state),
            SwitchListTile(
              title: Text(state.enabled ? l.blockingOn : l.blockingOff),
              value: state.enabled,
              onChanged: (v) =>
                  guarded(context, state, store, () => state.setEnabled(v)),
            ),
            const Divider(height: 1),
            if (rules.isEmpty)
              EmptyState(
                icon: Icons.phone_disabled,
                title: l.rulesEmptyTitle,
                body: l.rulesEmptyBody,
              ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 88),
          sliver: SliverList.builder(
            itemCount: rules.length,
            itemBuilder: (_, i) => _RuleTile(state, store, rules[i]),
          ),
        ),
      ],
    );
  }
}

class RoleBanner extends StatelessWidget {
  const RoleBanner({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = Theme.of(context).colorScheme;
    final missing = state.role == RoleStatus.missing;
    return ColoredBox(
      color: c.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              missing ? l.roleMissing : l.roleUnavailable,
              style: TextStyle(color: c.onErrorContainer),
            ),
            if (missing)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton(
                  onPressed: state.requestRole,
                  child: Text(l.roleGrant),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RuleTile extends StatelessWidget {
  const _RuleTile(this.state, this.store, this.rule);
  final AppState state;
  final ProStore? store;
  final Rule rule;

  Future<void> _delete(BuildContext context) async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    await state.deleteRule(rule);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.ruleDeleted(formatPhone(rule.pattern))),
          persist: false,
          action: SnackBarAction(
            label: l.undo,
            onPressed: () => state.restoreRule(rule),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final n = rule.coverage;
    return Dismissible(
      key: ValueKey(rule.id),
      background: ColoredBox(
        color: Theme.of(context).colorScheme.errorContainer,
      ),
      onDismissed: (_) => _delete(context),
      child: ListTile(
        title: Text(formatPhone(rule.pattern)),
        subtitle: Text(n == null ? l.coverageAny(rule.prefix) : l.coverage(n)),
        onTap: () => openRuleEditor(context, state, store, rule: rule),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(context),
            ),
            Switch(
              value: rule.batTat,
              onChanged: (v) => guarded(
                context,
                state,
                store,
                () => state.saveRule(rule.copyWith(batTat: v)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
