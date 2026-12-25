import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/data/app_db.dart';
import 'package:ruinspam/data/backup.dart';
import 'package:ruinspam/data/presets.dart';
import 'package:ruinspam/models/caller.dart';
import 'package:ruinspam/models/org.dart';
import 'package:ruinspam/models/rule.dart';

import 'helpers.dart';

Rule rule(String p, int x) =>
    Rule(prefix: p, soChuSoX: x, ngayTao: DateTime(2026));

void main() {
  late AppDb db;
  late FakeNative native;
  setUp(() async {
    db = await memoryDb();
    native = FakeNative();
  });
  tearDown(() => db.db.close());

  Future<AppState> start() async {
    final s = AppState(db, native, presetRepo());
    await s.init();
    return s;
  }

  group('Thuê bao Pro', () {
    Future<AppState> proState() async {
      final s = await start();
      await s.unlockPro();
      for (final p in ['0861', '0862', '0863', '0864', '0865']) {
        await s.saveRule(rule(p, 6));
      }
      for (final p in s.presets.sets) {
        await s.setPreset(p, true);
      }
      return s;
    }

    int on(AppState s) => s.rules.where((r) => r.batTat).length;

    test('hết hạn thì tắt phần vượt mức, gia hạn thì bật lại', () async {
      final s = await proState();
      await s.syncPro(false);
      expect((s.pro, s.rules.length, on(s)), (false, 5, 3));
      expect(s.presets.sets.where(s.presetOn), hasLength(1));
      expect(s.ruleFor('0888123456'), isNull);

      final locked = s.rules.firstWhere((r) => !r.batTat);
      await expectLater(
        s.saveRule(locked.copyWith(batTat: true)),
        throwsA(isA<ProRequired>()),
      );
      // Tắt một quy tắc khác thì có chỗ để bật quy tắc này.
      final first = s.rules.firstWhere((r) => r.batTat);
      await s.saveRule(first.copyWith(batTat: false));
      await s.saveRule(locked.copyWith(batTat: true));
      expect(on(s), 3);

      await s.syncPro(true);
      expect((s.pro, on(s)), (true, 4));
      expect(s.presets.sets.where(s.presetOn), hasLength(2));
      expect(s.ruleFor('0888123456'), isNotNull);
    });

    test('không hỏi được Play thì giữ Pro tối đa 14 ngày', () async {
      final s = await proState();
      await s.syncPro(null);
      expect(s.pro, isTrue);
      final old = DateTime.now().subtract(const Duration(days: 15));
      await db.setSetting('pro_checked', '${old.millisecondsSinceEpoch}');
      await s.syncPro(null);
      expect(s.pro, isFalse);
    });

    test('bản miễn phí có nhiều quy tắc từ bản cũ không bị đụng tới', () async {
      native.old = (true, ['0861', '0862', '0863', '0864']);
      final s = await start();
      await s.syncPro(false);
      expect(on(s), 4);
      final r = s.rules.first;
      await s.saveRule(r.copyWith(batTat: false));
      await s.saveRule(r.copyWith(batTat: true));
      expect(on(s), 4);
    });
  });

  group('SQLite', () {
    test('thêm, sửa, xoá quy tắc', () async {
      final id = await db.saveRule(rule('0868', 6));
      var r = (await db.rules()).single;
      expect((r.id, r.pattern), (id, '0868xxxxxx'));
      await db.saveRule(r.copyWith(batTat: false));
      r = (await db.rules()).single;
      expect(r.batTat, isFalse);
      await db.deleteRule(id);
      expect(await db.rules(), isEmpty);
    });

    test('nhật ký cũ hơn 90 ngày bị dọn', () async {
      final now = DateTime(2026, 12, 21);
      for (final days in [0, 89, 91, 200]) {
        await db.addLog(
          BlockEntry(
            '0868123456',
            now.subtract(Duration(days: days)),
            '0868xxxxxx',
          ),
        );
      }
      expect(await db.pruneLog(now), 2);
      expect(await db.log(), hasLength(2));
    });

    test('xoá nhật ký xoá cả phần chẩn đoán', () async {
      await db.addLog(BlockEntry('0868123456', DateTime(2026), '0868xxxxxx'));
      await db.db.insert('seen_log', {'so': '0912345678', 'thoi_gian': 0});
      await db.clearLog();
      expect(await db.log(), isEmpty);
      expect(await db.seen(), isEmpty);
    });

    test('thống kê theo tuần bắt đầu thứ Hai', () async {
      final now = DateTime(2026, 12, 23); // thứ Tư
      for (final (d, p) in [
        (DateTime(2026, 12, 21), '08*'), // thứ Hai, tuần này
        (DateTime(2026, 12, 20, 23, 59), '08*'), // Chủ nhật, tuần trước
        (DateTime(2026, 12, 23), '07*'),
      ]) {
        await db.addLog(BlockEntry('0', d, p));
      }
      final w = await db.weekly(now);
      expect(w, hasLength(8));
      expect(w.last, (DateTime(2026, 12, 21), 2));
      expect(w[6], (DateTime(2026, 12, 14), 1));
      expect(await db.topRules(), [('08*', 2), ('07*', 1)]);
    });
  });

  group('AppState', () {
    test('nhập dữ liệu bản Kotlin cũ đúng một lần', () async {
      native.old = (false, ['07', '024', '+1', '0868']);
      final s = await start();
      expect(s.rules.map((r) => r.pattern).toSet(), {
        '07*',
        '024*',
        '+1*',
        '0868*',
      });
      expect(s.enabled, isFalse);
      await s.deleteRule(s.rules.first);
      expect((await start()).rules, hasLength(3));
    });

    test('bản Free tối đa 3 quy tắc và 1 bộ; Pro không giới hạn', () async {
      final s = await start();
      for (final p in ['0868', '0869', '0867']) {
        await s.saveRule(rule(p, 6));
      }
      await expectLater(
        s.saveRule(rule('0866', 6)),
        throwsA(isA<ProRequired>()),
      );
      await s.saveRule(s.rules.first.copyWith(batTat: false)); // sửa vẫn được
      final [a, b] = s.presets.sets;
      await s.setPreset(a, true);
      await expectLater(s.setPreset(b, true), throwsA(isA<ProRequired>()));
      await s.unlockPro();
      await s.setPreset(b, true);
      await s.saveRule(rule('0866', 6));
      expect(s.rules, hasLength(4));
    });

    test('bộ dựng sẵn bật/tắt không lẫn vào quy tắc của người dùng', () async {
      final s = await start();
      final a = s.presets.sets.first;
      await s.setPreset(a, true);
      expect(s.presetOn(a), isTrue);
      expect(s.rules, isEmpty);
      expect(s.ruleFor('0899123456')?.pattern, '0899xxxxxx');
      await s.setPreset(a, false);
      expect(s.ruleFor('0899123456'), isNull);
    });

    test(
      'bộ số uy tín thắng quy tắc theo dải, thua quy tắc đích danh',
      () async {
        final s = await start();
        s.presets = PresetFile.parse(
          File('assets/presets.json').readAsStringSync(),
        );
        const so = '02473000000';
        await s.saveRule(
          Rule(prefix: '024', soChuSoX: 8, ngayTao: DateTime(2026)),
        );
        expect(s.ruleFor(so), isNotNull);
        await s.setTrusted(true);
        expect(s.trustedOn, isTrue);
        expect(s.ruleFor(so), isNull);
        expect(s.ruleFor('02473000001'), isNotNull);
        expect(s.whitelist, isEmpty);
        await s.saveRule(
          Rule(prefix: so, soChuSoX: 0, ngayTao: DateTime(2026)),
        );
        expect(s.ruleFor(so)?.prefix, so);
        await s.setTrusted(false);
        expect(await db.trusted(), isEmpty);
      },
    );

    test('bộ số uy tín đang bật được thay khi có version mới', () async {
      await db.setSetting('trusted_on', '1');
      await db.replaceTrusted(['0999999999']);
      await start();
      expect(await db.trusted(), {'0911111111'});
    });

    test(
      'mọi số uy tín có trong kho tổ chức đã công bố và không bị nêu là giả',
      () {
        final f = PresetFile.parse(
          File('assets/presets.json').readAsStringSync(),
        );
        final orgs = OrgFile.parse(
          File('site/to-chuc/to-chuc.json').readAsStringSync(),
        );
        expect(f.trusted.numbers, hasLength(100));
        for (final n in f.trusted.numbers) {
          expect(orgs.find(n)?.chieu, OrgNumber.goiRa, reason: n);
          expect(orgs.findFake(n), isNull, reason: n);
        }
      },
    );

    test('bộ đang bật được áp dụng lại khi có version mới', () async {
      await db.setSetting('preset_on:a', '1');
      await db.setSetting('preset_on:da-xoa', '1');
      await db.replaceSource('preset:da-xoa', [
        Rule(
          prefix: '0777',
          soChuSoX: 6,
          nguon: 'preset:da-xoa',
          ngayTao: DateTime(2026),
        ),
      ]);
      final s = await start();
      expect(s.ruleFor('0899123456'), isNotNull);
      expect(s.ruleFor('0777123456'), isNull);
    });

    test('danh sách cho phép thắng quy tắc, và service được báo', () async {
      final s = await start();
      await s.saveRule(rule('0868', 6));
      final before = native.reloads;
      await s.allow('+84868123456');
      expect(native.reloads, greaterThan(before));
      expect(s.ruleFor('0868123456'), isNull);
      expect(s.ruleFor('0868123457'), isNotNull);
    });

    test('từ chối quyền thông báo thì gợi ý vẫn tắt', () async {
      native.notifications = false;
      final s = await start();
      expect(await s.setSuggest(true), isFalse);
      expect(s.suggest, isFalse);
    });

    test('nhập sao lưu: bỏ trùng và tôn trọng giới hạn Free', () async {
      final s = await start();
      await s.saveRule(rule('0868', 6));
      final text = encodeBackup(
        [rule('0868', 6), rule('0869', 6)],
        ['0912345678'],
      );
      expect(await s.importBackup(text), 1);
      expect(await s.importBackup(text), 0);
      expect(s.whitelist, ['0912345678']);
      final many = encodeBackup([rule('0861', 6), rule('0862', 6)], const []);
      await expectLater(s.importBackup(many), throwsA(isA<ProRequired>()));
      expect(s.rules, hasLength(2));
    });
  });

  group('Tên tự đặt', () {
    late AppState s;
    setUp(() async {
      s = AppState(db, native, presetRepo());
      await s.init();
    });

    test('lưu, tra bằng dạng +84, bỏ trống thì xoá', () async {
      await s.saveCaller(Caller(so: '+84 877 123 456', ten: ' Chị Lan '));
      expect(s.callerOf('0877123456')!.ten, 'Chị Lan');
      expect(s.callerOf('+84877123456')!.ten, 'Chị Lan');
      await s.saveCaller(Caller(so: '0877123456', ten: '  '));
      expect(s.callers, isEmpty);
    });

    test('báo lại khi không được phép hiện thông báo', () async {
      native.notifications = false;
      expect(await s.saveCaller(Caller(so: '0877123456', ten: 'A')), isFalse);
      expect(s.callers, hasLength(1));
    });

    test('nhập bản sao lưu không đè tên đang có', () async {
      await s.saveCaller(Caller(so: '0877123456', ten: 'Mới'));
      await s.importBackup(
        encodeBackup(const [], const [], [
          Caller(so: '0877123456', ten: 'Cũ'),
          Caller(so: '0877123457', loai: 'benh_vien'),
        ]),
      );
      expect(s.callerOf('0877123456')!.ten, 'Mới');
      expect(s.callerOf('0877123457')!.loai, 'benh_vien');
    });
  });

  group('Sao lưu', () {
    test('xuất rồi nhập giữ nguyên', () {
      final (rules, allowed, callers) = decodeBackup(
        encodeBackup(
          [rule('0868', 6), rule('+224', Rule.anyLength)],
          ['0912345678'],
          [Caller(so: '0877123456', ten: 'Chị Lan', loai: 'giao_hang')],
        ),
      );
      expect(rules.map((r) => r.pattern), ['0868xxxxxx', '+224*']);
      expect(allowed, ['0912345678']);
      expect(callers.single.ten, 'Chị Lan');
      expect(callers.single.loai, 'giao_hang');
    });

    test('bản sao lưu cũ chưa có tên vẫn nhập được', () {
      final (_, _, callers) = decodeBackup(
        '{"app":"ruinspam","schema":1,"whitelist":[],"rules":[]}',
      );
      expect(callers, isEmpty);
    });

    const bad = {
      'loại lạ': (
        '{"app":"ruinspam","schema":1,"whitelist":[],"rules":[],'
            '"callers":[{"so":"0877123456","ten":"","loai":"bia"}]}',
        BackupError.corrupt,
      ),
      'không phải JSON': ('xyz', BackupError.notBackup),
      'JSON của app khác': ('{"app":"khac"}', BackupError.notBackup),
      'version mới hơn': (
        '{"app":"ruinspam","schema":99}',
        BackupError.newerVersion,
      ),
      'thiếu schema': ('{"app":"ruinspam"}', BackupError.corrupt),
      'thiếu rules': ('{"app":"ruinspam","schema":1}', BackupError.corrupt),
      'quy tắc chặn mọi số': (
        '{"app":"ruinspam","schema":1,"whitelist":[],"rules":[{"prefix":"0","x":-1,'
            '"chanGoi":true,"chanSMS":false,"batTat":true,"ngayTao":0}]}',
        BackupError.corrupt,
      ),
    };
    for (final e in bad.entries) {
      test(e.key, () {
        expect(
          () => decodeBackup(e.value.$1),
          throwsA(
            isA<BackupException>().having((x) => x.error, 'error', e.value.$2),
          ),
        );
      });
    }
  });

  group('Cập nhật bộ dựng sẵn', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('ruinspam'));
    tearDown(() => dir.deleteSync(recursive: true));

    PresetRepository repo(
      String body, {
      String? hash,
      int version = 3,
      int status = 200,
    }) {
      final bytes = utf8.encode(body);
      return PresetRepository(
        cacheDir: dir.path,
        loadAsset: () async => presetsJson,
        client: MockClient(
          (r) async => r.url.path.endsWith('manifest.json')
              ? http.Response(
                  jsonEncode({
                    'version': version,
                    'sha256': hash ?? '${sha256.convert(bytes)}',
                  }),
                  status,
                )
              : http.Response.bytes(bytes, 200),
        ),
      );
    }

    final v3 = presetsJson.replaceFirst('"version":2', '"version":3');

    test('tải bản mới và dùng lại từ cache khi offline', () async {
      expect((await repo(v3).update(2))?.version, 3);
      expect((await presetRepo(dir.path).load()).version, 3);
    });
    test(
      'không có bản mới',
      () async => expect(await repo(v3).update(3), isNull),
    );
    test('sai hash thì từ chối, không ghi cache', () async {
      await expectLater(
        repo(v3, hash: '0' * 64).update(2),
        throwsFormatException,
      );
      expect((await presetRepo(dir.path).load()).version, 2);
    });
    test(
      'lỗi mạng',
      () => expectLater(
        repo(v3, status: 404).update(2),
        throwsA(isA<HttpException>()),
      ),
    );
    test('cache hỏng thì dùng bản kèm app', () async {
      File('${dir.path}/presets.json').writeAsStringSync('{hỏng');
      expect((await presetRepo(dir.path).load()).version, 2);
    });
    test('file kèm app đúng schema', () {
      final f = PresetFile.parse(
        File('assets/presets.json').readAsStringSync(),
      );
      expect(f.sets, isNotEmpty);
    });
  });
}
