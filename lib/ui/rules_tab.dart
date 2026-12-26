import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../models/phone.dart';
import '../models/rule.dart';
import '../services/native.dart';
import '../services/store.dart';
import 'call_setup.dart';
import 'common.dart';
import 'log_tab.dart';
import 'report_screen.dart';
import 'rule_edit.dart';
import 'theme.dart';

class RulesTab extends StatelessWidget {
  const RulesTab({
    super.key,
    required this.state,
    this.store,
    required this.onShowLog,
  });
  final AppState state;
  final ProStore? store;

  /// Mở tab Nhật ký.
  final VoidCallback onShowLog;

  @override
  Widget build(BuildContext context) {
    final rules = state.rules;
    final blocked = blockedByRule(state.log, DateTime.now());
    final total = blocked.values.fold(0, (a, b) => a + b);
    void add() => openRuleEditor(context, state, store);
    final pad = pagePadding(context);
    Widget padded(Widget child) => SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: pad.left),
      sliver: SliverToBoxAdapter(child: child),
    );
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: pad.top)),
        padded(_Header(state, total: total)),
        if (rules.isEmpty)
          padded(_Empty(onAdd: add))
        else ...[
          padded(_RulesBar(state, onAdd: add)),
          if (state.rulesAsList)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: pad.left),
              sliver: _list(context, rules, blocked),
            )
          else
            SliverToBoxAdapter(child: _strip(context, rules, blocked)),
        ],
        if (state.log.isNotEmpty) ...[
          padded(
            SectionTitle(
              context.l.recentBlocked,
              trailing: TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.only(left: 12),
                ),
                onPressed: onShowLog,
                child: Text(
                  context.l.seeAll,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: pad.left),
            sliver: SliverList.list(
              children: [
                for (final e in state.log.take(3)) _Recent(state, store, e),
              ],
            ),
          ),
        ],
        SliverToBoxAdapter(child: SizedBox(height: pad.bottom)),
      ],
    );
  }

  Widget _list(
    BuildContext context,
    List<Rule> rules,
    Map<String, int> blocked,
  ) => DecoratedSliver(
    decoration: ShapeDecoration(
      color: Theme.of(context).colorScheme.surface,
      shape: Theme.of(context).cardTheme.shape!,
      shadows: const [
        BoxShadow(
          color: Color(0x14033236),
          blurRadius: 30,
          offset: Offset(0, 10),
        ),
      ],
    ),
    sliver: SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      sliver: SliverList.builder(
        itemCount: rules.length,
        itemBuilder: (_, i) => _RuleRow(
          state,
          store,
          rules[i],
          count: blocked[rules[i].pattern] ?? 0,
        ),
      ),
    ),
  );

  Widget _strip(
    BuildContext context,
    List<Rule> rules,
    Map<String, int> blocked,
  ) {
    // Thẻ lớn theo cỡ chữ để đầu số không bị cắt.
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return SizedBox(
      height: 92 + 92 * scale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: rules.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (_, i) => SizedBox(
          width: (70 + 84 * scale).clamp(0, 260),
          child: _RuleCard(
            state,
            store,
            rules[i],
            index: i,
            count: blocked[rules[i].pattern] ?? 0,
          ),
        ),
      ),
    );
  }
}

/// Trạng thái chặn, công tắc chung và lời nhắc cấp quyền.
class _Header extends StatelessWidget {
  const _Header(this.state, {required this.total});
  final AppState state;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final (strong, light) = !state.enabled
        ? (l.blockingOff, l.blockingOffHint)
        : switch (state.role) {
            RoleStatus.held => (
              l.blockingOn,
              state.hasCallLog ? l.weekBlocked(total) : l.iosBlockingHint,
            ),
            RoleStatus.missing => (l.blockingNoRole, l.blockingNoRoleHint),
            RoleStatus.unavailable => (l.blockingNoRole, l.blockingUnsupported),
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Headline(
          strong,
          light,
          trailing: Semantics(
            label: l.blockingSwitch,
            child: Switch(value: state.enabled, onChanged: state.setEnabled),
          ),
        ),
        if (state.role != RoleStatus.held) ...[
          const SizedBox(height: 20),
          RoleBanner(state: state),
        ],
      ],
    );
  }
}

/// Tên mục, nút đổi kiểu xem và nút thêm.
class _RulesBar extends StatelessWidget {
  const _RulesBar(this.state, {required this.onAdd});
  final AppState state;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = Theme.of(context).colorScheme;
    Widget view(IconData icon, String label, {required bool list}) {
      final on = state.rulesAsList == list;
      return Semantics(
        selected: on,
        child: IconButton(
          tooltip: label,
          style: IconButton.styleFrom(
            fixedSize: const Size.square(48),
            backgroundColor: on ? context.colors.badge : null,
            foregroundColor: on ? context.colors.onBadge : c.onSurfaceVariant,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: Icon(icon, size: 22),
          onPressed: () => state.setRulesAsList(list),
        ),
      );
    }

    return SectionTitle(
      l.rulesMine,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: l.rulesView,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: [
                view(Icons.view_carousel_outlined, l.rulesGrid, list: false),
                view(Icons.view_agenda_outlined, l.rulesList, list: true),
              ],
            ),
          ),
          IconButton(
            tooltip: l.ruleAdd,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            color: c.onSurface,
            icon: const Icon(Icons.add),
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return EmptyState(
      icon: 'plus',
      title: l.rulesEmptyTitle,
      body: l.rulesEmptyBody,
      action: OutlinedButton(onPressed: onAdd, child: Text(l.ruleAdd)),
    );
  }
}

