import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/data/presets.dart';
import 'package:ruinspam/main.dart';
import 'package:ruinspam/models/rule.dart';
import 'package:ruinspam/services/call_directory.dart';
import 'package:ruinspam/ui/theme.dart';

import 'helpers.dart';

/// Giao diện trên iPhone: không có Nhật ký, thống kê hay thông báo lúc gọi.
void main() {
  late Set<String> on;
  late AppState s;

  Future<void> pump(
    WidgetTester t, {
    List<Rule> rules = const [],
    bool onboarded = true,
    PresetRepository? presets,
  }) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('vn.thanh.ruinspam/directory'),
      (c) async => switch (c.method) {
        'enabled' => on.toList(),
        _ => null,
      },
    );
    final directory = CallDirectory();
    final db = (await t.runAsync(memoryDb))!;
    addTearDown(db.db.close);
    s = AppState(
      db,
      IosNative(directory),
      presets ?? presetRepo(),
      directory: directory,
    );
    await t.runAsync(() async {
      await s.init();
      if (onboarded) await s.finishOnboarding();
      for (final r in rules) {
        await s.saveRule(r);
      }
    });
    await t.pumpWidget(RuinSpamApp(state: s));
    await t.pumpAndSettle();
  }

  Rule rule(String p, int x) =>
      Rule(prefix: p, soChuSoX: x, ngayTao: DateTime(2026));

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(f);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  Finder nav(String tab) =>
      find.descendant(of: find.byType(BottomNav), matching: find.text(tab));

  setUp(() => on = {'chan1', 'ten'});

  testWidgets('không mời dùng thứ iPhone không có', (t) async {
    await pump(t, rules: [rule('0868', 6)]);
    expect(nav('Nhật ký'), findsNothing);
    // Tiêu đề và thẻ quy tắc.
    expect(find.text('Đang chặn'), findsNWidgets(2));
    // Bộ A có đầu số di động nên còn; bộ chỉ có số quốc tế thì ẩn.
    await tap(t, nav('Bộ có sẵn'));
    await t.scrollUntilVisible(find.text('Bộ A'), 100);
    await tap(t, nav('Cài đặt'));
    expect(find.text('Bật trên iPhone'), findsOneWidget);
    expect(find.text('Thống kê'), findsNothing);
    expect(find.text('Tên trên màn hình cuộc gọi'), findsNothing);
  });

  testWidgets('chỉ còn bộ số uy tín thì không nhắc bộ để chặn', (t) async {
    // Bộ chặn duy nhất gồm đầu số quốc tế, iPhone không chặn được nên bị ẩn.
    final json = presetsJson.replaceAll(
      RegExp('"prefix":"08(99|88)","x":6'),
      '"prefix":"+224","x":-1',
    );
    await pump(
      t,
      presets: PresetRepository(
        cacheDir: 'khong-ton-tai',
        loadAsset: () async => json,
      ),
    );
    await tap(t, nav('Bộ có sẵn'));
    expect(find.text('Bộ B'), findsNothing);
    expect(find.textContaining('dùng để chặn'), findsNothing);
  });

  testWidgets('chưa bật thì chỉ cách bật, nêu đúng mục còn thiếu', (t) async {
    on = {'chan1'};
    await pump(t, rules: [rule('0868', 6), rule('0899', 6)]);
    await tap(t, find.text('Xem cách bật'));
    expect(find.text('RuinSpam chặn số 1'), findsOneWidget);
    await t.scrollUntilVisible(find.text('RuinSpam tên người gọi'), 100);
    expect(find.text('RuinSpam chặn số 3'), findsNothing);
    expect(find.text('Đang bật'), findsOneWidget);
    expect(find.text('Chưa bật'), findsNWidgets(2));
  });

  testWidgets('đầu số quá ngắn thì không cho lưu', (t) async {
    await pump(t);
    await tap(t, find.text('Thêm quy tắc'));
    await t.enterText(find.byType(TextField), '024');
    await t.pump();
    FilledButton save() => t.widget(find.widgetWithText(FilledButton, 'Lưu'));
    for (final (prefix, ok) in [
      ('024', false),
      ('0247', false),
      ('02473', true),
      ('086', false),
      ('0868', true),
      ('+224', false),
      ('1900', true),
    ]) {
      await t.enterText(find.byType(TextField), prefix);
      await t.pump();
      expect(save().onPressed != null, ok, reason: prefix);
      expect(
        find.textContaining('cần ít nhất 4 chữ số'),
        ok ? findsNothing : findsOneWidget,
        reason: prefix,
      );
      // Không hứa "Chặn mọi số" cho quy tắc không lưu được.
      expect(
        find.textContaining(RegExp('^Chặn (mọi số|từ)')),
        ok ? findsOneWidget : findsNothing,
        reason: prefix,
      );
    }
  });

  testWidgets('thêm số luôn cho phép bằng tay', (t) async {
    await pump(t);
    await tap(t, nav('Cài đặt'));
    await tap(t, find.text('Số luôn cho phép'));
    await tap(t, find.byTooltip('Thêm số'));
    await t.enterText(find.byType(TextField), '+84 911 111 111');
    await tap(t, find.text('Lưu'));
    expect(s.whitelist, ['0911111111']);
  });

  testWidgets('a11y, chữ gấp đôi, màn hình nhỏ', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final semantics = t.ensureSemantics();
    on = {};
    await pump(t, rules: [rule('0868', 6), rule('024', 8)]);
    await tap(t, find.text('Xem cách bật'));
    Future<void> check() async {
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(textContrastGuideline));
    }

    await check();
    await t.scrollUntilVisible(
      find.textContaining('không có nhật ký và thống kê'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    await check();
    semantics.dispose();
  });
}
