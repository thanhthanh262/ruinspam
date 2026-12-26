import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/data/org.dart';
import 'package:ruinspam/main.dart';
import 'package:ruinspam/models/caller.dart';
import 'package:ruinspam/models/community.dart';
import 'package:ruinspam/models/org.dart';
import 'package:ruinspam/models/rule.dart';
import 'package:ruinspam/models/trang_trang.dart';
import 'package:ruinspam/services/auth.dart';
import 'package:ruinspam/services/report.dart';
import 'package:ruinspam/ui/complaint_screen.dart';
import 'package:ruinspam/ui/guides.dart';

import 'helpers.dart';

Map<String, Object?> _org(
  String so,
  String ten,
  String chieu, {
  String nguon = 'to_chuc',
  String ngay = '2025-07-14',
}) => {
  'so': so,
  'ten': ten,
  'nganh': 'Ngân hàng',
  'chieu': chieu,
  'muc_dich': 'Chăm sóc khách hàng',
  'nguon': nguon,
  'ngay_nguon': ngay,
  'ngay_xem': '2026-12-24',
  'link': 'https://example.vn/$so',
  'ghi_chu': '',
};

Map<String, Object?> _fake(String so, String kieu) => {
  'so': so,
  'kieu': kieu,
  'mao_danh': 'Ngân hàng X',
  'nguon': 'Báo Y',
  'ngay_nguon': '',
  'link': 'https://example.vn/gia',
};

String _file({int version = 1, List<Object?>? giaDanh}) => jsonEncode({
  'schema': 1,
  'version': version,
  'nhom': [
    {
      'id': 'ngan-hang',
      'ten': 'Ngân hàng',
      'so': [
        _org('02473000001', 'Ngân hàng A', 'goi_ra'),
        _org('19001234', 'Ngân hàng B', 'goi_vao', nguon: 'x', ngay: '2018'),
      ],
    },
  ],
  'gia_danh': giaDanh ?? [_fake('19005555', 'so'), _fake('028777', 'dau_so')],
});

http.Client _serve(String body, {String? sha}) => MockClient(
  (r) async => r.url.path.endsWith('/to-chuc/manifest.json')
      ? http.Response(
          jsonEncode({
            'version': (jsonDecode(body) as Map)['version'],
            'sha256': sha ?? sha256.convert(utf8.encode(body)).toString(),
          }),
          200,
        )
      : http.Response.bytes(utf8.encode(body), 200),
);

/// Đã đăng nhập sẵn, ghi lại báo cáo cuối cùng thay vì gửi.
class FakeReports extends ReportClient {
  FakeReports([this.error]) : super(_signedIn());
  final ReportError? error;
  (String, String, String, bool, String)? last;
  int consents = 0;

  @override
  Future<ReportResult> recordConsent() async {
    consents++;
    return const ReportResult(true);
  }

  static AuthClient _signedIn() => AuthClient(
    load: () async => jsonEncode({'refresh': 'r', 'email': 'a@b.vn'}),
    save: (_) async {},
    client: MockClient((_) async => http.Response('{}', 500)),
  );

  @override
  Future<ReportResult> report(
    String number, {
    required String nguon,
    String nhan = 'khac',
    bool phanBien = false,
    String chiTiet = '',
  }) async {
    last = (number, nguon, nhan, phanBien, chiTiet);
    return ReportResult(error == null, error);
  }
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ruinspam'));
  tearDown(() => dir.deleteSync(recursive: true));

