import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../models/phone.dart';
import '../models/rule.dart';
import '../services/native.dart';
import '../services/store.dart';
import 'common.dart';
import 'log_tab.dart';
import 'lookup.dart';
import 'rule_edit.dart';
import 'theme.dart';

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
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverList.list(
            children: [
              if (state.role != RoleStatus.held) ...[
                RoleBanner(state: state),
                const SizedBox(height: 12),
              ],
              Card(
                child: SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  secondary: IconBadge(
                    state.enabled
                        ? Icons.shield_outlined
                        : Icons.remove_moderator_outlined,
                    size: 48,
                  ),
                  title: Text(state.enabled ? l.blockingOn : l.blockingOff),
                  value: state.enabled,
                  onChanged: (v) =>
                      guarded(context, state, store, () => state.setEnabled(v)),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const IconBadge(Icons.search),
                  title: Text(l.lookupEntry),
                  subtitle: Text(l.lookupEntryBody),
                  onTap: () => openLookup(context, state, store),
                ),
              ),
              if (state.log.isNotEmpty) ...[
                const SizedBox(height: 12),
                _WeekCard(state.log),
              ],
              if (rules.isEmpty)
                EmptyState(
                  icon: Icons.phone_disabled,
                  title: l.rulesEmptyTitle,
                  body: l.rulesEmptyBody,
                )
              else
                SectionTitle(l.rulesMine),
            ],
          ),
        ),
        SliverPadding(
          // Chừa chỗ cho nút Thêm quy tắc.
          padding: pagePadding(context, bottom: 88).copyWith(top: 0),
          sliver: SliverList.builder(
            itemCount: rules.length,
            itemBuilder: (_, i) => _RuleTile(state, store, rules[i]),
          ),
        ),
      ],
    );
  }
}

/// Số cuộc gọi bị chặn trong 7 ngày, tính cả hôm nay.
class _WeekCard extends StatelessWidget {
  const _WeekCard(this.log);
  final List<BlockEntry> log;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final weekday = DateFormat.E(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final days = lastDays(log, DateTime.now());
    final total = days.fold(0, (s, d) => s + d.$2);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            MergeSemantics(
              child: Row(
                children: [
                  const IconBadge(Icons.bar_chart),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(context.l.weekTitle, style: t.titleSmall),
                  ),
                  const SizedBox(width: 12),
                  Text('$total', style: t.headlineMedium),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ColumnChart([for (final (d, n) in days) (weekday.format(d), n)]),
          ],
        ),
      ),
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
    return Card(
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
    const gap = EdgeInsets.only(bottom: 10);
    return Dismissible(
      key: ValueKey(rule.id),
      background: Padding(
        padding: gap,
        child: Card(color: Theme.of(context).colorScheme.errorContainer),
      ),
      onDismissed: (_) => _delete(context),
      child: Padding(
        padding: gap,
        child: Card(
          child: ListTile(
            title: Text(
              formatPhone(rule.pattern),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: Text(
              n == null ? l.coverageAny(rule.prefix) : l.coverage(n),
            ),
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
        ),
      ),
    );
  }
}
