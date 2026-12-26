import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'data/app_db.dart';
import 'data/community.dart';
import 'data/org.dart';
import 'data/presets.dart';
import 'models/backup.dart';
import 'models/caller.dart';
import 'models/community.dart';
import 'models/org.dart';
import 'models/phone.dart';
import 'models/rule.dart';
import 'models/trang_trang.dart';
import 'services/auth.dart';
import 'services/backup.dart';
import 'services/native.dart';
import 'services/pin.dart';
import 'services/report.dart';

/// Người dùng bản Free vượt giới hạn; giao diện mở paywall.
class ProRequired implements Exception {}

/// Kết quả một lượt đồng bộ với bản sao lưu.
enum BackupResult { khongDoi, daKhoiPhuc, loi }

class AppState extends ChangeNotifier {
  AppState(
    this.db,
    this.native,
    this.presetRepo, {
    this.communityRepo,
    this.orgRepo,
    this.loadTrangTrang,
    this.reportClient,
    this.backupClient,
    this.auth,
    this.communityOn = true,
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
  final BackupClient? backupClient;
  final AuthClient? auth;

  /// Tắt thì app không có tài khoản, báo cáo hay kho cộng đồng.
  final bool communityOn;

  List<Rule> _all = [];
  List<String> whitelist = [];

  /// Các số trong bộ số uy tín, rỗng khi bộ đang tắt.
  Set<String> _trusted = {};
  List<BlockEntry> log = [];

  /// Mọi cuộc gọi đến gần đây mà hệ thống đưa cho app, kể cả không bị chặn.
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

  /// Máy có vân tay hoặc khuôn mặt đã cài, dùng để mở khoá app được.
  bool canBiometric = false;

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
    _locked = hasPin;
    await db.pruneLog(DateTime.now());
    presets = await presetRepo.load();
    orgs = await orgRepo?.load() ?? orgs;
    await _applyPresets();
    await _reload();
  }

  /// Đọc lại những thứ có thể đổi lúc app ở nền: quyền và nhật ký.
  Future<void> resume() async {
    role = await native.roleStatus();
    overlay = await native.canOverlay();
    canBiometric = await native.canBiometric();
    log = await db.log();
    recent = await db.seen();
    notifyListeners();
    await updateCommunity();
    await updateOrgs();
    await _askNotifications();
    if (_backupDirty) await syncBackup();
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
    await unlock();
    // Ghi hỏng thì app hỏi lại trước lần báo cáo đầu tiên.
    await recordConsent();
  }

  /// Đăng nhập rồi lấy lại dữ liệu đã sao lưu của tài khoản này, nếu có.
  Future<BackupResult> signIn(String email, String password) async {
    await _auth((a) => a.signIn(email, password));
    await unlock();
    if (backupClient == null) return BackupResult.khongDoi;
    if (!consented &&
        await reportClient?.agreedVersion() == ReportClient.banDongY) {
      await _put('dong_y', _consent);
    }
    final r = await syncBackup();
    // Gợi ý chặn và tên người gọi cần quyền thông báo, mà quyền mất khi gỡ app.
    if (r == BackupResult.daKhoiPhuc &&
        (suggest || callers.isNotEmpty) &&
        !await native.requestNotifications() &&
        suggest) {
      await _set('suggest', false);
    }
    return r;
  }

  /// Ném [AuthException] khi không được, giống [signIn].
  Future<void> changePassword(String current, String password) =>
      _auth((a) => a.changePassword(current, password));

  Future<void> sendPasswordReset(String email) =>
      _auth((a) => a.sendPasswordReset(email));

  Future<void> signOut() async {
    _backupTimer?.cancel();
    await _auth((a) => a.signOut());
    backupFailed = false;
    await _forgetPin();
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
      await _put('dong_y', _consent);
      _backupSoon();
    }
    if (r.error == ReportError.chuaDangNhap) notifyListeners();
    return r;
  }

  /// Google Play bắt buộc với app có đăng nhập. Hỏi lại mật khẩu vì Firebase
  /// chỉ cho xoá ngay sau khi đăng nhập. Dữ liệu phải xoá trước: xoá tài khoản
  /// rồi thì không còn quyền xoá chúng nữa.
  Future<ReportResult> deleteAccount(String password) async {
    final c = reportClient;
    final e = email;
    if (c == null || e == null) {
      return const ReportResult(false, ReportError.chuaDangNhap);
    }
    await _auth((a) => a.signIn(e, password));
    final r = await c.deleteReports();
    if (!r.ok) return r;
    try {
      await setBackup(false);
    } catch (_) {
      return const ReportResult(false, ReportError.mang);
    }
    await _auth((a) => a.delete());
    // Để tài khoản tạo sau này trên máy được sao lưu như bình thường.
    await _put('sao_luu', '');
    await _forgetPin();
    await _clearCommunity();
    return r;
  }

  // ---- khoá app ----

  static const pinLength = 6;
  static const pinTries = 5;

  /// Rời app lâu hơn mức này thì phải mở khoá lại.
  static const lockAfter = Duration(minutes: 1);

