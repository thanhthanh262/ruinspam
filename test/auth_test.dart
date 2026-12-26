import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ruinspam/services/auth.dart';

String jwt(String uid, {bool verified = false}) {
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({})}.${part({'sub': uid, 'email_verified': verified})}.x';
}

void main() {
  late List<http.Request> sent;
  String? saved;
  setUp(() {
    sent = [];
    saved = null;
  });

  AuthClient client(
    http.Response Function(http.Request) reply, {
    String apiKey = 'k',
  }) => AuthClient(
    load: () async => saved,
    save: (s) async => saved = s,
    apiKey: apiKey,
    client: MockClient((r) async {
      sent.add(r);
      return reply(r);
    }),
  );

  http.Response session({String expires = '3600'}) => http.Response(
    jsonEncode({
      'email': 'a@b.vn',
      'idToken': jwt('u1'),
      'refreshToken': 'r1',
      'expiresIn': expires,
    }),
    200,
  );
  http.Response refreshed() => http.Response(
    jsonEncode({
      'id_token': jwt('u1', verified: true),
      'refresh_token': 'r2',
      'expires_in': '3600',
    }),
    200,
  );
  http.Response error(String message) => http.Response(
    jsonEncode({
      'error': {'message': message},
    }),
    400,
  );
  Matcher fails(AuthError e) =>
      throwsA(isA<AuthException>().having((x) => x.error, 'error', e));

  test('đăng nhập rồi mở lại app vẫn còn phiên, không lưu mật khẩu', () async {
    await client((_) => session()).signIn(' a@b.vn ', 'matkhau123');
    expect(sent.single.url.path, '/v1/accounts:signInWithPassword');
    expect((jsonDecode(sent.single.body) as Map)['email'], 'a@b.vn');
    expect(saved, isNot(contains('matkhau123')));

    final c = client((_) => refreshed());
    await c.restore();
    expect(c.email, 'a@b.vn');
    final t = await c.token();
    expect((t!.uid, t.verified), ('u1', true));
    expect(saved, contains('r2'));
  });

  test('tạo tài khoản thì gửi luôn email xác minh', () async {
    await client((_) => session()).signUp('a@b.vn', 'matkhau123');
    expect(sent.map((r) => r.url.path), [
      '/v1/accounts:signUp',
      '/v1/accounts:sendOobCode',
    ]);
  });

  test('gửi email xác minh hỏng thì tài khoản vẫn tạo được', () async {
    final c = client(
      (r) => r.url.path.endsWith('signUp')
          ? session()
          : error('TOO_MANY_ATTEMPTS_TRY_LATER'),
    );
    await c.signUp('a@b.vn', 'matkhau123');
    expect(c.email, 'a@b.vn');
  });

  test('mật khẩu ngắn thì không gọi mạng', () async {
    final c = client((_) => session());
    await expectLater(
      c.signUp('a@b.vn', '1234567'),
      fails(AuthError.matKhauYeu),
    );
    expect(sent, isEmpty);
  });

  test('dịch mã lỗi của Firebase', () async {
    for (final (m, e) in [
      ('EMAIL_EXISTS', AuthError.emailDaDung),
      ('WEAK_PASSWORD : Password should be longer', AuthError.matKhauYeu),
      ('INVALID_LOGIN_CREDENTIALS', AuthError.saiThongTin),
      ('LA_HOAC', AuthError.khac),
    ]) {
      await expectLater(
        client((_) => error(m)).signIn('a@b.vn', 'matkhau123'),
        fails(e),
      );
    }
  });

  test('chưa điền API key thì nói rõ là chưa bật', () async {
    final c = client((_) => session(), apiKey: '');
    await expectLater(c.signIn('a@b.vn', 'x'), fails(AuthError.chuaCauHinh));
    expect(sent, isEmpty);
  });

  test('token còn hạn thì dùng lại, hết hạn thì lấy mới', () async {
    final con = client((_) => session());
    await con.signIn('a@b.vn', 'x');
    await con.token();
    expect(sent, hasLength(1));

    sent.clear();
    final het = client(
      (r) => r.url.path.endsWith('token') ? refreshed() : session(expires: '0'),
    );
    await het.signIn('a@b.vn', 'x');
    expect((await het.token())!.verified, isTrue);
    expect(sent, hasLength(2));
  });

  test('phiên bị huỷ thì tự đăng xuất, mất mạng thì không', () async {
    saved = jsonEncode({'email': 'a@b.vn', 'refresh': 'r'});
    final mat = client((_) => throw Exception('mang'));
    await mat.restore();
    await expectLater(mat.token(), fails(AuthError.mang));
    expect(mat.email, 'a@b.vn');

    final huy = client((_) => error('TOKEN_EXPIRED'));
    await huy.restore();
    expect(await huy.token(), isNull);
    expect(huy.email, isNull);
    expect(saved, '');
  });

  test('đổi mật khẩu: hỏi lại mật khẩu cũ rồi giữ phiên mới', () async {
    final c = client(
      (r) => r.url.path.endsWith('update')
          ? http.Response(
              jsonEncode({
                'idToken': jwt('u1', verified: true),
                'refreshToken': 'r-moi',
                'expiresIn': '3600',
              }),
              200,
            )
          : session(),
    );
    await c.signIn('a@b.vn', 'cu');
    sent.clear();
    await c.changePassword('cu', 'matkhaumoi');
    expect(sent.map((r) => r.url.path), [
      '/v1/accounts:signInWithPassword',
      '/v1/accounts:update',
    ]);
    expect((jsonDecode(sent.first.body) as Map)['password'], 'cu');
    expect((jsonDecode(sent.last.body) as Map)['password'], 'matkhaumoi');
    expect(c.email, 'a@b.vn');
    expect(saved, contains('r-moi'));
    expect(saved, isNot(contains('matkhaumoi')));
  });

  test('sai mật khẩu cũ thì không đổi và vẫn đăng nhập', () async {
    var sai = false;
    final c = client(
      (_) => sai ? error('INVALID_LOGIN_CREDENTIALS') : session(),
    );
    await c.signIn('a@b.vn', 'cu');
    sai = true;
    sent.clear();
    await expectLater(
      c.changePassword('nham', 'matkhaumoi'),
      fails(AuthError.saiThongTin),
    );
    expect(sent.single.url.path, '/v1/accounts:signInWithPassword');
    expect(c.email, 'a@b.vn');

    sent.clear();
    await expectLater(
      c.changePassword('cu', 'ngan'),
      fails(AuthError.matKhauYeu),
    );
    expect(sent, isEmpty);
  });

  test('quên mật khẩu không để lộ email nào có tài khoản', () async {
    await client((_) => error('EMAIL_NOT_FOUND')).sendPasswordReset('a@b.vn');
  });
}