class RoleBanner extends StatelessWidget {
  const RoleBanner({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final missing = state.role == RoleStatus.missing;
    return ToneCard(
      tone: context.colors.mint,
      child: Row(
        children: [
          const SolidIcon('shield', size: 72),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Text(
                  !missing
                      ? l.roleUnavailable
                      : state.hasCallLog
                      ? l.roleMissing
                      : l.iosRoleMissing,
                ),
                if (missing)
                  FilledButton(
                    onPressed: () => grantBlocking(context, state),
                    child: Text(
                      state.hasCallLog ? l.roleGrant : l.iosSetupOpen,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dòng phụ của một quy tắc. iPhone không đếm được cuộc gọi đã chặn, nhưng có
/// thể không nhận quy tắc quá rộng.
String _status(
  BuildContext context,
  AppState state,
  Rule rule,
  String counted,
) => !rule.batTat
    ? context.l.ruleOff
    : state.hasCallLog
    ? counted
    : state.directory!.plan.gaps.containsKey(rule.pattern)
    ? context.l.iosRuleGap
    : state.directory!.canBlock
    ? context.l.iosRuleOk
    : context.l.iosListOff;

/// Biểu tượng khối theo loại đầu số: tổng đài, máy bàn hoặc di động.
String _iconOf(String prefix) => prefix.startsWith(RegExp('1[89]00'))
    ? 'headset'
    : prefix.startsWith('02')
    ? 'desk'
    : 'mobile';

class _RuleCard extends StatelessWidget {
  const _RuleCard(
    this.state,
    this.store,
    this.rule, {
    required this.index,
    required this.count,
  });
  final AppState state;
  final ProStore? store;
  final Rule rule;
  final int index, count;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final x = context.colors;
    final tone = rule.batTat
        ? [x.brand, x.sage, x.mint][index % 3]
        : CardTone(
            x.field,
            x.field,
            Theme.of(context).colorScheme.onSurfaceVariant,
            Theme.of(context).colorScheme.onSurfaceVariant,
          );
    Widget line(String text, TextStyle style, Color color) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: style.copyWith(color: color),
      ),
    );
    return ToneCard(
      tone: tone,
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      onTap: () => openRuleEditor(context, state, store, rule: rule),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(rule.prefix, t.headlineMedium!, tone.ink),
          // Hai quy tắc có thể cùng đầu số nhưng khác độ dài.
          line(
            formatPhone(rule.pattern),
            t.labelLarge!.copyWith(fontWeight: FontWeight.w300),
            tone.muted,
          ),
          line(
            _status(context, state, rule, context.l.weekCount(count)),
            t.labelLarge!,
            tone.muted,
          ),
          Expanded(
            child: Align(
              alignment: Alignment.bottomRight,
              child: Opacity(
                opacity: rule.batTat ? 1 : 0.5,
                child: SolidIcon(_iconOf(rule.prefix), size: 82),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow(this.state, this.store, this.rule, {required this.count});
  final AppState state;
  final ProStore? store;
  final Rule rule;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme;
    return Dismissible(
      key: ValueKey(rule.id),
      background: ColoredBox(
        color: Theme.of(context).colorScheme.errorContainer,
      ),
      onDismissed: (_) => deleteRule(context, state, rule),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => openRuleEditor(context, state, store, rule: rule),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
            child: Row(
              children: [
                SolidIcon(_iconOf(rule.prefix), size: 46),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Đầu số dài thì thu nhỏ chứ không cắt.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatPhone(rule.pattern),
                          maxLines: 1,
                          softWrap: false,
                          style: t.titleMedium,
                        ),
                      ),
                      Text(
                        _status(context, state, rule, l.ruleBlocked(count)),
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                Semantics(
                  label: l.ruleSwitch(formatPhone(rule.pattern)),
                  child: Switch(
                    value: rule.batTat,
                    onChanged: (v) => guarded(
                      context,
                      state,
                      store,
                      () => state.saveRule(rule.copyWith(batTat: v)),
                    ),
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

/// Một cuộc gọi vừa chặn. Bấm vào để đặt tên hoặc báo số.
class _Recent extends StatelessWidget {
  const _Recent(this.state, this.store, this.entry);
  final AppState state;
  final ProStore? store;
  final BlockEntry entry;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final days = DateUtils.dateOnly(DateTime.now())
        .difference(DateUtils.dateOnly(entry.time))
        .inDays;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(callerTitle(l, state.callerOf(entry.number), entry.number)),
      subtitle: Text(l.recentRule(formatPhone(entry.pattern))),
      trailing: Text(switch (days) {
        0 => DateFormat.Hm(locale).format(entry.time),
        1 => l.yesterday,
        _ => DateFormat.Md(locale).format(entry.time),
      }, style: Theme.of(context).textTheme.bodySmall),
      onTap: () => openReport(
        context,
        state,
        store: store,
        number: entry.number,
        fromLog: true,
      ),
    );
  }
}
