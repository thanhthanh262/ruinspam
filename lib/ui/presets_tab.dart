import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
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
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Text(l.presetsIntro),
        ),
        for (final p in s.presets.sets)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: SwitchListTile(
                secondary: const IconBadge(Icons.public),
                isThreeLine: true,
                title: Text(p.name),
                subtitle: Text(
                  '${p.description}\n${l.presetRules(p.rules.length)}',
                ),
                value: s.presetOn(p),
                onChanged: (v) =>
                    guarded(context, s, widget.store, () => s.setPreset(p, v)),
              ),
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
