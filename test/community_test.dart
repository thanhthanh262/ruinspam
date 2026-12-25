import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/data/app_db.dart';
import 'package:ruinspam/data/community.dart';
import 'package:ruinspam/models/community.dart';

import 'helpers.dart';

String body({
  int version = 2,
  int nguoiBao = 5,
  String nhan = 'quang_cao',
  String trangThai = 'spam',
  String so = '0877123456',
  int? cungNhan,
}) {
  return jsonEncode({
    'schema': 1,
    'version': version,
    'numbers': [
      {
        'so': so,
        'nguoi_bao': nguoiBao,
        'diem': 7.5,
        'trang_thai': trangThai,
        'nhan': nhan,
        'cap_nhat': 1766000000000,
        'cung_nhan': ?cungNhan,
      },
    ],
  });
}

http.Client serve(String text, {String? sha}) {
  final manifest = jsonEncode({
    'version': jsonDecode(text)['version'],
    'sha256': sha ?? sha256.convert(utf8.encode(text)).toString(),
  });
  return MockClient((r) async {
    final wantManifest = r.url.path.endsWith('manifest.json');
    return http.Response(wantManifest ? manifest : text, 200);
  });
}

void main() {
  group('đọc community.json', () {
    test('file hợp lệ', () {
      final f = CommunityFile.parse(body());
      expect(f.version, 2);
      expect(f.numbers.single.so, '0877123456');
      expect(f.numbers.single.laSpam, isTrue);
    });

    test('từ chối schema khác 1', () {
      expect(
        () => CommunityFile.parse('{"schema":2,"version":1,"numbers":[]}'),
        throwsFormatException,
      );
    });

    test('từ chối số chưa đủ người báo', () {
      expect(
        () => CommunityFile.parse(body(nguoiBao: 2)),
        throwsFormatException,
      );
    });

    test('từ chối nhãn lạ', () {
      expect(
        () => CommunityFile.parse(body(nhan: 'abc')),
        throwsFormatException,
      );
    });

    test('từ chối trạng thái lạ', () {
      expect(
        () => CommunityFile.parse(body(trangThai: 'chan')),
        throwsFormatException,
      );
    });

    test('chuẩn hoá +84 về dạng 0', () {
      final f = CommunityFile.parse(body(so: '+84877123456'));
      expect(f.numbers.single.so, '0877123456');
    });
  });

  group('loại người gọi', () {
    String withKinds(String kinds) =>
        '{"schema":1,"version":2,"numbers":[],"loai":[$kinds]}';

    test('đọc, bỏ qua loại chưa biết, ghi và tra được', () async {
      final f = CommunityFile.parse(
        withKinds(
          '{"so":"+84877123456","nguoi_bao":4,"loai":"giao_hang"},'
          '{"so":"0877123457","nguoi_bao":4,"loai":"loai_moi"}',
        ),
      );
      expect(f.kinds.single.so, '0877123456');
      final db = await memoryDb();
      addTearDown(db.db.close);
      await db.replaceCommunity(f.numbers, f.kinds);
      expect((await db.communityKind('0877123456'))!.loai, 'giao_hang');
      expect(await db.communityKind('0877123457'), isNull);
      expect(await db.communityCount(), 1);
    });

    test('từ chối loại chưa đủ người báo', () {
      expect(
        () => CommunityFile.parse(
          withKinds('{"so":"0877123456","nguoi_bao":2,"loai":"giao_hang"}'),
        ),
        throwsFormatException,
      );
    });
  });

  group('SQLite', () {
    late AppDb db;
    setUp(() async => db = await memoryDb());
    tearDown(() => db.db.close());

    test('ghi rồi tra được, kể cả khi số viết dạng +84', () async {
      await db.replaceCommunity(CommunityFile.parse(body()).numbers);
      expect(await db.communityCount(), 1);
      final hit = await db.community('+84877123456');
      expect(hit!.soNguoiBao, 5);
      expect(hit.nhan, 'quang_cao');
      expect(hit.laSpam, isTrue);
    });

    test('số người chọn cùng loại: ghi được, file cũ thì để trống', () async {
      await db.replaceCommunity(CommunityFile.parse(body(cungNhan: 2)).numbers);
      final it = await db.community('0877123456');
      expect((it!.cungNhan, it.quaBan), (2, false));
      await db.replaceCommunity(CommunityFile.parse(body()).numbers);
      final cu = await db.community('0877123456');
      expect((cu!.cungNhan, cu.quaBan), (null, true));
      for (final sai in [0, 6]) {
        expect(
          () => CommunityFile.parse(body(cungNhan: sai)),
          throwsFormatException,
        );
      }
    });

    test('số không có trong kho thì trả null', () async {
      await db.replaceCommunity(CommunityFile.parse(body()).numbers);
      expect(await db.community('0912345678'), isNull);
    });

    test('thay kho thì bản cũ bị xoá hết', () async {
      await db.replaceCommunity(CommunityFile.parse(body()).numbers);
      await db.replaceCommunity(
        CommunityFile.parse(body(so: '0888000111')).numbers,
      );
      expect(await db.communityCount(), 1);
      expect(await db.community('0877123456'), isNull);
    });
  });

  group('cập nhật kho', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('ruinspam'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('bỏ qua khi version không cao hơn bản đang có', () async {
      final repo = CommunityRepository(
        cacheDir: dir.path,
        client: serve(body(version: 2)),
      );
      expect(await repo.update(2), isNull);
    });

    test('từ chối và không ghi cache khi sha256 lệch', () async {
      final repo = CommunityRepository(
        cacheDir: dir.path,
        client: serve(body(), sha: 'sai'),
      );
      await expectLater(repo.update(1), throwsFormatException);
      expect((await repo.load()).numbers, isEmpty);
    });

    test('ghi cache khi hợp lệ, lần sau đọc lại được', () async {
      final repo = CommunityRepository(
        cacheDir: dir.path,
        client: serve(body()),
      );
      final f = await repo.update(1);
      expect(f!.numbers.single.so, '0877123456');
      expect((await repo.load()).version, 2);
    });

    test('cache hỏng thì coi như kho rỗng', () async {
      File('${dir.path}/community.json').writeAsStringSync('khong-phai-json');
      final repo = CommunityRepository(cacheDir: dir.path);
      expect((await repo.load()).numbers, isEmpty);
    });

    test('xin quyền thông báo một lần khi kho bắt đầu có số', () async {
      final db = await memoryDb();
      addTearDown(db.db.close);
      final native = FakeNative()..notifications = false;
      Future<AppState> start(CommunityRepository? repo) async {
        final s = AppState(db, native, presetRepo(), communityRepo: repo);
        await s.init();
        return s;
      }

      // Kho rỗng: chưa có gì để cảnh báo nên chưa hỏi.
      final trong = await start(null);
      await trong.resume();
      expect(native.notificationRequests, 0);

      final s = await start(
        CommunityRepository(cacheDir: dir.path, client: serve(body())),
      );
      await s.resume();
      expect(s.communityCount, 1);
      expect(native.notificationRequests, 1);

      // Bị từ chối thì không hỏi lại, kể cả sau khi mở lại app.
      await s.resume();
      await (await start(null)).resume();
      expect(native.notificationRequests, 1);
    });
  });
}
