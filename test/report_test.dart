import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ruinspam/services/auth.dart';
import 'package:ruinspam/services/report.dart';

class FakeTokens implements TokenSource {
  FakeTokens({this.signedIn = true, this.verified = true, this.after = true});

  final bool signedIn;
  final bool verified;

  /// Trạng thái xác minh trong token lấy mới.
  final bool after;

  @override
  Future<AuthToken?> token({bool refresh = false}) async => signedIn
      ? AuthToken('tok', 'u1', verified: refresh ? after : verified)
      : null;
}

void main() {
  late List<http.Request> sent;
  setUp(() => sent = []);

  /// [account] là bản ghi hạn mức (số đã báo, lúc bắt đầu tính), giờ server
  /// luôn là 12h ngày 2/1/2026.
  http.Client serve({(int, String)? account, int commit = 200}) =>
      MockClient((r) async {
        sent.add(r);
        if (r.url.path.endsWith(':commit')) return http.Response('{}', commit);
        return http.Response(
          jsonEncode([
            {
              'readTime': '2026-01-02T12:00:00Z',
              if (account case (final dem, final moc))
                'found': {
                  'fields': {
                    'dem': {'integerValue': '$dem'},
                    'moc': {'timestampValue': moc},
                  },
                }
              else
                'missing': 'x',
            },
          ]),
          200,
        );
      });

  Future<ReportResult> report(TokenSource t, http.Client c) =>
      ReportClient(t, client: c).report('+84 877 123 456', nguon: 'cuoc_goi');
  List<Object?> writes() => (jsonDecode(sent.last.body) as Map)['writes'];
  Map<Object?, Object?> counter() =>
      ((writes().first as Map)['update'] as Map)['fields'] as Map;

  test('lần đầu: tạo bản ghi hạn mức cùng báo cáo đã chuẩn hoá số', () async {
    expect((await report(FakeTokens(), serve())).ok, isTrue);
    expect(sent.last.headers['Authorization'], 'Bearer tok');
    expect((writes().first as Map)['currentDocument'], {'exists': false});
    final doc = (writes().last as Map)['update'] as Map;
    expect(doc['name'], endsWith('/documents/reports/u1_0877123456'));
    expect((doc['fields'] as Map)['so'], {'stringValue': '0877123456'});
    expect((doc['fields'] as Map)['phan_bien'], {'booleanValue': false});
  });

  test('báo loại người gọi thì không tính là báo spam', () async {
    final c = ReportClient(FakeTokens(), client: serve());
    await c.report('0877123456', nguon: 'cuoc_goi', nhan: 'giao_hang');
    final doc = (writes().last as Map)['update'] as Map;
    expect((doc['fields'] as Map)['nhan'], {'stringValue': 'giao_hang'});
    expect((doc['fields'] as Map)['phan_bien'], {'booleanValue': true});
  });

  test('chi tiết chỉ gửi khi có chữ', () async {
    final c = ReportClient(FakeTokens(), client: serve());
    Future<Map> fields(String s) async {
      await c.report(
        '0877123456',
        nguon: 'cuoc_goi',
        nhan: 'loai_khac',
        chiTiet: s,
      );
      return ((writes().last as Map)['update'] as Map)['fields'] as Map;
    }

    expect((await fields(' Mời mua khoá học '))['chi_tiet'], {
      'stringValue': 'Mời mua khoá học',
    });
    final trong = await fields('  ');
    expect(trong.containsKey('chi_tiet'), isFalse);
    expect(trong['phan_bien'], {'booleanValue': true});
  });

  test('trong ngày thì tăng bộ đếm, sang ngày thì đếm lại', () async {
    await report(FakeTokens(), serve(account: (4, '2026-01-02T00:00:00Z')));
    expect(counter()['dem'], {'integerValue': '5'});
    await report(FakeTokens(), serve(account: (10, '2026-01-01T12:00:00Z')));
    expect(counter()['dem'], {'integerValue': '1'});
  });

  test('vượt hạn mức thì không ghi', () async {
    final c = serve(account: (10, '2026-01-02T00:00:00Z'));
    expect((await report(FakeTokens(), c)).error, ReportError.quaHanMuc);
    expect(sent, hasLength(1));
  });

  test('chưa đăng nhập hoặc chưa xác minh thì không gọi mạng', () async {
    var r = await report(FakeTokens(signedIn: false), serve());
    expect(r.error, ReportError.chuaDangNhap);
    r = await report(FakeTokens(verified: false, after: false), serve());
    expect(r.error, ReportError.chuaXacMinh);
    expect(sent, isEmpty);
  });

  test('vừa xác minh xong thì gửi được ngay', () async {
    expect((await report(FakeTokens(verified: false), serve())).ok, isTrue);
  });

  test('lỗi server và lỗi mạng không ném ra ngoài', () async {
    for (final (code, e) in [
      (403, ReportError.khongHopLe),
      (429, ReportError.mang),
      (503, ReportError.mang),
    ]) {
      expect((await report(FakeTokens(), serve(commit: code))).error, e);
    }
    final hong = MockClient((_) async => throw Exception('mang'));
    expect((await report(FakeTokens(), hong)).error, ReportError.mang);
  });
}
