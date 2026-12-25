import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/presets.dart';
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
    return ListView(
      padding: pagePadding(context),
      children: [
        Headline(l.tabPresets, l.headPresetsHint),
        const SizedBox(height: 8),
        Text(
          l.presetsIntro,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        for (final (i, p) in s.presets.sets.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _PresetCard(
              p,
              tone: i.isEven ? context.colors.sage : context.colors.mint,
              on: s.presetOn(p),
              onChanged: (v) =>
                  guarded(context, s, widget.store, () => s.setPreset(p, v)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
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
  const _PresetCard(
    this.set, {
    required this.tone,
    required this.on,
    required this.onChanged,
  });
  final PresetSet set;
  final CardTone tone;
  final bool on;
  final ValueChanged<bool> onChanged;

  /// Số đầu số hiện sẵn trên thẻ.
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
    final more = set.rules.length - _shown;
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
                        context.l.presetRules(set.rules.length),
                        style: t.labelLarge!.copyWith(color: tone.muted),
                      ),
                      Text(
                        set.name,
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
          Text(
            set.description,
            style: t.labelLarge!.copyWith(color: tone.muted),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in set.rules.take(_shown)) chip(r.prefix),
              if (more > 0) chip('+$more'),
            ],
          ),
        ],
      ),
    );
  }
}
