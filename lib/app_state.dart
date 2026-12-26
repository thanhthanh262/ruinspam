import 'package:flutter/foundation.dart';

import 'data/app_db.dart';
import 'data/community.dart';
import 'data/org.dart';
import 'data/presets.dart';
import 'models/call_plan.dart';
import 'models/caller.dart';
import 'models/community.dart';
import 'models/org.dart';
import 'models/phone.dart';
import 'models/rule.dart';
import 'models/trang_trang.dart';
import 'services/auth.dart';
import 'services/call_directory.dart';
import 'services/native.dart';
import 'services/report.dart';

/// Người dùng bản Free vượt giới hạn; giao diện mở paywall.
class ProRequired implements Exception {}

class AppState extends ChangeNotifier {
  AppState(
    this.db,
    this.native,
    this.presetRepo, {
    this.communityRepo,
    this.orgRepo,
    this.loadTrangTrang,
    this.reportClient,
    this.auth,
    this.communityOn = true,
    this.directory,
    this.callerNames,
  });

  static const freeRules = 3;
  static const freePresets = 1;

  /// Không hỏi được Google Play quá lâu thì coi như Pro đã hết hạn.
  static const proOffline = Duration(days: 14);

  final AppDb db;
  final Native native;
  final PresetRepository presetRepo;

  /// null trong test và khi chưa cấu hình: kho cộng đồng là thứ có cũng tốt,
  /// không có thì app vẫn chặn theo quy tắc như thường.
  final CommunityRepository? communityRepo;
  final OrgRepository? orgRepo;
  final Future<String> Function()? loadTrangTrang;
  final ReportClient? reportClient;
  final AuthClient? auth;

  /// Tắt thì app không có tài khoản, báo cáo hay kho cộng đồng.
  final bool communityOn;

  /// Chỉ có trên iPhone: danh sách số nạp sẵn thay cho service của Android.
  final CallDirectory? directory;

  /// Chữ hiện khi có cuộc gọi, theo số. Chỉ cần khi có [directory].
  final Map<String, String> Function(
    Iterable<Caller>,
    Iterable<CommunityNumber>,
    Iterable<CommunityKind>,
  )?
  callerNames;

  /// iOS không cho app biết cuộc gọi nào đã tới hay đã bị chặn.
  bool get hasCallLog => directory == null;

  List<Rule> _all = [];
  List<String> whitelist = [];

  /// Các số trong bộ số uy tín, rỗng khi bộ đang tắt.
  Set<String> _trusted = {};
  List<BlockEntry> log = [];

  /// Mọi cuộc gọi đến gần đây mà hệ thống đưa cho app, kể cả không bị chặn.
  /// Trên iPhone là các số người dùng tự chia sẻ tới.
  List<SeenEntry> recent = [];
  List<Caller> callers = [];
  Map<String, String> _settings = {};
  PresetFile presets = const PresetFile(0, []);
  RoleStatus role = RoleStatus.missing;
  int communityCount = 0;

  /// Đầu số tổ chức đã công bố. Rỗng (version 0) khi máy chưa tải được lần nào.
  OrgFile orgs = OrgFile.empty();

  /// Được hiện tên đè lên màn hình cuộc gọi. Không được thì dùng thông báo.
  bool overlay = false;

  List<Rule> get rules =>
      _all.where((r) => r.nguon == Rule.manual).toList(growable: false);

  /// Các số bị chặn riêng, mới nhất trước. Không tính vào [freeRules].
  List<String> get blockedNumbers => [
    for (final r in _all)
      if (r.nguon == Rule.single) r.prefix,
  ];
  bool get enabled => _settings['enabled'] != '0';
  bool get skipCallLog => _settings['skip_call_log'] == '1';
  bool get suggest => _settings['suggest'] == '1';
  bool get onboarded => _settings['onboarded'] == '1';
  bool get pro => _settings['pro'] == '1';

  /// Xem quy tắc dạng danh sách thay cho lưới.
  bool get rulesAsList => _settings['rules_list'] == '1';
  bool get canAddRule => pro || rules.length < freeRules;

