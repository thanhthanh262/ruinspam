import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/phone.dart';
import '../services/store.dart';
import 'common.dart';
import 'log_tab.dart';
import 'presets_tab.dart';
import 'rule_edit.dart';
import 'rules_tab.dart';
import 'settings_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store?.listen(
      onPro: _s.unlockPro,
      onError: () {
        if (mounted) context.toast(context.l.proFailed);
      },
    );
    _s.native.listen(_openShared);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openShared());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _s.resume();
  }

  Future<void> _openShared() async {
    final text = await _s.native.takeSharedText();
    final number = text == null ? null : extractPhone(text);
    if (number != null && mounted) {
      await openRuleEditor(context, _s, widget.store, number: number);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final titles = [l.appTitle, l.tabPresets, l.tabLog, l.tabSettings];
    return Scaffold(
      appBar: AppBar(title: Text(titles[_tab])),
      body: switch (_tab) {
        0 => RulesTab(state: _s, store: widget.store),
        1 => PresetsTab(state: _s, store: widget.store),
        2 => LogTab(state: _s),
        _ => SettingsTab(state: _s, store: widget.store),
      },
      floatingActionButton: _tab != 0
          ? null
          : FloatingActionButton.extended(
              onPressed: () => openRuleEditor(context, _s, widget.store),
              icon: const Icon(Icons.add),
              label: Text(l.ruleAdd),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.block),
            label: l.tabRules,
          ),
          NavigationDestination(
            icon: const Icon(Icons.playlist_add_check),
            label: l.tabPresets,
          ),
          NavigationDestination(
            icon: const Icon(Icons.history),
            label: l.tabLog,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            label: l.tabSettings,
          ),
        ],
      ),
    );
  }
}