  group('kho đầu số tổ chức', () {
    test('đọc được đúng file đang phát hành', () {
      final text = File('site/to-chuc/to-chuc.json').readAsStringSync();
      final f = OrgFile.parse(text);
      final groups = (jsonDecode(text) as Map)['nhom'] as List;
      expect(
        f.count,
        groups.fold<int>(0, (s, g) => s + ((g as Map)['so'] as List).length),
      );
      expect(f.fakes, isNotEmpty);
    });

    test('tìm theo mọi cách viết số', () {
      final f = OrgFile.parse(_file());
      expect(f.find('+84 24 7300 0001')!.ten, 'Ngân hàng A');
      expect(f.find('02473000002'), isNull);
    });

    test('số giả danh: khớp cả số hoặc khớp đầu số', () {
      final f = OrgFile.parse(_file());
      expect(f.findFake('19005555'), isNotNull);
      expect(f.findFake('190055551'), isNull);
      expect(f.findFake('02877712345'), isNotNull);
    });

    test('từ chối file sai schema và đầu số giả danh rỗng', () {
      expect(() => OrgFile.parse('{"schema":2}'), throwsFormatException);
      expect(() => OrgFile.parse('{"schema":1}'), throwsFormatException);
      expect(
        () => OrgFile.parse(_file(giaDanh: [_fake('', 'dau_so')])),
        throwsFormatException,
      );
    });

    test('tải, cache, và không nhận bản lệch sha256', () async {
      final bad = OrgRepository(
        cacheDir: dir.path,
        client: _serve(_file(), sha: 'sai'),
      );
      await expectLater(bad.update(0), throwsFormatException);
      expect((await bad.load()).version, 0);

      final repo = OrgRepository(cacheDir: dir.path, client: _serve(_file()));
      expect((await repo.update(0))!.count, 2);
      expect((await repo.load()).count, 2);
      expect(await repo.update(1), isNull);
    });

    test(
      'tải hỏng thì lần sau thử lại ngay, tải được thì đợi một ngày',
      () async {
        final db = await memoryDb();
        addTearDown(db.db.close);
        var calls = 0;
        var online = false;
        final ok = _serve(_file());
        final state = AppState(
          db,
          FakeNative(),
          presetRepo(),
          orgRepo: OrgRepository(
            cacheDir: dir.path,
            client: MockClient((r) async {
              calls++;
              if (!online) throw const SocketException('mất mạng');
              return ok.get(r.url);
            }),
          ),
        );
        await state.init();
        expect(await state.updateOrgs(), isFalse);
        online = true;
        expect(await state.updateOrgs(), isTrue);
        expect(state.orgs.count, 2);
        final before = calls;
        expect(await state.updateOrgs(), isTrue);
        expect(calls, before);
      },
    );
  });

  // Repo công khai: dữ liệu thật chỉ được chèn lúc build bản thử.
  test('bộ Trang Trắng trong repo phải rỗng', () {
    final text = File('assets/trang-trang.json').readAsStringSync();
    expect(TrangTrangFile.parse(text).count, 0);
  });

