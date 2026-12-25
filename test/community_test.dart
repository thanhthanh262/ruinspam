import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/data/app_db.dart';
import 'package:ruinspam/data/community.dart';
import 'package:ruinspam/models/community.dart';
import 'package:ruinspam/services/auth.dart';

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

/// Firestore giả: document kho/cong_dong chứa [text], null là chưa có.
http.Client serve(String? text, [List<http.Request>? sent]) =>
    MockClient((r) async {
      sent?.add(r);
      if (text == null) return http.Response('{}', 404);
      final field = r.url.queryParameters['mask.fieldPaths'];
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'fields': {
              field: field == 'version'
                  ? {'integerValue': '${jsonDecode(text)['version']}'}
                  : {'stringValue': text},
            },
          }),
        ),
        200,
      );
    });

class Tokens implements TokenSource {
  Tokens({this.signedIn = true, this.verified = true});
  final bool signedIn, verified;
  @override
  Future<AuthToken?> token({bool refresh = false}) async =>
      signedIn ? AuthToken('tok', 'u1', verified: verified) : null;
}

/// Đã đăng nhập, không bao giờ gọi mạng.
AuthClient signedIn() => AuthClient(
  load: () async => jsonEncode({'refresh': 'r', 'email': 'a@b.vn'}),
  save: (_) async {},
  client: MockClient((_) async => http.Response('{}', 500)),
);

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
    const token = AuthToken('tok', 'u1', verified: true);

    test('chỉ người đã xác minh email mới đọc được', () async {
      Future<AuthToken?> access(Tokens t) => CommunityRepository(t).access();
      expect(await access(Tokens(signedIn: false)), isNull);
      expect(await access(Tokens(verified: false)), isNull);
      expect(await access(Tokens()), isNotNull);
    });

    test('version không đổi thì không tải kho', () async {
      final sent = <http.Request>[];
      final repo = CommunityRepository(Tokens(), client: serve(body(), sent));
      expect(await repo.update(token, 2), isNull);
      expect(sent, hasLength(1));
      expect(sent.single.headers['Authorization'], 'Bearer tok');
      expect((await repo.update(token, 1))!.numbers.single.so, '0877123456');
    });

    test('chưa có kho thì trả null, bị từ chối thì ném lỗi', () async {
      final trong = CommunityRepository(Tokens(), client: serve(null));
      expect(await trong.update(token, 0), isNull);
      final cam = CommunityRepository(
        Tokens(),
        client: MockClient((_) async => http.Response('{}', 403)),
      );
      await expectLater(cam.update(token, 0), throwsA(isA<HttpException>()));
    });

    test('đăng nhập thì có kho, đăng xuất thì xoá sạch', () async {
      final db = await memoryDb();
      addTearDown(db.db.close);
      final native = FakeNative()..notifications = false;
      final sent = <http.Request>[];
      Future<AppState> start(AuthClient? auth) async {
        final s = AppState(
          db,
          native,
          presetRepo(),
          communityRepo: CommunityRepository(
            Tokens(),
            client: serve(body(), sent),
          ),
          auth: auth,
        );
        await s.init();
        return s;
      }

      // Chưa đăng nhập: không gọi mạng, chưa có gì để cảnh báo nên chưa hỏi.
      await (await start(null)).resume();
      expect(sent, isEmpty);
      expect(native.notificationRequests, 0);

      final s = await start(signedIn());
      await s.resume();
      expect(s.communityCount, 1);
      expect(native.notificationRequests, 1);
      // Bị từ chối thì không hỏi lại, kể cả sau khi mở lại app.
      await s.resume();
      expect(native.notificationRequests, 1);

      await s.signOut();
      expect(s.communityCount, 0);
      // Phiên hết hạn chứ không bấm đăng xuất: lần mở sau cũng xoá.
      await db.replaceCommunity(CommunityFile.parse(body()).numbers);
      await (await start(null)).resume();
      expect(await db.communityCount(), 0);
      // Đăng nhập lại thì tải được ngay, không đợi hết ngày.
      final lai = await start(signedIn());
      await lai.resume();
      expect(lai.communityCount, 1);
    });
  });
}
