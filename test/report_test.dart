import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ruinspam/services/auth.dart';
import 'package:ruinspam/services/report.dart';

class FakeTokens implements IdTokenSource {
  FakeTokens([this.token = 'tok']);

  String? token;
  int signOuts = 0;

  @override
  Future<String?> idToken() async => token;

  @override
  Future<void> signOut() async => signOuts++;
}

void main() {
  late List<http.Request> sent;
  setUp(() => sent = []);

  http.Client serve(int code) {
    return MockClient((r) async {
      sent.add(r);
      return http.Response('{"ok":true}', code);
    });
  }

  test('gửi số đã chuẩn hoá kèm token', () async {
    final c = ReportClient(FakeTokens(), client: serve(200));
    final r = await c.report('+84 877 123 456', nguon: ReportClient.tuCuocGoi);
    expect(r.ok, isTrue);
    expect(sent.single.headers['Authorization'], 'Bearer tok');
    final body = jsonDecode(sent.single.body) as Map;
    expect(body['so'], '0877123456');
    expect(body['nguon'], 'cuoc_goi');
    expect(body['phan_bien'], isFalse);
  });

  test('chưa đăng nhập thì không gọi mạng', () async {
    final c = ReportClient(FakeTokens(null), client: serve(200));
    final r = await c.report('0877123456', nguon: ReportClient.nhapTay);
    expect(r.error, ReportError.chuaDangNhap);
    expect(sent, isEmpty);
  });

  test('vượt hạn mức thì báo đúng lý do', () async {
    final c = ReportClient(FakeTokens(), client: serve(429));
    final r = await c.report('0877123456', nguon: ReportClient.nhapTay);
    expect(r.error, ReportError.quaHanMuc);
  });

  test('lỗi mạng không ném ra ngoài', () async {
    final c = ReportClient(
      FakeTokens(),
      client: MockClient((_) async => throw Exception('mang')),
    );
    final r = await c.report('0877123456', nguon: ReportClient.nhapTay);
    expect(r.error, ReportError.mang);
  });

  test('phản biện gửi cờ phan_bien', () async {
    final c = ReportClient(FakeTokens(), client: serve(200));
    await c.report(
      '0877123456',
      nguon: ReportClient.tuCuocGoi,
      phanBien: true,
    );
    expect((jsonDecode(sent.single.body) as Map)['phan_bien'], isTrue);
  });

  test('xoá tài khoản thì đăng xuất luôn', () async {
    final tokens = FakeTokens();
    final c = ReportClient(tokens, client: serve(200));
    expect((await c.deleteAccount()).ok, isTrue);
    expect(tokens.signOuts, 1);
    expect(sent.single.url.path, endsWith('delete_account'));
  });
}
