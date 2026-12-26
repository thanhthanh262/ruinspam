import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/l10n/app_localizations.dart';
import 'package:ruinspam/models/call_plan.dart';
import 'package:ruinspam/models/caller.dart';
import 'package:ruinspam/models/community.dart';
import 'package:ruinspam/models/rule.dart';
import 'package:ruinspam/services/call_directory.dart';
import 'package:ruinspam/services/native.dart';
import 'package:ruinspam/ui/caller_names.dart';

import 'helpers.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('vn.thanh.ruinspam/directory');

  late Set<String> on;
  late Map<String, String> loaded;
  late CallDirectory directory;
  late AppState s;

  Rule rule(String prefix, [int x = 6]) =>
      Rule(prefix: prefix, soChuSoX: x, ngayTao: DateTime(2026));

  setUp(() async {
    on = {'chan1', 'ten'};
    loaded = {};
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      switch (c.method) {
        case 'enabled':
          return on.toList();
        case 'load':
          final a = (c.arguments as Map).cast<String, String>();
          if (!on.contains(a['name'])) return 6;
          loaded[a['name']!] = a['text']!;
      }
      return null;
    });
    directory = CallDirectory();
    s = AppState(
      await memoryDb(),
      IosNative(directory),
      presetRepo(),
      directory: directory,
      callerNames: (own, spam, kinds) => callerNames(
        lookupAppLocalizations(const Locale('vi')),
        own,
        spam,
        kinds,
      ),
    );
    await s.init();
  });

  tearDown(() async {
    await directory.settled();
    await s.db.db.close();
  });

  test('Quy tắc và tên được nạp vào iPhone', () async {
    await s.saveRule(rule('0868'));
    await s.allow('0868000000');
    await s.saveCaller(Caller(so: '0911111111', ten: 'Anh Tư'));
    await directory.settled();
    expect(loaded['chan1'], '84868000001\t84868999999\n');
    expect(loaded['ten'], '84911111111\t=\tAnh Tư\n');
    expect(s.role, RoleStatus.held);
    expect(s.hasCallLog, isFalse);
  });

  test('Tắt chặn thì xoá danh sách chặn, giữ tên', () async {
    await s.saveRule(rule('0868'));
    await s.saveCaller(Caller(so: '0911111111', ten: 'Anh Tư'));
    await s.setEnabled(false);
    await directory.settled();
    expect(loaded['chan1'], isEmpty);
    expect(loaded['ten'], isNotEmpty);
  });

  test('Nhiều quy tắc cần bật thêm danh sách thứ hai', () async {
    await s.saveRule(rule('0868'));
    await s.saveRule(rule('0899'));
    await directory.settled();
    expect(directory.needed, ['chan1', 'chan2']);
    expect(s.role, RoleStatus.missing);
    expect(loaded.keys, isNot(contains('chan2')));
    // Chưa bật thì không phải lỗi nạp.
    expect(directory.failed, isEmpty);

    on.add('chan2');
    await s.resume();
    await directory.settled();
    expect(s.role, RoleStatus.held);
    expect(loaded['chan2'], isNotEmpty);
  });

  test('Quy tắc quá rộng được nêu tên', () async {
    await s.saveRule(rule('024', Rule.anyLength));
    expect(directory.plan.gaps, {'024*': RuleGap.tooWide});
    expect(directory.needed, ['chan1']);
  });

  test('Tên tự đặt đứng trước lời kể của cộng đồng', () {
    final l = lookupAppLocalizations(const Locale('vi'));
    CommunityNumber spam(String so) => CommunityNumber(
      so: so,
      soNguoiBao: 5,
      diem: 1,
      trangThai: CommunityNumber.spam,
      nhan: 'lua_dao',
      capNhat: DateTime(2026),
    );
    final names = callerNames(
      l,
      [
        Caller(so: '0911111111', ten: 'Anh Tư'),
        Caller(so: '0911111112', loai: loaiKhac),
      ],
      [spam('0911111111'), spam('0911111112')],
      const [CommunityKind(so: '0911111113', soNguoiBao: 3, loai: 'giao_hang')],
    );
    expect(names, {
      '0911111111': 'Anh Tư',
      // "Khác" không giúp gì nên không che cảnh báo.
      '0911111112': '5 người báo spam: Lừa đảo',
      '0911111113': 'Có thể là: Giao hàng',
    });
  });
}
