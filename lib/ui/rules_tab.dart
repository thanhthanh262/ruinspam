import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/phone.dart';
import '../models/rule.dart';
import '../services/native.dart';
import '../services/store.dart';
import 'common.dart';
import 'log_tab.dart';
import 'rule_edit.dart';
import 'stats.dart';
import 'theme.dart';

class RulesTab extends StatefulWidget {
  const RulesTab({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  @override
  State<RulesTab> createState() => _RulesTabState();
}

class _RulesTabState extends State<RulesTab> {
  final _scroll = ScrollController();
  final _header = GlobalKey();
  double _headerHeight = 0;

  AppState get state => widget.state;
  ProStore? get store => widget.store;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Giữ giá trị cũ khi phần đầu đã cuộn khỏi màn hình.
  double _measure() {
    final box = _header.currentContext?.findRenderObject() as RenderBox?;
    return _headerHeight = box?.size.height ?? _headerHeight;
  }

  void _add() => openRuleEditor(context, state, store);

  @override
  Widget build(BuildContext context) {
    final rules = state.rules;
    final blocked = blockedByRule(state.log, DateTime.now());
    final total = blocked.values.fold(0, (a, b) => a + b);
    final top = MediaQuery.paddingOf(context).top;
    // Cả trang cuộn chung: với cỡ chữ lớn, phần đầu có thể cao hơn màn hình.
    return Stack(
      children: [
        CustomScrollView(
          controller: _scroll,
          slivers: [
            DecoratedSliver(
              decoration: HeroGlow(context.colors, _measure),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      key: _header,
                      padding: EdgeInsets.fromLTRB(16, top + 8, 16, 12),
                      child: _Header(
                        state,
                        store,
                        total: total,
                        showView: rules.isNotEmpty,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: pagePadding(context).copyWith(top: 0),
                    sliver: rules.isEmpty
                        ? SliverToBoxAdapter(child: _Empty(onAdd: _add))
                        : state.rulesAsList
                        ? _list(rules, blocked, total)
                        : _grid(rules, blocked, total),
                  ),
                ],
              ),
            ),
          ],
        ),
        // Nội dung cuộn qua không đè lên giờ và pin.
        ListenableBuilder(
          listenable: _scroll,
          builder: (context, _) => IgnorePointer(
            child: Container(
              height: top,
              color: context.colors.glowCore.withValues(
                alpha: _scroll.hasClients
                    ? (_scroll.offset / 24).clamp(0, 1)
                    : 0,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _list(List<Rule> rules, Map<String, int> blocked, int total) =>
      DecoratedSliver(
        decoration: ShapeDecoration(
          color: Theme.of(context).colorScheme.surface,
          shape: Theme.of(context).cardTheme.shape!,
          shadows: const [
            BoxShadow(
              color: Color(0x1F033236),
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        sliver: SliverList.separated(
          itemCount: rules.length + 1,
          separatorBuilder: (_, _) => const Divider(indent: 16, endIndent: 16),
          itemBuilder: (_, i) {
            if (i == rules.length) return _AddRow(onTap: _add);
            final r = rules[i];
            return _RuleRow(
              state,
              store,
              r,
              count: blocked[r.pattern] ?? 0,
              total: total,
            );
          },
        ),
      );

  Widget _grid(List<Rule> rules, Map<String, int> blocked, int total) =>
      SliverLayoutBuilder(
        builder: (context, box) {
          // Thẻ hẹp hơn mức này thì đầu số và công tắc không đủ chỗ.
          final min = 150 * MediaQuery.textScalerOf(context).scale(14) / 14;
          final columns = (box.crossAxisExtent / min).floor().clamp(1, 4);
          final cards = rules.length + 1;
          return SliverList.builder(
            itemCount: (cards / columns).ceil(),
            itemBuilder: (_, row) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    for (var i = row * columns; i < (row + 1) * columns; i++)
                      Expanded(
                        child: i > rules.length
                            ? const SizedBox()
                            : i == rules.length
                            ? _AddCard(onTap: _add)
                            : _RuleCard(
                                state,
                                store,
                                rules[i],
                                count: blocked[rules[i].pattern] ?? 0,
                                total: total,
                              ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

/// Phần đầu trang, chữ trắng trên [HeroGlow].
class _Header extends StatelessWidget {
  const _Header(
    this.state,
    this.store, {
    required this.total,
    required this.showView,
  });
  final AppState state;
  final ProStore? store;
  final int total;
  final bool showView;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme;
    const white = TextStyle(color: Colors.white);
    final status = !state.enabled
        ? l.blockingOff
        : state.role == RoleStatus.held
        ? l.blockingOn
        : l.blockingNoRole;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(l.appTitle, style: t.titleMedium!.merge(white)),
              ),
              IconButton(
                tooltip: l.stats,
                color: Colors.white,
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(48),
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const Icon(Icons.bar_chart),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => StatsScreen(state: state),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  // Chữ đã rất lớn, phóng thêm nữa thì mỗi dòng còn một từ.
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text(status, style: t.displaySmall!.merge(white)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: l.blockingSwitch,
                child: Switch(
                  value: state.enabled,
                  trackOutlineColor: const WidgetStatePropertyAll(
                    Colors.white70,
                  ),
                  trackOutlineWidth: const WidgetStatePropertyAll(1.5),
                  onChanged: (v) =>
                      guarded(context, state, store, () => state.setEnabled(v)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$total ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: l.weekBlocked),
              ],
            ),
            style: t.bodyLarge!.merge(white),
          ),
        ),
        const SizedBox(height: 20),
        if (state.role != RoleStatus.held) ...[
          RoleBanner(state: state),
          const SizedBox(height: 12),
        ],
        if (showView)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l.rulesMine,
                      style: t.titleMedium!.merge(white),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _ViewToggle(state),
              ],
            ),
          ),
      ],
    );
  }
}

/// Chọn xem quy tắc dạng lưới hay danh sách.
class _ViewToggle extends StatelessWidget {
  const _ViewToggle(this.state);
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = Theme.of(context).colorScheme;
    Widget button(IconData icon, String label, {required bool list}) {
      final on = state.rulesAsList == list;
      return Semantics(
        selected: on,
        child: IconButton(
          tooltip: label,
          style: IconButton.styleFrom(
            fixedSize: const Size.square(48),
            backgroundColor: on ? c.primary : null,
            foregroundColor: on ? c.onPrimary : c.onSurfaceVariant,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: Icon(icon, size: 22),
          onPressed: () => state.setRulesAsList(list),
        ),
      );
    }

    return Semantics(
      label: l.rulesView,
      container: true,
      explicitChildNodes: true,
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            button(Icons.grid_view_outlined, l.rulesGrid, list: false),
            button(Icons.view_agenda_outlined, l.rulesList, list: true),
          ],
        ),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EmptyState(
              icon: Icons.phone_disabled,
              title: l.rulesEmptyTitle,
              body: l.rulesEmptyBody,
            ),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(l.ruleAdd),
            ),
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

/// Biểu tượng khối theo loại đầu số: tổng đài, máy bàn hoặc di động.
String _iconOf(String prefix) => prefix.startsWith(RegExp('1[89]00'))
    ? 'headset'
    : prefix.startsWith('02')
    ? 'desk'
    : 'mobile';

/// Vòng tròn cho biết [value] phần (0 tới 1) quanh một biểu tượng khối.
class _Ring extends StatelessWidget {
  const _Ring(this.icon, {this.value = 0, required this.size});
  final String icon;
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: value,
            strokeWidth: 3,
            strokeCap: value > 0 ? StrokeCap.round : StrokeCap.butt,
            color: Theme.of(context).colorScheme.primary,
            backgroundColor: context.colors.rail,
          ),
          Center(child: SolidIcon(icon, size: size * 0.68)),
        ],
      ),
    ),
  );
}

class _RuleSwitch extends StatelessWidget {
  const _RuleSwitch(this.state, this.store, this.rule);
  final AppState state;
  final ProStore? store;
  final Rule rule;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l.ruleSwitch(formatPhone(rule.pattern)),
    child: Switch(
      value: rule.batTat,
      onChanged: (v) => guarded(
        context,
        state,
        store,
        () => state.saveRule(rule.copyWith(batTat: v)),
      ),
    ),
  );
}

/// Đầu số và số cuộc đã chặn. Đầu số dài thì thu nhỏ chứ không cắt.
class _RuleText extends StatelessWidget {
  const _RuleText(this.rule, this.count);
  final Rule rule;
  final int count;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatPhone(rule.pattern),
            maxLines: 1,
            softWrap: false,
            style: t.textTheme.titleLarge,
          ),
        ),
        Text(
          context.l.ruleBlocked(count),
          style: t.textTheme.bodySmall!.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard(
    this.state,
    this.store,
    this.rule, {
    required this.count,
    required this.total,
  });
  final AppState state;
  final ProStore? store;
  final Rule rule;
  final int count, total;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: () => openRuleEditor(context, state, store, rule: rule),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Ring(
                  _iconOf(rule.prefix),
                  value: total == 0 ? 0 : count / total,
                  size: 80,
                ),
                Flexible(
                  child: FittedBox(child: _RuleSwitch(state, store, rule)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _RuleText(rule, count),
          ],
        ),
      ),
    ),
  );
}

