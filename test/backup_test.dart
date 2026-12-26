import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/data/app_db.dart';
import 'package:ruinspam/models/backup.dart';
import 'package:ruinspam/models/caller.dart';
import 'package:ruinspam/models/rule.dart';
import 'package:ruinspam/services/auth.dart';
import 'package:ruinspam/services/backup.dart';
import 'package:ruinspam/services/report.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'auth_test.dart' show jwt;
import 'helpers.dart';

/// Firestore giả, chỉ đủ cho batchGet và commit, giữ được điều kiện ghi.
class FakeServer {
  final docs = <String, (Map<String, Object?>, int)>{};
  int _clock = 0;
  int commits = 0;
  bool down = false;

  String? get backup {
    final d = docs['sao_luu/u1']?.$1['du_lieu'] as Map?;
    return d?['stringValue'] as String?;
  }

  set backup(String? data) => docs['sao_luu/u1'] = (
    {
      'du_lieu': {'stringValue': data},
    },
    ++_clock,
  );

  late final client = MockClient((r) async {
    if (down) return http.Response('{}', 503);
    if (r.url.host.contains('identitytoolkit')) {
      return _ok({
        'email': 'a@b.vn',
        'idToken': jwt('u1'),
        'refreshToken': 'r',
        'expiresIn': '3600',
      });
    }
    final body = jsonDecode(r.body) as Map;
    if (r.url.path.endsWith(':batchGet')) {
      final d = docs[_id(body['documents'][0] as String)];
      return _ok([
        {
          'readTime': '2026-12-27T00:00:00Z',
          if (d != null) 'found': {'fields': d.$1, 'updateTime': 't${d.$2}'},
        },
      ]);
    }
    if (r.url.path.endsWith(':runQuery')) return _ok([{}]);
    commits++;
    final w = (body['writes'] as List).single as Map;
    if (w['delete'] case final String name) {
      docs.remove(_id(name));
      return _ok({
        'writeResults': [{}],
      });
    }
    final u = w['update'] as Map;
    final id = _id(u['name'] as String);
    final now = docs[id]?.$2;
    switch (w['currentDocument']) {
      case {'exists': false} when now != null:
        return http.Response('{}', 409);
      case {'updateTime': final String t} when t != 't$now':
        return http.Response('{}', 400);
    }
    docs[id] = ((u['fields'] as Map).cast(), ++_clock);
    return _ok({
      'writeResults': [
        {'updateTime': 't$_clock'},
      ],
    });
  });

  static String _id(String name) => name.split('/documents/').last;
  static http.Response _ok(Object o) =>
      http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
}

