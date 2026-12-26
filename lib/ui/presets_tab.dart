import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/call_plan.dart';
import '../services/store.dart';
import 'common.dart';
import 'theme.dart';

class PresetsTab extends StatefulWidget {
  const PresetsTab({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  @override
  State<PresetsTab> createState() => _PresetsTabState();
}

class _PresetsTabState extends State<PresetsTab> {
  bool _busy = false;

  Future<void> _update() async {
    final l = context.l;
    setState(() => _busy = true);
    String message;
    try {
      message = await widget.state.updatePresets()
          ? l.presetsUpdated
          : l.presetsCurrent;
    } catch (e) {
      debugPrint('$e');
      message = l.presetsFailed;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    context.toast(message);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final s = widget.state;
    final trusted = s.presets.trusted;
    // iPhone không chặn được cả đầu số quốc tế, nên không mời bật bộ như vậy.
    final sets = s.hasCallLog
        ? s.presets.sets
        : [
            for (final p in s.presets.sets)
              if (CallPlan.of(p.rules, const []).blocks.isNotEmpty) p,
          ];
    return ListView(
      padding: pagePadding(context),
      children: [
        Headline(l.tabPresets, l.headPresetsHint),
        const SizedBox(height: 8),
        Text(
          sets.isEmpty ? l.presetsIntroAllow : l.presetsIntro,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (trusted.orgs.isNotEmpty) ...[
          SectionTitle(l.presetsAllow),
          _PresetCard(
            name: trusted.name,
            count: l.trustedCount(trusted.numbers.length, trusted.orgs.length),
            description:
                '${trusted.description} ${l.trustedNote} ${l.trustedWarn}',
            chips: [for (final o in trusted.orgs) o.$1],
            tone: context.colors.mint,
            on: s.trustedOn,
            onChanged: s.setTrusted,
          ),
        ],
        if (sets.isNotEmpty) SectionTitle(l.presetsBlock),
        for (final (i, p) in sets.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _PresetCard(
              name: p.name,
              count: l.presetRules(p.rules.length),
              description: p.description,
              tone: i.isEven ? context.colors.sage : context.colors.mint,
              on: s.presetOn(p),
              onChanged: (v) =>
                  guarded(context, s, widget.store, () => s.setPreset(p, v)),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(top: sets.isEmpty ? 14 : 6),
          child: OutlinedButton(
            onPressed: _busy ? null : _update,
            child: Text(l.presetsUpdate),
          ),
        ),
      ],
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({
    required this.name,
    required this.count,
    required this.description,
    this.chips = const [],
    required this.tone,
    required this.on,
    required this.onChanged,
  });
  final String name;
  final String count;
  final String description;

  /// Tên tổ chức trong bộ. Không đưa số vào đây: danh sách số không hiện cho
  /// người dùng.
  final List<String> chips;
  final CardTone tone;
  final bool on;
  final ValueChanged<bool> onChanged;

  /// Số ô hiện sẵn trên thẻ.
  static const _shown = 6;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget chip(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: tone.ink.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: t.labelLarge!.copyWith(color: tone.ink)),
    );
    final more = chips.length - _shown;
    return ToneCard(
      tone: tone,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        count,
                        style: t.labelLarge!.copyWith(color: tone.muted),
                      ),
                      Text(
                        name,
                        style: t.titleLarge!.copyWith(color: tone.ink),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(value: on, onChanged: onChanged),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(description, style: t.labelLarge!.copyWith(color: tone.muted)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in chips.take(_shown)) chip(c),
              if (more > 0) chip('+$more'),
            ],
          ),
        ],
      ),
    );
  }
}
