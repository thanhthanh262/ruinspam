import 'package:flutter/foundation.dart';

import 'data/app_db.dart';
import 'data/backup.dart';
import 'data/presets.dart';
import 'models/phone.dart';
import 'models/rule.dart';
import 'services/native.dart';

/// Người dùng bản Free vượt giới hạn; giao diện mở paywall.
class ProRequired implements Exception {}

class AppState extends ChangeNotifier {
  AppState(this.db, this.native, this.presetRepo);

  static const freeRules = 3;
  static const freePresets = 1;

  final AppDb db;
  final Native native;
  final PresetRepository presetRepo;

  List<Rule> _all = [];
  List<String> whitelist = [];
  List<BlockEntry> log = [];
  Map<String, String> _settings = {};
  PresetFile presets = const PresetFile(0, []);
  RoleStatus role = RoleStatus.missing;

  List<Rule> get rules =>
      _all.where((r) => r.nguon == Rule.manual).toList(growable: false);
  bool get enabled => _settings['enabled'] != '0';
  bool get skipCallLog => _settings['skip_call_log'] == '1';
  bool get suggest => _settings['suggest'] == '1';
  bool get onboarded => _settings['onboarded'] == '1';
  bool get pro => _settings['pro'] == '1';
  bool get canAddRule => pro || rules.length < freeRules;

  bool presetOn(PresetSet s) => (_settings[_key(s)] ?? '0') != '0';
  String _key(PresetSet s) => 'preset_on:${s.id}';

  Future<void> init() async {
    _settings = await db.settings();
    if (_settings['legacy_imported'] != '1') await _importLegacy();
    await db.pruneLog(DateTime.now());
    presets = await presetRepo.load();
    await _applyPresets();
    await _reload();
  }

  /// Đọc lại những thứ có thể đổi lúc app ở nền: quyền và nhật ký.
  Future<void> resume() async {
    role = await native.roleStatus();
    log = await db.log();
    notifyListeners();
  }

  Future<void> _importLegacy() async {
    final (enabled, prefixes) = await native.legacy();
    await db.merge([
      for (final p in prefixes)
        Rule(prefix: p, soChuSoX: Rule.anyLength, ngayTao: DateTime.now()),
    ], const []);
    if (!enabled) await db.setSetting('enabled', '0');
    await db.setSetting('legacy_imported', '1');
  }

  Future<void> _reload() async {
    _all = await db.rules();
    whitelist = await db.whitelist();
    log = await db.log();
    _settings = await db.settings();
    role = await native.roleStatus();
    await native.reload();
    notifyListeners();
  }

  Future<void> saveRule(Rule r) async {
    if (r.id == null && !canAddRule) throw ProRequired();
    await db.saveRule(r);
    await _reload();
  }

  Future<void> deleteRule(Rule r) async {
    // Bỏ khỏi danh sách ngay để Dismissible không còn trong cây widget.
    _all = _all.where((e) => e.id != r.id).toList();
    notifyListeners();
    await db.deleteRule(r.id!);
    await _reload();
  }

  /// Hoàn tác xoá. Không xét giới hạn Free: người nâng cấp từ bản cũ có thể
  /// đang có nhiều quy tắc hơn mức đó.
  Future<void> restoreRule(Rule r) async {
    await db.saveRule(r.withoutId());
    await _reload();
  }

  Future<void> allow(String number) async {
    await db.allow(number);
    await _reload();
  }

  Future<void> disallow(String number) async {
    await db.disallow(number);
    await _reload();
  }

  Future<void> clearLog() async {
    await db.clearLog();
    await _reload();
  }

  Future<void> _set(String key, bool v) async {
    await db.setSetting(key, v ? '1' : '0');
    await _reload();
  }

  Future<void> setEnabled(bool v) => _set('enabled', v);
  Future<void> setSkipCallLog(bool v) => _set('skip_call_log', v);
  Future<void> finishOnboarding() => _set('onboarded', true);
  Future<void> unlockPro() => _set('pro', true);

  /// false nếu người dùng từ chối quyền thông báo.
  Future<bool> setSuggest(bool v) async {
    if (v && !await native.requestNotifications()) return false;
    await _set('suggest', v);
    return true;
  }

  Future<void> requestRole() async {
    role = await native.requestRole();
    notifyListeners();
  }

  Future<void> setPreset(PresetSet s, bool on) async {
    if (on && !pro && presets.sets.where(presetOn).length >= freePresets) {
      throw ProRequired();
    }
    await db.replaceSource(s.source, on ? s.rules : const []);
    await db.setSetting(_key(s), on ? '${presets.version}' : '0');
    await _reload();
  }

  /// true nếu tải được bản mới.
  Future<bool> updatePresets() async {
    final f = await presetRepo.update(presets.version);
    if (f == null) return false;
    presets = f;
    await _applyPresets();
    await _reload();
    return true;
  }

  /// Cập nhật quy tắc của các bộ đang bật; gỡ bộ đã bị xoá khỏi nguồn.
  Future<void> _applyPresets() async {
    final byId = {for (final s in presets.sets) s.id: s};
    for (final e in (await db.settings()).entries) {
      if (!e.key.startsWith('preset_on:') || e.value == '0') continue;
      if (e.value == '${presets.version}') continue;
      final id = e.key.substring('preset_on:'.length);
      final s = byId[id];
      await db.replaceSource('preset:$id', s?.rules ?? const []);
      await db.setSetting(e.key, s == null ? '0' : '${presets.version}');
    }
  }

  String exportBackup() => encodeBackup(rules, whitelist);

  /// Trả về số quy tắc mới được thêm.
  Future<int> importBackup(String text) async {
    final (incoming, allowed) = decodeBackup(text);
    final have = {for (final r in rules) r.pattern};
    final fresh = {
      for (final r in incoming)
        if (!have.contains(r.pattern)) r.pattern: r,
    }.values.toList();
    if (!pro && fresh.isNotEmpty && rules.length + fresh.length > freeRules) {
      throw ProRequired();
    }
    await db.merge(fresh, allowed);
    await _reload();
    return fresh.length;
  }

  /// Quy tắc đang bật sẽ chặn số này, hoặc null. Dùng cho màn hình thử số.
  Rule? ruleFor(String number) {
    if (!enabled || whitelist.contains(normalizePhone(number))) return null;
    final hits = _all.where((r) => r.batTat && r.matches(number)).toList()
      ..sort((a, b) => b.prefix.length.compareTo(a.prefix.length));
    return hits.firstOrNull;
  }
}