  bool _locked = false;
  DateTime? _leftAt;

  /// Phải đăng nhập mới vào được app. Việc chặn cuộc gọi vẫn chạy vì service
  /// đọc thẳng SQLite, và quy tắc có sẵn trên máy được giữ nguyên.
  bool get needsSignIn => communityOn && auth != null && email == null;

  /// PIN gắn với tài khoản: tài khoản khác đăng nhập thì phải tạo PIN mới.
  bool get hasPin =>
      email != null && (_settings['pin'] ?? '').startsWith('$email ');
  bool get needsPin => communityOn && email != null && !hasPin;
  bool get locked => _locked && hasPin;
  bool get biometricOn =>
      canBiometric && hasPin && _settings['sinh_trac'] == '1';

  /// Hết lượt thì chỉ còn mở được bằng mật khẩu hoặc sinh trắc học.
  int get pinTriesLeft =>
      max(0, pinTries - (int.tryParse(_settings['pin_sai'] ?? '') ?? 0));

  Future<void> setPin(String pin) async {
    await _put('pin', '$email ${hashPin(pin)}');
    await _put('pin_sai', '0');
    notifyListeners();
  }

  /// Thử mã PIN. Hết lượt khi đang ở trong app thì khoá luôn.
  Future<bool> checkPin(String pin) async {
    if (!hasPin || pinTriesLeft == 0) return false;
    // Ghi lượt thử trước khi so: tắt app giữa chừng không được thêm lượt.
    await _put('pin_sai', '${pinTries - pinTriesLeft + 1}');
    final ok = matchesPin(pin, _settings['pin']!.substring(email!.length + 1));
    if (ok) await _put('pin_sai', '0');
    if (pinTriesLeft == 0) _locked = true;
    notifyListeners();
    return ok;
  }

  Future<void> setBiometric(bool on) async {
    await _put('sinh_trac', on ? '1' : '0');
    notifyListeners();
  }

  /// Kiểm mật khẩu của tài khoản đang đăng nhập. Ném [AuthException] nếu sai.
  Future<void> checkPassword(String password) =>
      _auth((a) => a.signIn(email!, password));

  Future<void> unlock() async {
    _locked = false;
    await _put('pin_sai', '0');
    notifyListeners();
  }

  void left() => _leftAt ??= DateTime.now();

  void returned() {
    final at = _leftAt;
    _leftAt = null;
    if (at == null) return;
    final away = DateTime.now().difference(at);
    // Âm nghĩa là đồng hồ máy bị vặn lùi.
    if (away >= lockAfter || away.isNegative) {
      _locked = true;
      notifyListeners();
    }
  }

  Future<void> _forgetPin() async {
    _locked = false;
    for (final k in ['pin', 'pin_sai', 'sinh_trac']) {
      await _put(k, '');
    }
    notifyListeners();
  }

  Future<void> _auth(Future<void> Function(AuthClient) f) async {
    final a = auth;
    if (a == null) throw const AuthException(AuthError.chuaCauHinh);
    await f(a);
    notifyListeners();
  }

  // ---- sao lưu theo tài khoản ----

  Timer? _backupTimer;
  Future<BackupResult>? _syncing;

  /// Lượt đồng bộ gần nhất bị lỗi. Tự thử lại khi mở app.
  bool backupFailed = false;

  /// Đang sao lưu lên tài khoản. Chưa đồng ý bản chính sách hiện tại thì chỉ
  /// lấy về chứ không gửi gì lên.
  bool get backupOn =>
      backupClient != null &&
      email != null &&
      consented &&
      _settings['sao_luu'] != '0';