void main() {
  late FakeServer server;
  late FakeNative native;
  late Directory dir;
  var phones = 0;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('ruinspam');
    server = FakeServer();
    native = FakeNative();
  });

  tearDown(() => dir.deleteSync(recursive: true));

  /// Một máy vừa cài app. Gọi lần nữa là máy khác, hoặc cài lại.
  Future<AppState> phone() async {
    sqfliteFfiInit();
    // DB trong bộ nhớ thì mọi máy dùng chung một bản.
    final db = await AppDb.open(
      factory: databaseFactoryFfi,
      path: '${dir.path}/${phones++}.db',
    );
    final auth = AuthClient(
      load: () async => null,
      save: (_) async {},
      apiKey: 'k',
      client: server.client,
    );
    final s = AppState(
      db,
      native,
      presetRepo(),
      auth: auth,
      reportClient: ReportClient(auth, client: server.client),
      backupClient: BackupClient(auth, client: server.client),
    );
    addTearDown(db.db.close);
    addTearDown(s.dispose);
    await s.init();
    return s;
  }

  Future<BackupResult> signIn(AppState s) => s.signIn('a@b.vn', 'matkhau123');
  Future<void> addRule(AppState s, String prefix) => s.saveRule(
    Rule(
      prefix: prefix,
      soChuSoX: 10 - prefix.length,
      ngayTao: DateTime(2026, 1, int.parse(prefix.substring(2))),
    ),
  );
  List<String> prefixes(AppState s) =>
      [for (final r in s.rules) r.prefix]..sort();

  /// Máy cũ đã đăng ký, có đủ thứ và đã sao lưu.
  Future<AppState> oldPhone() async {
    final s = await phone();
    await s.signUp('a@b.vn', 'matkhau123');
    await addRule(s, '0868');
    await s.block('0911222333');
    await s.allow('0988777666');
    await s.allow('0988777667');
    await s.saveCaller(
      Caller(so: '0901234567', ten: 'Cô Lan', loai: 'giao_hang'),
    );
    await s.setPreset(s.presets.sets.first, true);
    await s.setTrusted(true);
    await s.setSkipCallLog(true);
    await s.setSuggest(true);
    await s.setAppearance('toi');
    await s.db.addLog(BlockEntry('0933333333', DateTime.now(), '0933*'));
    await s.syncBackup();
    return s;
  }

  test('cài lại rồi đăng nhập thì có lại mọi thứ, trừ nhật ký', () async {
    final old = await oldPhone();
    expect(server.backup, isNot(contains('0933333333')));

    final s = await phone();
    expect(await signIn(s), BackupResult.daKhoiPhuc);
    expect(prefixes(s), ['0868']);
    expect(s.rules.single.ngayTao, old.rules.single.ngayTao);
    expect(s.blockedNumbers, ['0911222333']);
    expect(s.whitelist, old.whitelist);
    expect(
      (s.callers.single.ten, s.callers.single.loai),
      ('Cô Lan', 'giao_hang'),
    );
    expect(s.presetOn(s.presets.sets.first), isTrue);
    expect(s.ruleFor('0899123456'), isNotNull);
    expect(s.trusts('0911111111'), isTrue);
    expect((s.skipCallLog, s.suggest, s.appearance), (true, true, 'toi'));
    expect(s.onboarded, isFalse);
    // Đã đồng ý từ lần trước nên không hỏi lại, và sao lưu chạy tiếp.
    expect((s.consented, s.backupOn), (true, true));
    await addRule(s, '0869');
    await s.syncBackup();
    expect(server.backup, contains('0869'));
  });

  test('từ chối quyền thông báo thì tắt gợi ý vừa khôi phục', () async {
    await oldPhone();
    native.notifications = false;
    final s = await phone();
    await signIn(s);
    expect(s.suggest, isFalse);
  });

  test('chưa đồng ý chính sách hiện tại thì không gửi gì lên', () async {
    final s = await phone();
    await addRule(s, '0868');
    expect(await signIn(s), BackupResult.khongDoi);
    expect((s.backupOn, server.commits), (false, 0));
    await s.recordConsent();
    await s.syncBackup();
    expect(server.backup, contains('0868'));
  });

  test('máy đã có quy tắc: gộp hai bên, cái trên máy thắng', () async {
    await oldPhone();
    final s = await phone();
    await addRule(s, '0870');
    await s.allow('0911222333');
    await s.saveCaller(Caller(so: '0901234567', ten: 'Tên mới'));
    await signIn(s);
    expect(prefixes(s), ['0868', '0870']);
    expect(s.blockedNumbers, isEmpty);
    expect(s.whitelist, contains('0911222333'));
    expect(s.callers.single.ten, 'Tên mới');
    expect(server.backup, contains('0870'));
  });

  test('máy khác vừa ghi thì gộp chứ không đè mất', () async {
    final a = await oldPhone();
    final b = await phone();
    await signIn(b);
    await addRule(b, '0869');
    await b.syncBackup();
    await addRule(a, '0870');
    expect(await a.syncBackup(), BackupResult.daKhoiPhuc);
    expect(prefixes(a), ['0868', '0869', '0870']);
    expect(Backup.parse(server.backup!).rules, hasLength(4));
  });

  test('xoá quy tắc trên một máy thì bản sao lưu cũng mất', () async {
    final s = await oldPhone();
    await s.deleteRule(s.rules.single);
    await s.syncBackup();
    final moi = await phone();
    await signIn(moi);
    expect(moi.rules, isEmpty);
  });

  test('không có gì mới thì mở lại app không ghi lại', () async {
    final s = await oldPhone();
    final before = server.commits;
    await s.resume();
    await s.syncBackup();
    expect(server.commits, before);
  });

  test('mất mạng: giữ nguyên máy, mở lại app thì gửi bù', () async {
    final s = await oldPhone();
    server.down = true;
    await addRule(s, '0869');
    expect(await s.syncBackup(), BackupResult.loi);
    expect((s.backupFailed, prefixes(s).length), (true, 2));
    server.down = false;
    await s.resume();
    expect(s.backupFailed, isFalse);
    expect(server.backup, contains('0869'));
  });

  test('hết Pro: khôi phục đủ quy tắc nhưng chỉ bật phần miễn phí', () async {
    final old = await phone();
    await old.signUp('a@b.vn', 'matkhau123');
    await old.unlockPro();
    for (final p in ['0861', '0862', '0863', '0864', '0865']) {
      await addRule(old, p);
    }
    for (final p in old.presets.sets) {
      await old.setPreset(p, true);
    }
    await old.syncBackup();

    int on(AppState s) => s.rules.where((r) => r.batTat).length;
    int sets(AppState s) => s.presets.sets.where(s.presetOn).length;
    // Qua hai lần cài lại, để chắc trạng thái tắt không bị ghi đè lên.
    for (var i = 0; i < 2; i++) {
      final s = await phone();
      await signIn(s);
      expect(
        (s.pro, s.rules.length, on(s), sets(s)),
        (false, 5, AppState.freeRules, AppState.freePresets),
      );
      if (i == 0) continue;
      await s.unlockPro();
      expect((on(s), sets(s)), (5, 2));
    }
  });

  test('tắt sao lưu thì xoá bản trên server, máy khác không gửi lại', () async {
    final a = await oldPhone();
    final b = await phone();
    await signIn(b);
    await a.setBackup(false);
    expect((server.backup, a.backupOn), (null, false));
    expect(a.rules, isNotEmpty);
    await addRule(b, '0869');
    await b.syncBackup();
    expect((server.backup, b.backupOn), (null, false));
    await b.setBackup(true);
    expect(server.backup, contains('0869'));
  });

  test('chưa xoá được bản trên server thì không báo là đã tắt', () async {
    final s = await oldPhone();
    server.down = true;
    await expectLater(s.setBackup(false), throwsA(anything));
    expect(s.backupOn, isTrue);
  });

  test('xoá tài khoản thì xoá cả bản sao lưu', () async {
    final s = await oldPhone();
    expect((await s.deleteAccount('matkhau123')).ok, isTrue);
    expect((server.backup, s.email), (null, null));
    expect(s.rules, isNotEmpty);
  });

  test('bản do app mới hơn ghi thì để yên', () async {
    server.backup = '{"v":2}';
    final s = await phone();
    await s.db.setSetting('dong_y', '${ReportClient.banDongY} a@b.vn');
    await s.init();
    await addRule(s, '0868');
    expect(await signIn(s), BackupResult.loi);
    expect(server.backup, '{"v":2}');
  });

  test('bỏ qua mục hỏng trong bản sao lưu', () {
    final b = Backup.parse(
      jsonEncode({
        'v': 1,
        'quy_tac': [
          {'prefix': 1},
          'x',
          Rule(
            prefix: '0868',
            soChuSoX: 6,
            nguon: 'preset:a',
            ngayTao: DateTime(2026),
          ).toMap(),
          Rule(prefix: '0869', soChuSoX: 6, ngayTao: DateTime(2026)).toMap(),
        ],
        'cho_phep': [1, '', '0911222333'],
        'ten': [
          {'so': '0911', 'ten': null, 'loai': null},
        ],
        'cai_dat': {'pro': '1', 'session': 'x', 'enabled': '0', 'suggest': 1},
      }),
    );
    expect(b.rules.single.prefix, '0869');
    expect(b.whitelist, ['0911222333']);
    expect(b.callers, isEmpty);
    expect(b.settings, {'enabled': '0'});
    expect(() => Backup.parse('[]'), throwsFormatException);
  });
}
