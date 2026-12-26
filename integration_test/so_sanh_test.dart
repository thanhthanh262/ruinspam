// ignore_for_file: avoid_print
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/main.dart' as app;
import 'package:ruinspam/models/call_plan.dart';
import 'package:ruinspam/ui/theme.dart';

final android = Platform.isAndroid;

/// Trên iPhone giả lập, app ghi thẳng ra /tmp của máy Mac.
void say(String s) {
  print(s);
  if (!android) {
    File('/tmp/so-sanh.log').writeAsStringSync(
      '$s\n',
      mode: FileMode.append,
      flush: true,
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('so sánh', timeout: const Timeout(Duration(minutes: 25)), (
    t,
  ) async {
    AppState st() => t.widget<app.RuinSpamApp>(find.byType(app.RuinSpamApp)).state;
    Future<void> wait(int ms) => t.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: ms)),
    );
    Future<void> settle([int ms = 1200]) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(end)) {
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    Future<void> shot(String name) async {
      await settle(600);
      say('@@SHOT|$name');
      await wait(3500);
    }

    void clear() => t
        .stateList<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .forEach((s) => s.clearSnackBars());

    Future<void> tap(Finder f, {bool keep = false}) async {
      if (!keep) {
        clear();
        await settle(200);
      }
      if (f.evaluate().isEmpty) {
        // Ô nhập cũng là Scrollable, nhưng cuộn ngang.
        final list = find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last;
        try {
          await t.scrollUntilVisible(f, 150, scrollable: list, maxScrolls: 20);
        } catch (_) {
          await t.scrollUntilVisible(f, -150, scrollable: list, maxScrolls: 30);
        }
      }
      await t.ensureVisible(f.first);
      await settle(300);
      await t.tap(f.first);
      await settle();
    }

    Finder nav(String s) =>
        find.descendant(of: find.byType(BottomNav), matching: find.text(s));
    Future<void> back() => tap(find.byIcon(Icons.arrow_back).last);
    Future<void> type(String s, {int field = 0}) async {
      final f = find.byType(TextField).at(field);
      await t.tap(f);
      await settle(500);
      await t.enterText(f, s);
      await settle(500);
    }

    bool canSave() => t
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Lưu'))
        .enabled;

    void home() => t
        .stateList<NavigatorState>(find.byType(Navigator))
        .first
        .popUntil((r) => r.isFirst);

    final results = <String>[];
    Future<void> step(String name, Future<String> Function() f) async {
      String line;
      try {
        final detail = await f().timeout(const Duration(seconds: 100));
        final e = t.takeException();
        line = e == null
            ? 'OK|$name|$detail'
            : 'LOI|$name|$detail / ${'$e'.split('\n').first}';
      } catch (e) {
        t.takeException();
        line = 'HONG|$name|${'$e'.replaceAll('\n', ' ')}';
        say('@@SHOT|loi-${results.length}');
        await wait(3500);
        home();
        await settle();
      }
      results.add(line);
      say('@@KQ|$line');
    }

    /// Android: gọi thật vào máy giả lập, đọc quyết định của service.
    /// iPhone: xem số có trong danh sách đưa cho iOS không.
    Future<String> call(String so) async {
      if (!android) {
        final n = internationalNumber(so)!;
        final hit = st().directory!.plan.blocks
            .expand((b) => b)
            .any((r) => r.$1 <= n && n <= r.$2);
        return hit ? 'trong danh sách chặn' : 'không trong danh sách chặn';
      }
      final before = (await st().db.db.rawQuery(
        'SELECT COALESCE(MAX(id), 0) m FROM seen_log',
      )).first['m'];
      say('@@CALL|$so');
      for (var i = 0; i < 60; i++) {
        await wait(500);
        final r = await st().db.db.query(
          'seen_log',
          where: 'id > ?',
          whereArgs: [before],
        );
        if (r.isEmpty) continue;
        await wait(9000);
        await st().resume();
        await settle();
        return 'số ${r.first['so']}, quyết định ${r.first['quy_tac'] ?? 'cho đổ chuông'}';
      }
      throw StateError('service không nhận được cuộc gọi');
    }

    say('@@BAT DAU');
    await app.main();
    await settle(4000);

    await step('Màn mở đầu', () async {
      await shot('01-mo-dau');
      await tap(find.text('Tiếp tục'));
      await shot('02-xin-quyen');
      if (android) {
        // Hộp thoại hệ thống làm app ngừng vẽ, nên máy chủ tự đóng nó.
        say('@@ROLE');
        await t.tap(find.text('Cấp quyền'));
        await wait(14000);
        await st().resume();
        await settle();
        if (find.text('Đã cấp quyền').evaluate().isEmpty) {
          throw StateError('role ${st().role}');
        }
        await tap(find.text('Tiếp tục'));
      } else {
        await tap(find.text('Xem cách bật'));
        await shot('03-hop-thoai-quyen');
        await back();
        await tap(find.text('Để sau'));
      }
      return 'quyền: ${st().role.name}, hiện tên: ${st().overlay}';
    });

    await step('Quy tắc 2 chữ số', () async {
      await tap(find.widgetWithText(FilledButton, 'Thêm quy tắc'));
      await type('08');
      await shot('04-hai-chu-so');
      if (canSave()) throw StateError('vẫn lưu được');
      return 'không cho lưu';
    });
    await step('Quy tắc 0868', () async {
      if (find.byType(TextField).evaluate().isEmpty) {
        await tap(find.text('Thêm quy tắc'));
      }
      await type('0868');
      await shot('05-0868');
      await tap(find.widgetWithText(FilledButton, 'Lưu'));
      return 'có ${st().rules.length} quy tắc';
    });
    await step('Quy tắc 024', () async {
      await tap(find.byTooltip('Thêm quy tắc'));
      await type('024');
      final ok = canSave();
      await shot('06-024');
      if (!ok) await type('02473');
      await tap(find.widgetWithText(FilledButton, 'Lưu'));
      return ok ? 'lưu được 024' : 'từ chối 024, lưu được 02473';
    });
    await step('Quy tắc +224', () async {
      await tap(find.byTooltip('Thêm quy tắc'));
      await type('+224');
      final ok = canSave();
      await shot('07-quoc-te');
      await back();
      return ok ? 'cho lưu' : 'từ chối';
    });
    await step('Quy tắc 1900', () async {
      await tap(find.byTooltip('Thêm quy tắc'));
      await type('1900');
      await tap(find.text('Chặn mọi độ dài'));
      await tap(find.widgetWithText(FilledButton, 'Lưu'));
      await shot('08-ba-quy-tac');
      return st().rules.map((r) => r.pattern).join(', ');
    });
    await step('Quy tắc thứ tư', () async {
      await tap(find.byTooltip('Thêm quy tắc'));
      await settle(6000);
      if (find.text('Theo năm').evaluate().isEmpty &&
          find.textContaining('mỗi năm').evaluate().isEmpty) {
        throw StateError('không thấy màn Pro');
      }
      await shot('09-pro');
      home();
      await settle();
      return 'mở màn Pro';
    });

    for (final so in ['0868123456', '02473001234', '19001234', '0987654321']) {
      await step('Gọi $so', () => call(so));
    }
    await step('Gọi 0868999999 trước khi cho phép', () => call('0868999999'));
    await step('Cho phép 0868999999', () async {
      if (android) {
        await tap(nav('Nhật ký'));
        await shot('10-nhat-ky');
        await tap(find.byTooltip('Luôn cho phép số này'));
        await tap(find.text('Mọi cuộc gọi'));
        await shot('11-moi-cuoc-goi');
        await tap(nav('Cài đặt'));
        await tap(find.text('Số luôn cho phép'));
      } else {
        await tap(nav('Cài đặt'));
        await tap(find.text('Số luôn cho phép'));
        await tap(find.byTooltip('Thêm số'));
        await type('0868999999');
        await tap(find.widgetWithText(TextButton, 'Lưu'));
      }
      await shot('12-luon-cho-phep');
      if (!st().whitelist.contains('0868999999')) {
        throw StateError('${st().whitelist}');
      }
      await back();
      return 'đã thêm từ ${android ? 'Nhật ký' : 'ô nhập tay'}';
    });
    await step('Gọi 0868999999 sau khi cho phép', () => call('0868999999'));

    await step('Đặt tên 0912345678', () async {
      await tap(nav('Cài đặt'));
      await tap(find.text('Đặt tên hoặc báo số'));
      await type('0912345678');
      await type('Shipper Nam', field: 1);
      await tap(find.text('Giao hàng'));
      await shot('13-dat-ten');
      await tap(find.text('Lưu trên máy'), keep: true);
      final toast = t
          .widgetList<Text>(
            find.descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Text),
            ),
          )
          .map((w) => w.data)
          .join();
      await tap(find.text('Số đã đặt tên'));
      await shot('14-so-da-dat-ten');
      await back();
      return '${st().callerOf('0912345678')?.ten}. App báo: $toast';
    });
    await step('Tên lúc 0912345678 gọi', () async {
      if (android) return call('0912345678');
      final names = st().callerNames!(st().callers, const [], const []);
      return 'nạp cho iPhone: ${encodeNames(names).trim().replaceAll('\t', ' ')}';
    });

    await step('Tắt một quy tắc', () async {
      await tap(nav('Quy tắc'));
      await tap(find.byTooltip('Xem dạng danh sách'));
      await shot('15-danh-sach');
      final r = st().rules.firstWhere((r) => r.prefix == '0868');
      await tap(
        find.descendant(
          of: find.ancestor(
            of: find.textContaining('0868'),
            matching: find.byType(Dismissible),
          ),
          matching: find.byType(Switch),
        ),
      );
      if (st().rules.firstWhere((e) => e.id == r.id).batTat) {
        throw StateError('chưa tắt');
      }
      return 'đã tắt 0868';
    });
    await step('Gọi 0868123456 khi quy tắc tắt', () => call('0868123456'));
    await step('Bật lại, tắt chặn chung', () async {
      final r = st().rules.firstWhere((r) => r.prefix == '0868');
      await st().saveRule(r.copyWith(batTat: true));
      await settle();
      await tap(find.byType(Switch).first);
      await shot('16-tat-chan');
      if (st().enabled) throw StateError('chưa tắt');
      return 'đã tắt';
    });
    await step('Gọi 0868123456 khi tắt chặn chung', () => call('0868123456'));
    await step('Xoá rồi hoàn tác', () async {
      await tap(find.byType(Switch).first);
      final n = st().rules.length;
      await tap(find.textContaining('1900').first);
      await tap(find.text('Xoá quy tắc'));
      final gone = st().rules.length;
      await tap(find.text('Hoàn tác'), keep: true);
      if (gone != n - 1 || st().rules.length != n) {
        throw StateError('$n, $gone, ${st().rules.length}');
      }
      return '$n, còn $gone, hoàn tác về ${st().rules.length}';
    });

    await step('Tra cứu số tổ chức', () async {
      await tap(nav('Tra cứu'));
      await shot('17-tra-cuu');
      await type('1900545413');
      await tap(find.byTooltip('Tra cứu số').last);
      await shot('18-ket-qua-to-chuc');
      final o = st().orgs.find('1900545413');
      return 'kho ${st().orgs.count} số, kết quả: ${o?.ten ?? 'không có'}';
    });
    await step('Tra cứu số lạ', () async {
      await type('0987654321');
      await tap(find.byTooltip('Tra cứu số').last);
      await shot('19-ket-qua-la');
      if (find.text('Chưa có thông tin').evaluate().isEmpty) {
        throw StateError('không thấy kết luận');
      }
      return 'Chưa có thông tin';
    });

    await step('Kiểm tra liên kết', () async {
      await tap(nav('Cài đặt'));
      await shot('20-cai-dat');
      await tap(find.text('Kiểm tra liên kết'));
      await type('http://vietcombank-xacthuc.xyz/login');
      await tap(find.text('Kiểm tra'));
      await shot('21-lien-ket');
      if (find.text('Liên kết nguy hiểm').evaluate().isEmpty) {
        throw StateError('không cảnh báo');
      }
      home();
      await settle();
      return 'Liên kết nguy hiểm';
    });

    await step('Bộ có sẵn', () async {
      await tap(nav('Bộ có sẵn'));
      await shot('22-bo-co-san');
      await tap(find.byType(Switch).first);
      final sets = find.textContaining('Nháy máy quốc tế').evaluate().length;
      if (!st().trustedOn) throw StateError('bộ uy tín không bật');
      return 'bật được bộ số uy tín, bộ quốc tế: ${sets > 0 ? 'có' : 'ẩn'}';
    });

    await step('Thống kê và chẩn đoán', () async {
      await tap(nav('Cài đặt'));
      final log = find.text('Nhật ký').evaluate().isNotEmpty;
      var stats = false;
      try {
        await tap(find.text('Thống kê'));
        stats = true;
        await shot('23-thong-ke');
        await back();
      } catch (_) {}
      await tap(find.text('Chẩn đoán'));
      await type('0868123456');
      await shot('24-chan-doan');
      final hit = find.textContaining('Sẽ bị chặn').evaluate().isNotEmpty;
      await back();
      return 'nhật ký: $log, thống kê: $stats, chẩn đoán báo chặn: $hit';
    });

    if (android) {
      await step('Chia sẻ số từ app khác', () async {
        // Bản miễn phí có 3 quy tắc, còn chỗ thì mới mở màn thêm.
        await st().deleteRule(
          st().rules.firstWhere((r) => r.prefix == '1900'),
        );
        say('@@SHARE|0868777888');
        await wait(6000);
        await settle();
        await shot('25-chia-se');
        final ok = find.text('Số gọi đến').evaluate().isNotEmpty;
        home();
        await settle();
        if (!ok) throw StateError('không mở màn quy tắc');
        return 'mở màn thêm quy tắc';
      });
      await step('Mở liên kết từ tin nhắn', () async {
        say('@@LINK|http://vietcombank-xacthuc.xyz/login');
        await wait(6000);
        await settle();
        await shot('26-lien-ket-ngoai');
        final ok = find.text('Liên kết nguy hiểm').evaluate().isNotEmpty;
        home();
        await settle();
        if (!ok) throw StateError('không cảnh báo');
        return 'mở màn cảnh báo';
      });
    }

    await step('Mở lại app', () async {
      final n = st().rules.length;
      await t.pumpWidget(const SizedBox());
      await app.main();
      await settle(4000);
      await shot('27-mo-lai');
      if (st().rules.length != n || !st().onboarded) {
        throw StateError('mất dữ liệu');
      }
      final d = st().directory;
      return 'còn $n quy tắc, ${st().whitelist.length} số cho phép, '
          '${st().callers.length} tên'
          '${d == null ? '' : '; extension đang bật ${d.enabled}, lỗi nạp ${d.failed}'}';
    });

    for (final r in results) {
      say('@@TONG|$r');
    }
    say('@@HET');
  });
}