  /// Lần gần nhất bản trên server khớp với máy, null nếu chưa lần nào.
  DateTime? get backupTime {
    final ms = int.tryParse(_settings['sao_luu_luc'] ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Có thay đổi chưa gửi. `sao_luu_goc` là dấu vân tay của lần khớp gần nhất.
  bool get _backupDirty =>
      backupFailed ||
      backupOn && _settings['sao_luu_goc'] != _digest(_backup.encode());

  static String _digest(String s) => '${sha256.convert(utf8.encode(s))}';

  Backup get _backup {
    final off = _proOff;
    return Backup(
      pro: pro || off.isNotEmpty,
      rules: [
        for (final r in _all)
          if (r.nguon == Rule.manual || r.nguon == Rule.single)
            r.copyWith(batTat: r.batTat || off.contains('${r.id}')),
      ],
      whitelist: whitelist,
      callers: callers,
      settings: {
        for (final MapEntry(key: k, value: v) in _settings.entries)
          if (Backup.keeps(k))
            k: !Backup.isPreset(k)
                ? v
                : v != '0' || off.contains(k)
                ? Backup.presetOn
                : '0',
      },
    );
  }

  /// Gộp các thay đổi liền nhau thành một lần gửi.
  void _backupSoon() {
    if (!backupOn) return;
    _backupTimer?.cancel();
    _backupTimer = Timer(const Duration(seconds: 3), () {
      if (_backupDirty) syncBackup();
    });
  }

  /// Bật thì gửi ngay. Tắt thì xoá bản trên server; ném lỗi nếu chưa xoá được,
  /// và khi đó vẫn coi là đang bật.
  Future<void> setBackup(bool on) async {
    if (on) {
      await _put('sao_luu', '1');
      notifyListeners();
      await syncBackup();
      return;
    }
    final before = _settings['sao_luu'] ?? '';
    // Tắt trước để lượt đang chạy không ghi lại sau khi đã xoá.
    await _put('sao_luu', '0');
    _backupTimer?.cancel();
    while (_syncing != null) {
      await _syncing;
    }
    try {
      await backupClient?.delete();
      await _forgetBackup();
    } catch (_) {
      await _put('sao_luu', before);
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> _forgetBackup() async {
    backupFailed = false;
    for (final k in ['sao_luu_ban', 'sao_luu_goc', 'sao_luu_luc']) {
      await _put(k, '');
    }
  }

  /// Lấy về phần máy chưa có, rồi gửi lên phần server chưa có. Không ném lỗi:
  /// hỏng sao lưu không được ảnh hưởng tới việc chặn.
  Future<BackupResult> syncBackup() async {
    // Chờ rồi chạy lượt mới, vì lượt đang chạy có thể chưa thấy thay đổi vừa rồi.
    while (_syncing != null) {
      await _syncing;
    }
    final run = _syncing = _sync();
    final r = await run;
    _syncing = null;
    notifyListeners();
    return r;
  }

  Future<BackupResult> _sync() async {
    final c = backupClient;
    final who = email;
    if (c == null || who == null) return BackupResult.khongDoi;
    var result = BackupResult.khongDoi;
    try {
      final remote = await c.load();
      if (email != who) return result;
      final known = _settings['sao_luu_ban'] ?? '';
      if (remote == null && known.startsWith('$who ')) {
        // Người dùng đã tắt sao lưu ở máy khác: đừng lặng lẽ gửi lên lại.
        await _forgetBackup();
        await _put('sao_luu', '0');
        return result;
      }
      // Máy mới cài, hoặc máy khác vừa ghi. Gộp trước khi ghi đè.
      if (remote != null && known != '$who ${remote.time}') {
        final before = _backup.encode();
        await _restore(Backup.parse(remote.data));
        if (_backup.encode() != before) result = BackupResult.daKhoiPhuc;
        await _put('sao_luu_ban', '$who ${remote.time}');
      }
      if (backupOn && email == who) {
        final data = _backup.encode();
        if (data != remote?.data) {
          final time = await c.save(data, replaces: remote?.time);
          if (email != who) return result;
          await _put('sao_luu_ban', '$who $time');
        }
        await _put('sao_luu_goc', _digest(data));
        await _put('sao_luu_luc', '${_now()}');
      }
      backupFailed = false;
      return result;
    } catch (e) {
      debugPrint('$e');
      backupFailed = email == who;
      return BackupResult.loi;
    }
  }

  Future<void> _restore(Backup b) async {
    int on(Iterable<Rule> all) =>
        all.where((r) => r.nguon == Rule.manual && r.batTat).length;
    // Bản sao lưu lúc còn Pro không được mở Pro cho máy đã hết hạn. Người có
    // sẵn nhiều quy tắc từ bản cũ thì giữ nguyên số lượng đó.
    final keep = b.pro ? freeRules : max(freeRules, max(on(_all), on(b.rules)));
    await db.restore(b);
    await _applyPresets();
    await _reload();
    if (!pro && (on(_all) > keep || _presetsOn.length > freePresets)) {
      await _lockPro(keep);
    }
  }

  /// Đổi một cài đặt mà service không cần biết.
  Future<void> _put(String key, String value) async {
    _settings = {..._settings, key: value};
    await db.setSetting(key, value);
  }

  @override
  void dispose() {
    _backupTimer?.cancel();
    super.dispose();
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
    role = await native.roleStatus();
    overlay = await native.canOverlay();
    canBiometric = await native.canBiometric();
    await native.reload();
    notifyListeners();
    _backupSoon();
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
    final saved = _put('rules_list', v ? '1' : '0');
    notifyListeners();
    await saved;
    _backupSoon();
  }

  /// `sang`, `toi`, hoặc rỗng là theo cài đặt của máy.
  String get appearance => _settings['giao_dien'] ?? '';
  Future<void> setAppearance(String v) async {
    final saved = _put('giao_dien', v);
    notifyListeners();
    await saved;
    _backupSoon();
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
  Future<void> _lockPro([int keepRules = freeRules]) async {
    final rulesOff = rules.where((r) => r.batTat).skip(keepRules).toList();
    final presetsOff = _presetsOn.skip(freePresets).toList();
    final off = {
      ..._proOff,
      for (final r in rulesOff) '${r.id}',
      for (final s in presetsOff) _key(s),
    };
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

  Set<String> get _proOff => {
    for (final k in (_settings['pro_off'] ?? '').split(','))
      if (k.isNotEmpty) k,
  };

  Iterable<PresetSet> get _presetsOn => presets.sets.where(presetOn);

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
    if (on && !pro && _presetsOn.length >= freePresets) {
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