class _RuleRow extends StatelessWidget {
  const _RuleRow(
    this.state,
    this.store,
    this.rule, {
    required this.count,
    required this.total,
  });
  final AppState state;
  final ProStore? store;
  final Rule rule;
  final int count, total;

  @override
  Widget build(BuildContext context) => Dismissible(
    key: ValueKey(rule.id),
    background: ColoredBox(color: Theme.of(context).colorScheme.errorContainer),
    onDismissed: (_) => deleteRule(context, state, rule),
    child: _Row(
      onTap: () => openRuleEditor(context, state, store, rule: rule),
      children: [
        _Ring(
          _iconOf(rule.prefix),
          value: total == 0 ? 0 : count / total,
          size: 56,
        ),
        Expanded(child: _RuleText(rule, count)),
        _RuleSwitch(state, store, rule),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.onTap, required this.children});
  final VoidCallback onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(spacing: 14, children: children),
      ),
    ),
  );
}

class _AddRow extends StatelessWidget {
  const _AddRow({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Row(
    onTap: onTap,
    children: [
      const _Ring('plus', size: 56),
      Expanded(
        child: Text(
          context.l.ruleAdd,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    ],
  );
}

class _AddCard extends StatelessWidget {
  const _AddCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const _Ring('plus', size: 80),
            const SizedBox(height: 10),
            Text(
              context.l.ruleAdd,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    ),
  );
}
