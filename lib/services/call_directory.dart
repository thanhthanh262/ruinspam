import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/call_plan.dart';
import 'native.dart';

/// Phần chặn và hiện tên trên iPhone. Thay cho service Kotlin của Android:
/// app nạp sẵn danh sách số vào các extension, rồi iOS tự tra khi có cuộc gọi.
/// Phía native: ios/Runner/CallDirectoryChannel.swift.
class CallDirectory extends ChangeNotifier {
  static const _ch = MethodChannel('vn.thanh.ruinspam/directory');

  /// Extension hiện tên. Các extension chặn là chan1, chan2...
  static const nameList = 'ten';
  static final _blockLists = [
    for (var i = 1; i <= CallPlan.extensions; i++) 'chan$i',
  ];

  CallPlan plan = const CallPlan([], {});

  /// Extension người dùng đã bật trong Cài đặt của iPhone.
  Set<String> enabled = {};

  /// Đã bật nhưng iOS không nhận danh sách, nên danh sách cũ còn hiệu lực.
  Set<String> failed = {};

  /// Đang nạp. Danh sách hàng triệu số có thể mất vài phút.
  bool loading = false;

  /// Các extension chặn cần bật. Chưa có quy tắc vẫn cần cái đầu tiên, để
  /// người dùng cấp quyền một lần lúc mới cài.
  List<String> get needed =>
      _blockLists.take(plan.blocks.isEmpty ? 1 : plan.blocks.length).toList();

  bool get canBlock => needed.every(enabled.contains);
  bool get canName => enabled.contains(nameList);

  Map<String, String> _wanted = {};
  Future<void>? _running;

  /// Nạp [plan] và [names] (số -> tên). Trả về ngay khi biết trạng thái; việc
  /// nạp chạy tiếp phía sau.
  Future<void> sync(CallPlan plan, Map<String, String> names) async {
    this.plan = plan;
    _wanted = {
      nameList: encodeNames(names),
      // Extension không dùng tới cũng nạp, để xoá danh sách cũ của nó.
      for (final (i, name) in _blockLists.indexed)
        name: i < plan.blocks.length ? encodeBlocks(plan.blocks[i]) : '',
    };
    await refresh();
    _start();
  }

  /// Đọc lại những extension nào đang bật.
  Future<void> refresh() async {
    enabled = {
      ...?await _ch.invokeListMethod<String>('enabled', [
        nameList,
        ..._blockLists,
      ]),
    };
    notifyListeners();
  }

  /// Nạp lại những gì chưa nạp được, ví dụ extension vừa được bật.
  Future<void> resume() async {
    await refresh();
    _start();
  }

  void _start() {
    if (!loading) _running = _run();
  }

  /// Đợi nạp xong. Chỉ dùng trong test.
  @visibleForTesting
  Future<void> settled() async => _running;

  Future<void> _run() async {
    loading = true;
    notifyListeners();
    final done = <String, String>{};
    try {
      // Quy tắc có thể đổi trong lúc nạp, nên luôn đọc lại danh sách mới nhất.
      while (true) {
        final next = _wanted.entries
            .where((e) => done[e.key] != e.value)
            .firstOrNull;
        if (next == null) break;
        done[next.key] = next.value;
        final error = await _ch.invokeMethod<int>('load', {
          'name': next.key,
          'text': next.value,
        });
        failed = error == null || !enabled.contains(next.key)
            ? ({...failed}..remove(next.key))
            : {...failed, next.key};
      }
    } on PlatformException catch (e) {
      debugPrint('$e');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Lấy ra lần chia sẻ cũ nhất từ Share Extension, null khi đã hết.
  Future<String?> takeShared() => _ch.invokeMethod<String>('takeShared');

  Future<bool> openSettings() async =>
      await _ch.invokeMethod<bool>('openSettings') ?? false;

  Future<bool> openUrl(String url) async =>
      await _ch.invokeMethod<bool>('openUrl', url) ?? false;
}

/// [Native] trên iPhone: vai trò sàng lọc cuộc gọi là các extension đã bật.
/// Những thứ iOS không có (thông báo lúc gọi, mở liên kết) thì để trống. Nội
/// dung chia sẻ không được báo ngay, app phải tự hỏi mỗi lần được mở lại.
class IosNative extends Native {
  IosNative(this.directory);
  final CallDirectory directory;

  @override
  void listen({
    required void Function() onShared,
    required void Function() onUrl,
    required void Function() onNumber,
  }) {}

  @override
  Future<RoleStatus> roleStatus() async =>
      directory.canBlock ? RoleStatus.held : RoleStatus.missing;

  @override
  Future<RoleStatus> requestRole() async {
    await directory.openSettings();
    return roleStatus();
  }

  /// iOS tự hiện tên trên màn hình cuộc gọi, không qua thông báo.
  @override
  Future<bool> requestNotifications() async => directory.canName;
  @override
  Future<bool> canOverlay() async => directory.canName;
  @override
  Future<bool> openOverlaySettings() => directory.openSettings();

  /// [AppState] nạp danh sách qua [CallDirectory.sync].
  @override
  Future<void> reload() async {}

  @override
  Future<String?> takeSharedText() => directory.takeShared();
  @override
  Future<String?> takeUrl() async => null;
  @override
  Future<String?> takeNumber() async => null;
  @override
  Future<bool> openUrl(String url) => directory.openUrl(url);
  @override
  Future<(bool, List<String>)> legacy() async => (true, const <String>[]);
}
