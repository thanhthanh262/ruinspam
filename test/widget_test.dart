import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/data/app_db.dart';
import 'package:ruinspam/main.dart';
import 'package:ruinspam/models/rule.dart';
import 'package:ruinspam/services/auth.dart';
import 'package:ruinspam/services/native.dart';
import 'package:ruinspam/services/report.dart';
import 'package:ruinspam/ui/account_screen.dart';
import 'package:ruinspam/ui/log_tab.dart';
import 'package:ruinspam/ui/report_screen.dart';
import 'package:ruinspam/ui/theme.dart';

import 'auth_test.dart' show jwt;
import 'helpers.dart';

void main() {
  late FakeNative native;
  late AppState state;
  late AuthClient auth;

  Future<void> pump(
    WidgetTester t, {
    bool onboarded = true,
    List<String> rules = const [],
    bool signedIn = true,
    bool pin = true,
  }) async {
    final db = (await t.runAsync(memoryDb))!;
    addTearDown(db.db.close);
    auth = AuthClient(
      load: () async =>
          signedIn ? jsonEncode({'email': 'a@b.vn', 'refresh': 'r'}) : null,
      save: (_) async {},
      apiKey: 'k',
      client: MockClient(
        (r) async => http.Response(
          r.body.contains('dung-mat-khau')
              ? jsonEncode({
                  'email': 'a@b.vn',
                  'idToken': jwt('u1'),
                  'refreshToken': 'r',
                  'expiresIn': '3600',
                })
              : '{"error":{"message":"INVALID_LOGIN_CREDENTIALS"}}',
          r.body.contains('dung-mat-khau') ? 200 : 400,
        ),
      ),
    );
    state = AppState(
      db,
      native,
      presetRepo(),
      auth: auth,
      reportClient: ReportClient(auth),
    );
    await t.runAsync(() async {
      await state.init();
      if (signedIn && pin) await state.setPin('135790');
      if (onboarded) await state.finishOnboarding();
      for (final p in rules) {
        await state.saveRule(
          Rule(prefix: p, soChuSoX: 10 - p.length, ngayTao: DateTime(2026)),
        );
      }
    });
    await t.pumpWidget(RuinSpamApp(state: state));
    await t.pumpAndSettle();
  }

  /// Chạm rồi chờ SQLite (I/O thật) và giao diện ổn định.
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.runAsync(() async {
      await t.tap(f);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    // Tap chạy ngoài FakeAsync nên callback của hiệu ứng (ví dụ ẩn snackbar) cũng
    // về ở vòng lặp thật; chờ chúng xong trước khi test gỡ cây widget.
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  setUp(() => native = FakeNative());

  testWidgets('trạng thái rỗng, thêm quy tắc, xoá và hoàn tác', (t) async {
    await pump(t);
    expect(find.text('Chưa có quy tắc nào'), findsOneWidget);

    await tap(t, find.text('Thêm quy tắc'));
    await t.enterText(find.byType(TextField), '0868');
    await t.pump();
    expect(find.text('Chặn từ 0868000000 đến 0868999999'), findsOneWidget);
    expect(find.text('Phủ 1.000.000 số'), findsOneWidget);
    await tap(t, find.text('Lưu'));
    expect(find.text('0868 xxx xxx'), findsOneWidget);

    await tap(t, find.text('0868 xxx xxx'));
    await tap(t, find.text('Xoá quy tắc'));
    expect(find.text('Chưa có quy tắc nào'), findsOneWidget);
    await tap(t, find.text('Hoàn tác'));
    expect(state.rules.single.pattern, '0868xxxxxx');
  });

  testWidgets('tắt một quy tắc', (t) async {
    await pump(t, rules: ['0868']);
    await tap(t, find.text('0868 xxx xxx'));
    await tap(t, find.byType(Switch).last);
    await tap(t, find.text('Lưu'));
    expect(state.rules.single.batTat, isFalse);
    expect(find.text('Đang tắt'), findsOneWidget);

    await tap(t, find.byTooltip('Xem dạng danh sách'));
    await tap(t, find.byType(Switch).last);
    expect(state.rules.single.batTat, isTrue);
  });

  testWidgets('đổi kiểu xem, vẫn nhớ sau khi mở lại app', (t) async {
    await pump(t, rules: ['0868', '1900']);
    await t.runAsync(() async {
      final now = DateTime.now();
      await state.db.addLog(BlockEntry('0868123456', now, '0868xxxxxx'));
      await state.resume();
    });
    await t.pumpAndSettle();
    expect(find.text('1 cuộc'), findsOneWidget);
    expect(find.text('0 cuộc'), findsOneWidget);
    expect(find.byType(Dismissible), findsNothing);

    await tap(t, find.byTooltip('Xem dạng danh sách'));
    expect(find.byType(Dismissible), findsNWidgets(2));
    expect(find.text('1 cuộc đã chặn'), findsOneWidget);
    expect(find.text('Chưa chặn cuộc nào'), findsOneWidget);
    expect((await t.runAsync(state.db.settings))!['rules_list'], '1');

    await tap(t, find.byTooltip('Xem dạng thẻ'));
    expect(find.byType(Dismissible), findsNothing);
  });

  testWidgets('chưa cấp quyền thì không ghi là đang chặn', (t) async {
    native.role = RoleStatus.missing;
    await pump(t);
    expect(find.text('Đang chặn'), findsNothing);
    expect(find.text('Chưa chặn được'), findsOneWidget);
  });

  test('đếm theo quy tắc chỉ tính 7 ngày gần nhất', () {
    final n = blockedByRule([
      BlockEntry('1', DateTime(2026, 3, 2), 'a'),
      BlockEntry('2', DateTime(2026, 2, 24), 'a'),
      BlockEntry('3', DateTime(2026, 2, 23, 23, 59), 'a'),
      BlockEntry('4', DateTime(2026, 3, 1), 'b'),
    ], DateTime(2026, 3, 2, 12));
    expect(n, {'a': 2, 'b': 1});
  });

  testWidgets('quy tắc trùng không lưu được', (t) async {
    await pump(t, rules: ['0868']);
    await tap(t, find.byTooltip('Thêm quy tắc'));
    await t.enterText(find.byType(TextField), '+84868');
    await t.pump();
    expect(find.text('Một quy tắc khác đã chặn dải số này'), findsOneWidget);
    final save = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Lưu'),
    );
    expect(save.onPressed, isNull);
  });

  testWidgets('quy tắc thứ 4 mở paywall', (t) async {
    await pump(t, rules: ['0868', '0869', '0867']);
    await tap(t, find.byTooltip('Thêm quy tắc'));
    expect(find.text('không giới hạn'), findsOneWidget);
  });

  testWidgets('số được chia sẻ mở màn hình chặn số tương tự', (t) async {
    native.shared = 'Liên hệ +84 868 123 456';
    await pump(t);
    expect(find.text('0868 123 xxx'), findsOneWidget);
    await tap(t, find.text('Lưu'));
    expect(state.rules.single.pattern, '0868123xxx');
  });

  testWidgets('thiếu quyền thì có cảnh báo và cấp được', (t) async {
    native.role = RoleStatus.missing;
    await pump(t);
    await tap(t, find.text('Cấp quyền'));
    expect(find.text('Cấp quyền'), findsNothing);
  });

  testWidgets('onboarding 3 bước', (t) async {
    native.role = RoleStatus.missing;
    await pump(t, onboarded: false);
    await tap(t, find.text('Tiếp tục'));
    await tap(t, find.text('Cấp quyền'));
    expect(find.text('Đã cấp quyền'), findsOneWidget);
    await tap(t, find.text('Tiếp tục'));
    await tap(t, find.text('Để sau'));
    expect(state.onboarded, isTrue);
    expect(find.text('Chưa có quy tắc nào'), findsOneWidget);
  });

  Finder signInButton() => find.widgetWithText(OutlinedButton, 'Đăng nhập');
  Future<void> enter(WidgetTester t, String pin) async {
    // enterText trong runAsync: đủ 6 số là ghi SQLite luôn.
    await t.runAsync(() async {
      await t.enterText(find.byType(TextField), pin);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pumpAndSettle();
  }

  testWidgets('mở lần đầu: bắt đăng nhập, đặt PIN, có sẵn quy tắc thì khỏi '
      'thêm', (t) async {
    native.biometric = true;
    await pump(t, onboarded: false, rules: ['0868'], signedIn: false);
    expect(find.text('Để sau'), findsNothing);
    await tap(t, signInButton());
    await t.enterText(find.widgetWithText(TextField, 'Email'), 'a@b.vn');
    await t.enterText(
      find.widgetWithText(TextField, 'Mật khẩu'),
      'dung-mat-khau',
    );
    await tap(t, find.widgetWithText(FilledButton, 'Đăng nhập'));
    expect(state.email, 'a@b.vn');
    await enter(t, '123456');
    expect(find.textContaining('dễ đoán'), findsOneWidget);
    await enter(t, '135790');
    await enter(t, '135791');
    expect(find.textContaining('không giống nhau'), findsOneWidget);
    await enter(t, '135790');
    await enter(t, '135790');
    await tap(t, find.text('Bật'));
    expect(
      (state.hasPin, state.biometricOn, state.locked),
      (true, true, false),
    );
    await tap(t, find.text('Tiếp tục'));
    await tap(t, find.text('Tiếp tục'));
    expect(state.onboarded, isTrue);
  });

  testWidgets('người dùng cũ chưa có tài khoản: giữ quy tắc, vẫn chặn', (
    t,
  ) async {
    await pump(t, rules: ['0868'], signedIn: false);
    expect(find.textContaining('vẫn đang chặn'), findsOneWidget);
    expect(find.text('Cài đặt'), findsNothing);
    expect(state.ruleFor('0868123456'), isNotNull);
  });

  /// Mở lại app từ đầu, với dữ liệu đang có.
  Future<void> reopen(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.runAsync(state.init);
    await t.pumpWidget(RuinSpamApp(state: state));
    await t.pumpAndSettle();
  }

  testWidgets('mở lại app thì khoá, PIN sai rồi đúng', (t) async {
    await pump(t, rules: ['0868']);
    await reopen(t);
    expect(find.text('Mở khoá'), findsOneWidget);
    expect(find.text('Cài đặt'), findsNothing);
    await enter(t, '000000');
    expect(find.textContaining('Còn 4 lần thử'), findsOneWidget);
    await enter(t, '135790');
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(state.pinTriesLeft, AppState.pinTries);
  });

  testWidgets('sai PIN quá số lần: tắt mở lại vẫn hết lượt, dùng mật khẩu', (
    t,
  ) async {
    native.role = RoleStatus.missing;
    await pump(t);
    await reopen(t);
    for (var i = 0; i < AppState.pinTries; i++) {
      await enter(t, '000000');
    }
    await reopen(t);
    expect(find.byType(TextField), findsNothing);
    await tap(t, find.text('Quên mã PIN? Dùng mật khẩu'));
    await t.enterText(find.byType(TextField), 'sai');
    await tap(t, find.text('Tiếp tục'));
    expect(find.text('Mật khẩu không đúng.'), findsOneWidget);
    expect(state.locked, isTrue);
    await t.enterText(find.byType(TextField), 'dung-mat-khau');
    await tap(t, find.text('Tiếp tục'));
    await enter(t, '246802');
    await enter(t, '246802');
    expect(state.locked, isFalse);
    await t.runAsync(() async {
      expect(await state.checkPin('135790'), isFalse);
      expect(await state.checkPin('246802'), isTrue);
    });
  });

  testWidgets('sinh trắc học: tự hỏi khi mở, bỏ thì còn PIN', (t) async {
    native.biometric = true;
    await pump(t);
    await t.runAsync(() => state.setBiometric(true));
    native.biometricOk = false;
    await reopen(t);
    expect(native.biometricPrompts, 1);
    expect(state.locked, isTrue);
    native.biometricOk = true;
    await tap(t, find.text('Dùng vân tay hoặc khuôn mặt'));
    expect(state.locked, isFalse);
  });

  testWidgets('khoá khi đang mở trang con: Back không đóng trang đó', (
    t,
  ) async {
    await pump(t);
    await tap(t, find.text('Cài đặt'));
    await t.scrollUntilVisible(
      find.text('Đổi mã PIN'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Đổi mã PIN'));
    await t.pumpAndSettle();
    await tap(t, find.text('Đổi mã PIN'));
    for (var i = 0; i < AppState.pinTries; i++) {
      await enter(t, '000000');
    }
    expect(find.text('Mở khoá'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Mở khoá'), findsOneWidget);
    await t.runAsync(state.unlock);
    await t.pumpAndSettle();
    expect(find.text('nhập mã đang dùng'), findsOneWidget);
    await enter(t, '135790');
    await enter(t, '246802');
    await enter(t, '246802');
    expect(find.text('Đã đổi mã PIN.'), findsOneWidget);
  });

  testWidgets('đăng xuất thì về màn đăng nhập và bỏ PIN', (t) async {
    await pump(t, rules: ['0868']);
    await t.runAsync(state.signOut);
    await t.pumpAndSettle();
    expect(signInButton(), findsOneWidget);
    expect(state.hasPin, isFalse);
    expect(state.ruleFor('0868123456'), isNotNull);
  });

  test('đếm cuộc gọi theo ngày, qua cả ranh giới tháng', () {
    final days = lastDays([
      BlockEntry('1', DateTime(2026, 3, 2, 0, 1), ''),
      BlockEntry('2', DateTime(2026, 3, 1, 23, 59), ''),
      BlockEntry('3', DateTime(2026, 3, 1), ''),
      BlockEntry('4', DateTime(2026, 2, 24), ''),
      BlockEntry('5', DateTime(2026, 2, 23, 23, 59), ''),
    ], DateTime(2026, 3, 2, 12));
    expect(days.first.$1, DateTime(2026, 2, 24));
    expect([for (final d in days) d.$2], [1, 0, 0, 0, 0, 2, 1]);
  });

  testWidgets('báo spam: phiên bị huỷ thì báo lại và cho đăng nhập', (t) async {
    await pump(t);
    // Đã đồng ý từ trước, để tới được bước gửi.
    await t.runAsync(
      () => state.db.setSetting('dong_y', '${ReportClient.banDongY} a@b.vn'),
    );
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => ReportScreen(state: state, number: '0877123456'),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Quảng cáo'));
    await t.scrollUntilVisible(
      find.text('Gửi báo cáo'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    // Lần lấy token bị từ chối nên phiên bị huỷ.
    await tap(t, find.text('Gửi báo cáo'));
    expect(find.text('Cần đăng nhập để gửi báo cáo.'), findsOneWidget);
    expect(state.email, isNull);
    ScaffoldMessenger.of(t.element(find.byType(ReportScreen)))
        .removeCurrentSnackBar();
    await t.pumpAndSettle();
    await tap(t, find.text('Gửi báo cáo'));
    await t.enterText(find.widgetWithText(TextField, 'Email'), 'a@b.vn');
    final password = find.widgetWithText(TextField, 'Mật khẩu');
    await t.enterText(password, 'sai');
    await tap(t, find.widgetWithText(FilledButton, 'Đăng nhập'));
    expect(find.text('Email hoặc mật khẩu không đúng.'), findsOneWidget);
    expect(state.email, isNull);

    await t.enterText(password, 'dung-mat-khau');
    // Token giả chưa xác minh, và lần lấy lại token bị từ chối nên phiên bị huỷ.
    await tap(t, find.widgetWithText(FilledButton, 'Đăng nhập'));
    expect(find.text('Cần đăng nhập để gửi báo cáo.'), findsOneWidget);
    expect(find.text('Gửi báo cáo'), findsOneWidget);
    expect(state.email, isNull);
  });

  testWidgets('tạo tài khoản phải tự tích ô đồng ý', (t) async {
    await pump(t);
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(
          MaterialPageRoute<void>(builder: (_) => AccountScreen(state: state)),
        );
    await t.pumpAndSettle();
    await tap(t, find.text('Chưa có tài khoản? Tạo tài khoản'));
    final button = find.widgetWithText(FilledButton, 'Tạo tài khoản');
    await t.dragUntilVisible(
      button,
      find.byType(ListView),
      const Offset(0, -100),
    );
    expect(t.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    expect(t.widget<FilledButton>(button).onPressed, isNull);
    await tap(t, find.text('Chính sách quyền riêng tư'));
    expect(native.opened, 'https://ruinspam.web.app/privacy.html');
    await tap(t, find.byType(Checkbox));
    expect(t.widget<FilledButton>(button).onPressed, isNotNull);
  });

  testWidgets('quên mật khẩu: gửi link, chờ rồi mới gửi lại được', (t) async {
    await pump(t);
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(
          MaterialPageRoute<void>(builder: (_) => AccountScreen(state: state)),
        );
    await t.pumpAndSettle();
    // MockClient chấp nhận mọi yêu cầu có chuỗi này.
    const email = 'dung-mat-khau@b.vn';
    await t.enterText(find.widgetWithText(TextField, 'Email'), email);
    await tap(t, find.text('Quên mật khẩu?'));
    expect(find.text(email), findsOneWidget);
    // Không dùng tap(): đồng hồ đếm phải chạy theo giờ giả của test.
    await t.tap(find.text('Gửi link đặt lại'));
    await t.pumpAndSettle();
    expect(find.text('Kiểm tra hộp thư'), findsOneWidget);
    expect(find.textContaining(email), findsOneWidget);
    final button = find.byType(FilledButton);
    expect(t.widget<FilledButton>(button).onPressed, isNull);
    await t.pump(const Duration(seconds: 61));
    expect(find.text('Gửi lại link'), findsOneWidget);
    expect(t.widget<FilledButton>(button).onPressed, isNotNull);
    await tap(t, find.text('Dùng email khác'));
    expect(find.text('Gửi link đặt lại'), findsOneWidget);
  });

  testWidgets('đổi mật khẩu từ Cài đặt', (t) async {
    await pump(t);
    await t.runAsync(() => state.signIn('a@b.vn', 'dung-mat-khau'));
    await t.pumpAndSettle();
    await tap(t, find.text('Cài đặt'));
    await t.scrollUntilVisible(
      find.text('Đổi mật khẩu'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Đổi mật khẩu'));
    await t.pumpAndSettle();
    await tap(t, find.text('Đổi mật khẩu'));

    final submit = find.widgetWithText(FilledButton, 'Đổi mật khẩu');
    Future<void> thu(String cu, String moi, String lai, String bao) async {
      for (final (nhan, chu) in [
        ('Mật khẩu hiện tại', cu),
        ('Mật khẩu mới', moi),
        ('Nhập lại mật khẩu mới', lai),
      ]) {
        await t.enterText(find.widgetWithText(TextField, nhan), chu);
      }
      await tap(t, submit);
      expect(find.text(bao), findsOneWidget);
    }

    const cu = 'dung-mat-khau';
    const moi = 'dung-mat-khau-moi';
    await thu('', moi, moi, 'Nhập mật khẩu hiện tại.');
    await thu(cu, 'ngan', 'ngan', 'Mật khẩu cần ít nhất 8 ký tự.');
    await thu(cu, cu, cu, 'Mật khẩu mới phải khác mật khẩu hiện tại.');
    await thu(cu, moi, 'x', 'Hai lần nhập mật khẩu mới không giống nhau.');
    await thu('sai', moi, moi, 'Mật khẩu hiện tại không đúng.');
    expect(state.email, 'a@b.vn');
    await thu(cu, moi, moi, 'Đã đổi mật khẩu.');
    expect(submit, findsNothing);
    expect(state.email, 'a@b.vn');
  });

  testWidgets('bản tắt cộng đồng: không báo cáo, không tài khoản', (t) async {
    final db = (await t.runAsync(memoryDb))!;
    addTearDown(db.db.close);
    state = AppState(db, native, presetRepo(), communityOn: false);
    await t.runAsync(() async {
      await state.init();
      await state.finishOnboarding();
    });
    await t.pumpWidget(RuinSpamApp(state: state));
    await t.pumpAndSettle();
    await tap(t, find.text('Tra cứu'));
    expect(find.text('RuinSpam tính số bị báo thế nào'), findsNothing);
    await tap(t, find.text('Cài đặt'));
    await t.scrollUntilVisible(
      find.text('Đặt tên cho số'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Đặt tên cho số'));
    await t.pumpAndSettle();
    await tap(t, find.text('Đặt tên cho số'));
    await t.scrollUntilVisible(
      find.text('Lưu trên máy'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Lưu trên máy'), findsOneWidget);
    expect(find.text('Gửi báo cáo'), findsNothing);
    expect(find.text('Cuộc gọi làm phiền'), findsNothing);
    await tap(t, find.byIcon(Icons.arrow_back));
    await t.drag(find.byType(ListView).first, const Offset(0, -3000));
    await t.pumpAndSettle();
    expect(find.text('Chính sách quyền riêng tư'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsNothing);
    expect(find.text('Kho số cộng đồng'), findsNothing);
  });

  testWidgets('nhật ký: cho phép một số', (t) async {
    await pump(t);
    await t.runAsync(() async {
      await state.db.addLog(
        BlockEntry('0868123456', DateTime.now(), '0868xxxxxx'),
      );
      await state.resume();
    });
    await tap(t, find.text('Nhật ký'));
    expect(find.text('0868 123 456'), findsOneWidget);
    await tap(t, find.byTooltip('Luôn cho phép số này'));
    expect(state.whitelist, ['0868123456']);
  });

  testWidgets('chọn giao diện sáng, tối, và nhớ cho lần mở sau', (t) async {
    await pump(t);
    Brightness now() => Theme.of(t.element(find.byType(BottomNav))).brightness;
    await tap(t, find.text('Cài đặt'));
    expect(now(), Brightness.light);
    await tap(t, find.text('Tối'));
    expect(now(), Brightness.dark);
    final saved = await t.runAsync(state.db.settings);
    expect(saved!['giao_dien'], 'toi');

    // Máy đang tối mà chọn Sáng thì app vẫn sáng.
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await tap(t, find.text('Sáng'));
    expect(now(), Brightness.light);
    await tap(t, find.text('Theo máy'));
    expect(now(), Brightness.dark);
  });

  testWidgets('đặt tên từ nhật ký, tên hiện thay cho số', (t) async {
    await pump(t);
    await t.runAsync(() async {
      await state.db.db.insert('seen_log', {
        'so': '0877123456',
        'thoi_gian': DateTime.now().millisecondsSinceEpoch,
      });
      await state.resume();
    });
    await tap(t, find.text('Nhật ký'));
    expect(find.text('Chưa chặn cuộc gọi nào'), findsOneWidget);
    await tap(t, find.text('Mọi cuộc gọi'));
    await tap(t, find.text('0877 123 456'));
    await t.enterText(find.widgetWithText(TextField, 'Tên bạn đặt'), 'Anh Ba');
    await tap(t, find.text('Shipper'));
    await t.scrollUntilVisible(
      find.text('Lưu trên máy'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Lưu trên máy'));
    expect(find.text('Anh Ba'), findsOneWidget);
    expect(find.textContaining('0877 123 456 · Shipper'), findsOneWidget);
    expect(native.notificationRequests, 1);
  });

  testWidgets('chọn Khác thì có ô chi tiết, lưu xong vẫn hiện số', (t) async {
    native.number = '0877123456';
    await pump(t);
    final detail = find.widgetWithText(
      TextField,
      'Chi tiết báo cáo (không bắt buộc)',
    );
    expect(detail, findsNothing);
    await t.scrollUntilVisible(
      find.text('Khác'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Khác'));
    await t.pumpAndSettle();
    await tap(t, find.text('Khác'));
    await t.scrollUntilVisible(
      detail,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.enterText(detail, 'Mời mua khoá học');
    await t.scrollUntilVisible(
      find.text('Lưu trên máy'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Lưu trên máy'));
    expect(find.textContaining('Đặt thêm tên'), findsOneWidget);
    expect(state.callerOf('0877123456')!.loai, 'loai_khac');
  });

  testWidgets('bấm thông báo người gọi thì mở đúng số', (t) async {
    native.number = '0877123456';
    await pump(t);
    expect(find.text('Đặt tên hoặc báo số'), findsOneWidget);
    expect(find.text('0877 123 456'), findsOneWidget);
  });

  testWidgets('đặt tên và tra cứu mở qua lại, không chồng thêm trang', (
    t,
  ) async {
    native.number = '0877123456';
    await pump(t);
    await tap(t, find.text('Tra cứu số này'));
    expect(find.text('Chưa có thông tin'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Đặt tên hoặc báo cáo'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Đặt tên hoặc báo cáo'));
    await t.pumpAndSettle();
    await tap(t, find.text('Đặt tên hoặc báo cáo'));
    expect(find.text('Đặt tên hoặc báo số'), findsOneWidget);
    await tap(t, find.byIcon(Icons.arrow_back));
    expect(find.byType(BottomNav), findsOneWidget);
  });

  testWidgets('Bộ có sẵn không hiện số nào trong bộ', (t) async {
    await pump(t);
    await tap(t, find.text('Bộ có sẵn'));
    expect(find.text('Tổ chức A'), findsOneWidget);
    for (final so in ['0911', '0899', '0888', '224']) {
      expect(find.textContaining(so, skipOffstage: false), findsNothing);
    }
  });

  for (final (name, brightness) in [
    ('sáng', Brightness.light),
    ('tối', Brightness.dark),
  ]) {
    testWidgets('a11y nền $name, chữ gấp đôi, màn hình nhỏ', (t) async {
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      t.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final semantics = t.ensureSemantics();
      native.role = RoleStatus.missing;
      await pump(t, rules: ['0868']);
      await t.runAsync(() async {
        await state.block('0912345678');
        await state.db.addLog(
          BlockEntry('0868123456', DateTime.now(), '0868xxxxxx'),
        );
        await state.resume();
      });
      await t.pumpAndSettle();
      for (final tab in [
        'Quy tắc',
        'Tra cứu',
        'Bộ có sẵn',
        'Nhật ký',
        'Cài đặt',
      ]) {
        await tap(
          t,
          find.descendant(of: find.byType(BottomNav), matching: find.text(tab)),
        );
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
      }
      await tap(t, find.text('Quy tắc'));
      for (final view in ['Xem dạng danh sách', 'Xem dạng thẻ']) {
        await t.scrollUntilVisible(
          find.byTooltip(view),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(find.byTooltip(view));
        await t.pumpAndSettle();
        await tap(t, find.byTooltip(view));
        expect(state.rulesAsList, view == 'Xem dạng danh sách');
        await t.scrollUntilVisible(
          find.byTooltip('Thêm quy tắc'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await t.scrollUntilVisible(
          find.byTooltip(view),
          -150,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tap(t, find.text('Cài đặt'));
      for (final (page, delta) in [
        ('Thống kê', 150.0),
        ('Chẩn đoán', 150.0),
        ('Đổi mã PIN', -150.0),
        ('Đổi mật khẩu', -150.0),
        ('Số luôn cho phép', -150.0),
        ('Số chặn riêng', 150.0),
        ('Đặt tên hoặc báo số', 150.0),
      ]) {
        await t.scrollUntilVisible(
          find.text(page),
          delta,
          maxScrolls: 150,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(find.text(page));
        await t.pumpAndSettle();
        await tap(t, find.text(page));
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await tap(t, find.byIcon(Icons.arrow_back));
      }
      native.biometric = true;
      native.biometricOk = false;
      await t.runAsync(() => state.setBiometric(true));
      await reopen(t);
      Future<void> check() async {
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
      }

      expect(state.locked, isTrue);
      await check();
      await t.runAsync(state.signOut);
      await t.pumpAndSettle();
      expect(signInButton(), findsOneWidget);
      await check();
      semantics.dispose();
    });
  }
}
