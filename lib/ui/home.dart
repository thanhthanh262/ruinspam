import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/phone.dart';
import '../services/url_check.dart';
import '../services/store.dart';
import 'common.dart';
import 'log_tab.dart';
import 'lookup.dart';
import 'presets_tab.dart';
import 'report_screen.dart';
import 'rule_edit.dart';
import 'rules_tab.dart';
import 'settings_tab.dart';
import 'shared_log.dart';
import 'theme.dart';
import 'url_warning.dart';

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
    _checkPro();
    _s.native.listen(
      onShared: _openShared,
      onUrl: _openUrl,
      onNumber: _openNumber,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _s.hasCallLog ? _openShared() : _takeShared();
      _openNumber();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _s.resume();
    _checkPro();
    // Share Extension của iPhone không báo cho app được.
    if (!_s.hasCallLog) _takeShared();
  }

  /// Thuê bao có thể hết hạn, bị huỷ hoặc gia hạn lúc app không mở.
  Future<void> _checkPro() async {
    final store = widget.store;
    if (store != null) await _s.syncPro(await store.active());
  }

  /// Văn bản được chia sẻ tới, hoặc đoạn chữ người dùng bôi đen rồi chọn app
  /// này. Có liên kết thì kiểm tra liên kết, không thì coi là số điện thoại.
  Future<void> _openShared() async {
    final text = await _s.native.takeSharedText();
    if (text == null || !mounted) return;
    final url = extractUrl(text);
    if (url != null) {
      await openUrlWarning(context, _s.native, url);
      return;
    }
    final number = extractPhone(text);
    if (number != null && mounted) {
      await openRuleEditor(context, _s, widget.store, number: number);
    }
  }

  /// iPhone: ghi lại mọi số được chia sẻ từ lần mở app trước, rồi mở cái mới
  /// nhất. Mở trang tra cứu vì ở đó có đủ chặn, đặt tên và báo cáo.
  Future<void> _takeShared() async {
    String? last;
    for (
      var text = await _s.native.takeSharedText();
      text != null;
      text = await _s.native.takeSharedText()
    ) {
      last = text;
      final number = _sharedUrl(text) == null ? extractPhone(text) : null;
      if (number != null) await _s.addShared(number);
    }
    if (last == null || !mounted) return;
    final url = _sharedUrl(last);
    if (url != null) return openUrlWarning(context, _s.native, url);
    final number = extractPhone(last);
    if (number == null) return context.toast(context.l.iosSharedNothing);
    setState(() => _tab = 3);
    await openLookup(context, _s, store: widget.store, number: number);
  }

  /// Danh thiếp có thể kèm trang web, nhưng cái người dùng cần là số.
  String? _sharedUrl(String text) =>
      text.contains('BEGIN:VCARD') ? null : extractUrl(text);

  /// Người dùng bấm thông báo tên người gọi.
  Future<void> _openNumber() async {
    final number = await _s.native.takeNumber();
    if (number == null || !mounted) return;
    await openReport(
      context,
      _s,
      store: widget.store,
      number: number,
      fromLog: true,
    );
  }

  /// Người dùng bấm một liên kết lúc app đang mở.
  Future<void> _openUrl() async {
    final url = await _s.native.takeUrl();
    if (url == null || !mounted) return;
    await openUrlWarning(context, _s.native, url);
  }

  void _showLog() => setState(() => _tab = 3);

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      body: switch (_tab) {
        0 => RulesTab(state: _s, store: widget.store, onShowLog: _showLog),
        1 => LookupTab(state: _s, store: widget.store),
        2 => PresetsTab(state: _s, store: widget.store),
        3 when _s.hasCallLog => LogTab(state: _s, store: widget.store),
        3 => SharedLogTab(state: _s, store: widget.store),
        _ => SettingsTab(state: _s, store: widget.store, onShowLog: _showLog),
      },
      bottomBar: BottomNav(
        selected: _tab,
        onSelected: (i) => setState(() => _tab = i),
        items: [
          (Icons.shield_outlined, l.tabRules),
          (Icons.search, l.tabLookup),
          (Icons.playlist_add_check, l.tabPresets),
          (Icons.history, l.tabLog),
          (Icons.settings_outlined, l.tabSettings),
        ],
      ),
    );
  }
}