  group('màn hình tra cứu', () {
    late AppState state;
    late FakeNative native;

    Future<void> settle(WidgetTester t) async {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();
    }

    Future<void> open(
      WidgetTester t, {
      bool orgs = true,
      FakeReports? reports,
    }) async {
      // Mặc định của flutter_test là 800x600, thấp hơn mọi điện thoại. Test a11y
      // đặt màn hình nhỏ trước khi gọi vào đây.
      if (t.view.physicalSize == const Size(2400, 1800)) {
        t.view.physicalSize = const Size(412, 915) * t.view.devicePixelRatio;
        addTearDown(t.view.reset);
      }

      final db = (await t.runAsync(memoryDb))!;
      addTearDown(db.db.close);
      native = FakeNative();
      state = AppState(
        db,
        native,
        presetRepo(),
        reportClient: reports,
        auth: reports?.tokens as AuthClient?,
        loadTrangTrang: () async =>
            '{"schema":1,"ngay_quet":"2026-12-24","loai":["làm phiền"],'
            '"so":{"0935000001":[7,0]}}',
      );
      await t.runAsync(() async {
        await state.init();
        if (state.needsPin) await state.setPin('135790');
        await state.finishOnboarding();
        if (orgs) state.orgs = OrgFile.parse(_file());
        await db.replaceCommunity([
          CommunityNumber(
            so: '0868123456',
            soNguoiBao: 5,
            diem: 7,
            trangThai: CommunityNumber.spam,
            nhan: 'lua_dao',
            capNhat: DateTime(2026),
          ),
        ]);
      });
      await t.pumpWidget(RuinSpamApp(state: state));
      await t.pumpAndSettle();
      await t.tap(find.text('Tra cứu'));
      await t.pumpAndSettle();
    }

    Future<void> search(WidgetTester t, String number) async {
      await t.enterText(find.byType(TextField), number);
      await t.testTextInput.receiveAction(TextInputAction.search);
      await settle(t);
    }

    testWidgets('số gọi ra của tổ chức: tên, nguồn, nhắc giả mạo', (t) async {
      await open(t);
      await search(t, '+84 24 7300 0001');
      expect(find.text('Ngân hàng A'), findsOneWidget);
      expect(find.textContaining('có thể bị làm giả'), findsOneWidget);
      expect(
        find.textContaining('Nguồn: tổ chức tự công bố, ngày 14/07/2025'),
        findsOneWidget,
      );
      expect(find.textContaining('không liên kết'), findsOneWidget);
      expect(find.text('Chưa có thông tin'), findsNothing);
      final source = find.text('Mở trang nguồn');
      await t.ensureVisible(source);
      await t.pumpAndSettle();
      await t.tap(source);
      await t.pump();
      expect(native.opened, 'https://example.vn/02473000001');
    });

    testWidgets('số chỉ để gọi vào thì cảnh báo nếu nó gọi đến', (t) async {
      await open(t);
      await search(t, '19001234');
      expect(find.textContaining('có thể là giả mạo'), findsOneWidget);
      expect(find.textContaining('bên thứ ba'), findsOneWidget);
      expect(find.textContaining('năm 2018'), findsOneWidget);
    });

    testWidgets('số giả danh và số bị báo spam', (t) async {
      await open(t);
      await search(t, '02877712345');
      expect(find.textContaining('giả danh Ngân hàng X'), findsOneWidget);
      await search(t, '0868123456');
      expect(find.text('Được 5 người dùng báo là Lừa đảo'), findsOneWidget);
      expect(find.textContaining('giả danh Ngân hàng X'), findsNothing);
    });

    testWidgets('tỉ lệ, mức bằng chứng và lần báo gần nhất', (t) async {
      await open(t);
      Future<void> show(int cungNhan, String trangThai, int days) async {
        await t.runAsync(
          () => state.db.replaceCommunity([
            CommunityNumber(
              so: '0868123456',
              soNguoiBao: 8,
              cungNhan: cungNhan,
              diem: 5,
              trangThai: trangThai,
              nhan: 'lua_dao',
              capNhat: DateTime.now().subtract(Duration(days: days, hours: 1)),
            ),
          ]),
        );
        await search(t, '0868123456');
      }

      await show(5, CommunityNumber.spam, 3);
      expect(find.text('Được 8 người dùng báo là Lừa đảo'), findsOneWidget);
      expect(find.textContaining('5 trong 8 người chọn'), findsOneWidget);
      expect(find.textContaining('Nhiều người báo'), findsOneWidget);
      expect(find.textContaining('3 ngày trước'), findsOneWidget);
      expect(find.textContaining('đã cũ'), findsNothing);

      // Đúng một nửa thì chưa được gọi là lừa đảo.
      await show(4, CommunityNumber.nghiNgo, 200);
      expect(find.text('Được 8 người dùng báo là làm phiền'), findsOneWidget);
      expect(find.textContaining('4 trong 8 người chọn'), findsOneWidget);
      expect(find.textContaining('Còn ít người báo'), findsOneWidget);
      expect(find.textContaining('đã cũ'), findsOneWidget);

      await show(8, CommunityNumber.nghiNgo, 0);
      expect(find.textContaining('trong 8 người'), findsNothing);
      expect(find.textContaining('24 giờ qua'), findsOneWidget);
    });

    testWidgets('số tổ chức bị báo: tên đứng trước, không gọi là lừa đảo', (
      t,
    ) async {
      await open(t);
      await t.runAsync(
        () => state.db.replaceCommunity([
          CommunityNumber(
            so: '02473000001',
            soNguoiBao: 5,
            diem: 7,
            trangThai: CommunityNumber.spam,
            nhan: 'lua_dao',
            capNhat: DateTime(2026),
          ),
        ]),
      );
      await search(t, '02473000001');
      final org = t.getTopLeft(find.text('Ngân hàng A')).dy;
      final reported = t.getTopLeft(find.textContaining('từng bị người')).dy;
      expect(org, lessThan(reported));
      expect(find.textContaining('Lừa đảo'), findsNothing);
      expect(find.textContaining('báo spam'), findsNothing);
    });

    Future<void> tapText(WidgetTester t, String text) async {
      await t.scrollUntilVisible(
        find.text(text),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.text(text));
      await t.pumpAndSettle();
      await t.tap(find.text(text));
      await settle(t);
    }

    Future<void> agree(WidgetTester t) async {
      await t.tap(find.byType(Checkbox));
      await t.pump();
      await t.tap(find.text('Đồng ý'));
      await settle(t);
    }

    testWidgets('không đồng ý thì không gửi gì', (t) async {
      final client = FakeReports();
      await open(t, reports: client);
      await search(t, '0868123456');
      await tapText(t, 'Số này bị báo sai?');
      await tapText(t, 'Tôi đã nghe máy, không phải cuộc gọi rác');
      await tapText(t, 'Gửi khiếu nại');
      await t.tap(find.text('Huỷ'));
      await settle(t);
      expect((client.consents, client.last), (0, null));
      expect(find.text('Chưa gửi khiếu nại.'), findsOneWidget);
    });

    testWidgets('khiếu nại: phiếu nặng chỉ khi máy từng nhận cuộc gọi', (
      t,
    ) async {
      final client = FakeReports();
      await open(t, reports: client);
      for (final (reason, called, nguon) in [
        ('Tôi đã nghe máy, không phải cuộc gọi rác', false, 'nhap_tay'),
        ('Tôi đã nghe máy, không phải cuộc gọi rác', true, 'cuoc_goi'),
      ]) {
        if (called) {
          await t.runAsync(() async {
            await state.db.db.insert('seen_log', {
              'so': '0868123456',
              'thoi_gian': DateTime.now().millisecondsSinceEpoch,
            });
            await state.resume();
          });
        }
        await search(t, '0868123456');
        await tapText(t, 'Số này bị báo sai?');
        await tapText(t, reason);
        await t.enterText(find.byType(TextField), 'gọi giao hàng');
        await tapText(t, 'Gửi khiếu nại');
        // Lần đầu phải tự tích ô đồng ý, các lần sau không hỏi nữa.
        if (!called) {
          expect(client.last, isNull);
          await t.tap(find.text('Đồng ý'));
          await settle(t);
          expect(client.consents, 0);
          await agree(t);
        }
        expect(client.consents, 1);
        expect(find.text('Đã nhận khiếu nại'), findsOneWidget);
        expect(client.last, (
          '0868123456',
          nguon,
          'khac',
          true,
          '$reason: gọi giao hàng',
        ));
        // Đợi dòng "Đã gửi" ở đáy màn hình tự tắt.
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        await t.tap(find.byIcon(Icons.arrow_back));
        await t.pumpAndSettle();
        await t.drag(find.byType(ListView).first, const Offset(0, 2000));
        await t.pumpAndSettle();
      }
    });

    testWidgets('khiếu nại lỗi mạng thì giữ nguyên điều đã nhập', (t) async {
      await open(t, reports: FakeReports(ReportError.mang));
      await search(t, '0868123456');
      await tapText(t, 'Số này bị báo sai?');
      await tapText(t, 'Tôi đã nghe máy, không phải cuộc gọi rác');
      await t.enterText(find.byType(TextField), 'mua sim tháng trước');
      await tapText(t, 'Gửi khiếu nại');
      await agree(t);
      expect(find.textContaining('kiểm tra mạng'), findsOneWidget);
      expect(find.text('mua sim tháng trước'), findsOneWidget);
      expect(find.text('Đã nhận khiếu nại'), findsNothing);
    });

    testWidgets('chủ số được chuyển sang email, không gửi phiếu trong app', (
      t,
    ) async {
      await open(t, reports: FakeReports());
      await search(t, '0868123456');
      await tapText(t, 'Số này bị báo sai?');
      for (final reason in ['Đây là số của tôi', 'Số này đã đổi chủ']) {
        await tapText(t, reason);
        expect(find.text('Gửi khiếu nại'), findsNothing);
        native.opened = null;
        await tapText(t, 'Gửi bằng chứng qua email');
        expect(native.opened, startsWith('mailto:'));
      }
    });

    testWidgets('chủ số gửi email, không có app email thì hiện địa chỉ', (
      t,
    ) async {
      await open(t);
      await search(t, '0912345678');
      expect(
        find.text('Số này bị báo sai?', skipOffstage: false),
        findsNothing,
      );
      await search(t, '0868123456');
      await tapText(t, 'Số này bị báo sai?');
      await tapText(t, validComplaint.title);
      expect(find.text(validComplaint.intro), findsOneWidget);
      await t.tap(find.byIcon(Icons.arrow_back));
      await t.pumpAndSettle();
      await tapText(t, 'Gửi bằng chứng qua email');
      final uri = Uri.parse(native.opened!);
      expect((uri.scheme, uri.path), ('mailto', contactEmail));
      expect(uri.queryParameters['subject'], 'Khiếu nại số 0868123456');
      expect(uri.queryParameters['body'], contains('VNeID'));
      // Luật cấm đặt sẵn mặc định đồng ý: người gửi phải tự gõ.
      expect(uri.queryParameters['body']!.trimRight(), endsWith('vào đây:'));
      // Nhiều app email hiện nguyên dấu + thay vì khoảng trắng.
      expect(native.opened, isNot(contains('+')));
      native.canOpenUrl = false;
      await tapText(t, 'Gửi bằng chứng qua email');
      expect(find.textContaining(contactEmail), findsOneWidget);
    });

    testWidgets('mở được mọi bài hướng dẫn, không cần mạng', (t) async {
      await open(t, orgs: false);
      for (final g in [...guides, howItWorks, validComplaint]) {
        await t.scrollUntilVisible(
          find.text(g.title),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(find.text(g.title));
        await t.pumpAndSettle();
        await t.tap(find.text(g.title));
        await t.pumpAndSettle();
        expect(find.text(g.intro), findsOneWidget);
        await t.tap(find.byIcon(Icons.arrow_back));
        await t.pumpAndSettle();
      }
    });

    testWidgets('không có dữ liệu thì không nói là an toàn', (t) async {
      await open(t);
      await search(t, '0912345678');
      expect(find.text('Chưa có thông tin'), findsOneWidget);
      expect(find.textContaining('không có nghĩa'), findsOneWidget);
      expect(find.textContaining('VinaPhone'), findsOneWidget);
      // Sửa số thì kết quả cũ phải biến mất.
      await t.enterText(find.byType(TextField), '09123');
      await t.pump();
      expect(find.text('Chưa có thông tin'), findsNothing);
      await search(t, '091234567');
      expect(find.textContaining('Không đúng dạng số'), findsOneWidget);
    });

    testWidgets('số có trên Trang Trắng: ghi rõ chưa kiểm chứng', (t) async {
      await open(t);
      await search(t, '0935000001');
      expect(
        find.text('Đã bị 7 báo cáo, nhiều nhất là làm phiền'),
        findsOneWidget,
      );
      expect(find.textContaining('Chưa ai kiểm chứng'), findsOneWidget);
      expect(find.textContaining('Trang Trắng'), findsNothing);
      expect(find.textContaining('24/12/2026'), findsOneWidget);
      expect(find.text('Chưa có thông tin'), findsNothing);
    });

    testWidgets('chưa tải được kho thì nói rõ kết quả có thể thiếu', (t) async {
      await open(t, orgs: false);
      await search(t, '02473000001');
      expect(find.textContaining('kết quả có thể thiếu'), findsOneWidget);
    });

    testWidgets('tên đã đặt, quy tắc chặn, danh sách cho phép', (t) async {
      await open(t);
      await t.runAsync(() async {
        await state.saveCaller(Caller(so: '0912345678', ten: 'Chú Ba'));
        await state.saveRule(
          Rule(prefix: '0912', soChuSoX: 6, ngayTao: DateTime(2026)),
        );
      });
      await search(t, '0912345678');
      expect(find.text('Chú Ba'), findsOneWidget);
      expect(find.textContaining('Đang bị chặn theo quy tắc'), findsOneWidget);
      // Khớp quy tắc rồi vẫn chặn riêng được.
      await t.scrollUntilVisible(
        find.text('Thêm quy tắc'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chặn riêng số này'), findsOneWidget);
      expect(find.text('Thêm quy tắc'), findsOneWidget);
      await t.runAsync(() => state.allow('0912345678'));
      await t.pumpAndSettle();
      expect(find.textContaining('danh sách cho phép'), findsOneWidget);
    });

    testWidgets('nút báo cáo và chặn mang theo số', (t) async {
      await open(t);
      await search(t, '0912345678');
      Future<void> go(String label) async {
        await t.scrollUntilVisible(
          find.text(label),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(find.text(label));
        await t.pumpAndSettle();
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }

      await go('Đặt tên hoặc báo cáo');
      expect(find.text('0912 345 678'), findsOneWidget);
      // Nút tra cứu quay lại đúng kết quả đang xem.
      await go('Tra cứu số này');
      await t.pumpAndSettle();
      await go('Thêm quy tắc');
      expect(find.text('0912 345 xxx'), findsOneWidget);
    });

    testWidgets('chặn riêng rồi bỏ chặn ngay tại kết quả tra cứu', (t) async {
      await open(t);
      await search(t, '0912345678');
      Future<void> go(String label) async {
        await t.scrollUntilVisible(
          find.text(label),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(find.text(label));
        await t.pumpAndSettle();
        await t.tap(find.text(label));
        await settle(t);
      }

      await go('Chặn riêng số này');
      expect(state.blockedNumbers, ['0912345678']);
      expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
      await go('Chặn riêng số này');
      expect(state.blockedNumbers, isEmpty);
    });

    for (final brightness in Brightness.values) {
      testWidgets('a11y ${brightness.name}, chữ gấp đôi', (t) async {
        t.view.physicalSize = const Size(360, 640);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = 2;
        t.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        final semantics = t.ensureSemantics();
        await open(t);
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        for (final n in ['02473000001', '0868123456', '02877712345']) {
          await search(t, n);
          await expectLater(t, meetsGuideline(androidTapTargetGuideline));
          await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(t, meetsGuideline(textContrastGuideline));
        }
        await search(t, '0868123456');
        await tapText(t, 'Số này bị báo sai?');
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  });
}