  /// Email đang đăng nhập, null nếu chưa.
  String? get email => auth?.email;

  bool get trustedOn => (_settings['trusted_on'] ?? '0') != '0';

  bool presetOn(PresetSet s) => (_settings[_key(s)] ?? '0') != '0';
  String _key(PresetSet s) => 'preset_on:${s.id}';

  Future<void> init() async {
    await auth?.restore();
    _settings = await db.settings();
    if (_settings['legacy_imported'] != '1') await _importLegacy();
    await db.pruneLog(DateTime.now());
    presets = await presetRepo.load();
    orgs = await orgRepo?.load() ?? orgs;
    await _applyPresets();
    await _reload();
  }

  /// Đọc lại những thứ có thể đổi lúc app ở nền: quyền và nhật ký.
  Future<void> resume() async {
    await directory?.resume();
    role = await native.roleStatus();
    overlay = await native.canOverlay();
    log = await db.log();
    recent = await db.seen();
    notifyListeners();
    await updateCommunity();
    await updateOrgs();
    await _askNotifications();
  }

  /// Xin quyền thông báo một lần, khi kho cộng đồng bắt đầu có số để cảnh báo.
  /// Thiếu quyền này thì từ Android 13 service không hiện được cảnh báo spam.
  Future<void> _askNotifications() async {
    if (communityCount == 0 || _settings['notif_asked'] == '1') return;
    // Ghi trước khi hỏi: đóng hộp thoại quyền làm app resume thêm lần nữa.
    _settings = {..._settings, 'notif_asked': '1'};
    await db.setSetting('notif_asked', '1');
    await native.requestNotifications();
  }

  /// Tải kho số cộng đồng, nhiều nhất một lần mỗi ngày trừ khi [force].
  /// Chỉ người đã đăng nhập có kho: đăng xuất thì xoá, vì từ đó máy không còn
  /// biết số nào đã được gỡ. Trả true nếu có bản mới. Lỗi bị nuốt: hỏng kho cộng đồng không được
  /// ảnh hưởng tới việc chặn.
  Future<bool> updateCommunity({bool force = false}) async {
    final repo = communityRepo;
    if (!communityOn || repo != null && email == null) {
      if (communityCount > 0) await _clearCommunity();
      return false;
    }
    if (repo == null) return false;
    final truoc = int.tryParse(_settings['community_checked'] ?? '') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - truoc < const Duration(days: 1).inMilliseconds) {
      return false;
    }
    try {
      final token = await repo.access();
      if (token == null) return false;
      await db.setSetting('community_checked', '$now');
      final cu = int.tryParse(_settings['community_version'] ?? '') ?? 0;
      final f = await repo.update(token, cu);
      if (f == null) return false;
      await db.replaceCommunity(f.numbers, f.kinds);
      await db.setSetting('community_version', '${f.version}');
      await _reload();
      await _askNotifications();
      return true;
    } catch (e) {
      debugPrint('$e');
      return false;
    }
  }

  Future<void> _clearCommunity() async {
    await db.replaceCommunity(const []);
    await db.setSetting('community_version', '0');
    await db.setSetting('community_checked', '0');
    await _reload();
  }

  Future<TrangTrangFile>? _trangTrang;

  /// Đọc một lần, lúc tra số đầu tiên: file khá lớn mà màn hình khác không cần.
  Future<TrangTrangFile> trangTrang() => _trangTrang ??= () async {
    try {
      final text = await loadTrangTrang?.call();
      return text == null ? TrangTrangFile.empty : TrangTrangFile.parse(text);
    } on FormatException catch (e) {
      debugPrint('$e');
      return TrangTrangFile.empty;
    }
  }();

  /// Tải kho đầu số tổ chức, nhiều nhất một lần mỗi ngày. Trả false nếu lỗi;
  /// lỗi thì lần mở app sau thử lại ngay, không đợi hết ngày.
  Future<bool> updateOrgs() async {
    final repo = orgRepo;
    if (repo == null) return false;
    final truoc = int.tryParse(_settings['org_checked'] ?? '') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (orgs.version > 0 &&
        now - truoc < const Duration(days: 1).inMilliseconds) {
      return true;
    }
    try {
      orgs = await repo.update(orgs.version) ?? orgs;
      await db.setSetting('org_checked', '$now');
      _settings = {..._settings, 'org_checked': '$now'};
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('$e');
      return false;
    }
  }

  /// Tên và loại người dùng đã ghi cho [number], null nếu chưa ghi.
  Caller? callerOf(String number) {
    final so = normalizePhone(number);
    return callers.where((c) => c.so == so).firstOrNull;
  }

  /// Lưu trên máy. Trả false nếu app không được hiện cả cửa sổ nổi lẫn thông
  /// báo, khi đó tên không hiện được lúc có cuộc gọi.
  Future<bool> saveCaller(Caller c) async {
    await db.saveCaller(c);
    await _reload();
    return c.isEmpty || await native.requestNotifications() || overlay;
  }

  /// Gửi báo cáo spam hoặc loại người gọi. Giao diện đọc [ReportResult.error] để báo lý do.
  Future<ReportResult> report(
    String number, {
    required String nguon,
    String nhan = CommunityNumber.nhanMacDinh,
    bool phanBien = false,
    String chiTiet = '',
  }) async {
    final c = reportClient;
    if (c == null) return const ReportResult(false, ReportError.mang);
    final r = await c.report(
      number,
      nguon: nguon,
      nhan: nhan,
      phanBien: phanBien,
      chiTiet: chiTiet,
    );
    // Phiên hết hạn thì AuthClient đã tự đăng xuất; vẽ lại cho khớp.
    if (r.error == ReportError.chuaDangNhap) notifyListeners();
    return r;
  }

  /// Người dùng đã đồng ý gửi email tới Firebase ở màn tạo tài khoản. Ném
  /// [AuthException] khi không được, giống [signIn].
  Future<void> signUp(String email, String password) async {
    await _auth((a) => a.signUp(email, password));
    // Ghi hỏng thì app hỏi lại trước lần báo cáo đầu tiên.
    await recordConsent();
  }

  Future<void> signIn(String email, String password) =>
      _auth((a) => a.signIn(email, password));

  Future<void> signOut() async {
    await _auth((a) => a.signOut());
    await _clearCommunity();
  }

  String get _consent => '${ReportClient.banDongY} $email';

  /// Tài khoản đang đăng nhập đã đồng ý với bản điều khoản hiện tại.
  bool get consented => _settings['dong_y'] == _consent;

  Future<ReportResult> recordConsent() async {
    final r =
        await reportClient?.recordConsent() ??
        const ReportResult(false, ReportError.mang);
    if (r.ok) {
      await db.setSetting('dong_y', _consent);
      _settings = {..._settings, 'dong_y': _consent};
    }
    if (r.error == ReportError.chuaDangNhap) notifyListeners();
    return r;
  }

  /// Google Play bắt buộc với app có đăng nhập. Hỏi lại mật khẩu vì Firebase
  /// chỉ cho xoá ngay sau khi đăng nhập. Báo cáo phải xoá trước: xoá tài khoản
  /// rồi thì không còn quyền xoá báo cáo nữa.
  Future<ReportResult> deleteAccount(String password) async {
    final c = reportClient;
    final e = email;
    if (c == null || e == null) {
      return const ReportResult(false, ReportError.chuaDangNhap);
    }
    await signIn(e, password);
    final r = await c.deleteReports();
    if (r.ok) {
      await _auth((a) => a.delete());
      await _clearCommunity();
    }
    return r;
  }

  Future<void> _auth(Future<void> Function(AuthClient) f) async {
    final a = auth;
    if (a == null) throw const AuthException(AuthError.chuaCauHinh);
    await f(a);
    notifyListeners();
  }

  Future<void> _importLegacy() async {
    final (enabled, prefixes) = await native.legacy();
    await db.addRules([
      for (final p in prefixes)
        Rule(prefix: p, soChuSoX: Rule.anyLength, ngayTao: DateTime.now()),
    ]);
    if (!enabled) await db.setSetting('enabled', '0');
    await db.setSetting('legacy_imported', '1');
  }

  Future<void> _reload() async {
    _all = await db.rules();
    whitelist = await db.whitelist();
    _trusted = await db.trusted();
    log = await db.log();
    recent = await db.seen();
    callers = await db.callers();
    _settings = await db.settings();
    communityCount = await db.communityCount();
    await _syncDirectory();
    role = await native.roleStatus();
    overlay = await native.canOverlay();
    await native.reload();
    notifyListeners();
  }

  /// Vì sao iPhone không chặn được [r] nếu lưu, null nếu được hoặc là Android.
  RuleGap? gapFor(Rule r) {
    if (directory == null || !r.batTat) return null;
    return CallPlan.of([
      ..._all.where((e) => e.batTat && e.chanGoi && e.id != r.id),
      r,
    ], const []).gaps[r.pattern];
  }

  Future<void> _syncDirectory() async {
    final d = directory;
    if (d == null) return;
    final active = _all.where((r) => r.batTat && r.chanGoi);
    await d.sync(
      CallPlan.of(enabled ? active : const [], [
        ...whitelist,
        ..._trusted.where(trusts),
      ]),
      callerNames?.call(
            callers,
            await db.communityNumbers(),
            await db.communityKinds(),
          ) ??
          const {},
    );
  }

  Future<void> saveRule(Rule r) async {
    if (r.id == null && !canAddRule || _overFree(r)) throw ProRequired();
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

  /// Nhớ số người dùng chia sẻ từ app Điện thoại của iPhone.
  Future<void> addShared(String number) async {
    await db.addSeen(number, DateTime.now());
    recent = await db.seen();
    notifyListeners();
  }

  /// Chặn đúng một số. Thắng danh sách cho phép, bộ số uy tín, và không phụ
  /// thuộc quy tắc nào khác: xoá quy tắc thì số này vẫn bị chặn.
  Future<void> block(String number) async {
    await db.block(number);
    await _reload();
  }

  Future<void> unblock(String number) async {
    await db.unblock(number);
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

  /// Chỉ là cách hiển thị nên không cần báo service đọc lại quy tắc.
  Future<void> setRulesAsList(bool v) async {
    _settings = {..._settings, 'rules_list': v ? '1' : '0'};
    notifyListeners();
    await db.setSetting('rules_list', v ? '1' : '0');
  }

  /// `sang`, `toi`, hoặc rỗng là theo cài đặt của máy.
  String get appearance => _settings['giao_dien'] ?? '';
  Future<void> setAppearance(String v) async {
    _settings = {..._settings, 'giao_dien': v};
    notifyListeners();
    await db.setSetting('giao_dien', v);
  }

  Future<void> setEnabled(bool v) => _set('enabled', v);
  Future<void> setSkipCallLog(bool v) => _set('skip_call_log', v);
  Future<void> finishOnboarding() => _set('onboarded', true);

  /// Ghi nhận thuê bao còn hiệu lực. Bật lại những gì [_lockPro] đã tắt.
  Future<void> unlockPro() async {
    await db.setSetting('pro_checked', '${_now()}');
    if (pro) return;
    final off = _proOff;
    for (final r in _all.where((r) => off.contains('${r.id}'))) {
      await db.saveRule(r.copyWith(batTat: true));
    }
    for (final s in presets.sets.where((s) => off.contains(_key(s)))) {
      await db.replaceSource(s.source, s.rules);
      await db.setSetting(_key(s), '${presets.version}');
    }
    await db.setSetting('pro_off', '');
    await _set('pro', true);
  }

  /// Khớp trạng thái Pro với Google Play. [active] là null khi không hỏi được
  /// Play: giữ nguyên Pro tối đa [proOffline] kể từ lần hỏi được gần nhất.
  Future<void> syncPro(bool? active) async {
    if (active == true) return unlockPro();
    if (!pro) return;
    if (active == null) {
      final last = int.tryParse((await db.settings())['pro_checked'] ?? '');
      if (last == null) {
        await db.setSetting('pro_checked', '${_now()}');
        return;
      }
      if (_now() - last < proOffline.inMilliseconds) return;
    }
    await _lockPro();
  }

  /// Hết Pro: tắt phần vượt mức miễn phí chứ không xoá, và nhớ lại để bật khi
  /// người dùng gia hạn.
  Future<void> _lockPro() async {
    final rulesOff = rules.where((r) => r.batTat).skip(freeRules).toList();
    final presetsOff = presets.sets.where(presetOn).skip(freePresets).toList();
    final off = [
      for (final r in rulesOff) '${r.id}',
      for (final s in presetsOff) _key(s),
    ];
    for (final r in rulesOff) {
      await db.saveRule(r.copyWith(batTat: false));
    }
    for (final s in presetsOff) {
      await db.replaceSource(s.source, const []);
      await db.setSetting(_key(s), '0');
    }
    await db.setSetting('pro_off', off.join(','));
    await _set('pro', false);
  }

  Set<String> get _proOff => (_settings['pro_off'] ?? '').split(',').toSet();

  /// Quy tắc bị tắt vì hết Pro chỉ bật lại được khi còn chỗ miễn phí. Không áp
  /// cho quy tắc khác: người nâng cấp từ bản cũ có thể đang có nhiều hơn mức đó.
  bool _overFree(Rule r) =>
      !pro &&
      r.batTat &&
      _proOff.contains('${r.id}') &&
      rules.where((e) => e.batTat && e.id != r.id).length >= freeRules;

  int _now() => DateTime.now().millisecondsSinceEpoch;

  /// false nếu người dùng từ chối quyền thông báo.
  Future<bool> setSuggest(bool v) async {
    if (v && !await native.requestNotifications()) return false;
    await _set('suggest', v);
    return true;
  }

  Future<void> requestRole() async {
    role = await native.requestRole();
    overlay = await native.canOverlay();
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

  /// Bộ số uy tín chỉ bớt chặn nên miễn phí, không tính vào [freePresets].
  Future<void> setTrusted(bool on) async {
    await db.replaceTrusted(on ? presets.trusted.numbers : const []);
    await db.setSetting('trusted_on', on ? '${presets.version}' : '0');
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
    final settings = await db.settings();
    final trusted = settings['trusted_on'] ?? '0';
    if (trusted != '0' && trusted != '${presets.version}') {
      await db.replaceTrusted(presets.trusted.numbers);
      await db.setSetting('trusted_on', '${presets.version}');
    }
    for (final e in settings.entries) {
      if (!e.key.startsWith('preset_on:') || e.value == '0') continue;
      if (e.value == '${presets.version}') continue;
      final id = e.key.substring('preset_on:'.length);
      final s = byId[id];
      await db.replaceSource('preset:$id', s?.rules ?? const []);
      await db.setSetting(e.key, s == null ? '0' : '${presets.version}');
    }
  }

  /// Số được bộ số uy tín miễn chặn. Người dùng đã chặn đích danh số này thì ý
  /// của họ thắng. Phải khớp với RuleStore.check.
  bool trusts(String number) {
    final n = normalizePhone(number);
    return _trusted.contains(n) &&
        !_all.any((r) => r.batTat && r.prefix == n && r.matches(n));
  }

  /// Quy tắc đang bật sẽ chặn số này, hoặc null. Dùng cho màn hình thử số.
  Rule? ruleFor(String number) {
    if (!enabled || whitelist.contains(normalizePhone(number))) return null;
    if (trusts(number)) return null;
    final hits = _all.where((r) => r.batTat && r.matches(number)).toList()
      ..sort((a, b) => b.prefix.length.compareTo(a.prefix.length));
    return hits.firstOrNull;
  }
}
