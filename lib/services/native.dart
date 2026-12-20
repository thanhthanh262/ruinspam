import 'package:flutter/services.dart';

enum RoleStatus { held, missing, unavailable }

/// Cầu nối tới MainActivity.kt.
class Native {
  static const _ch = MethodChannel('vn.thanh.chandauso/native');

  /// Gọi [onShared] mỗi khi có số được chia sẻ tới lúc app đang mở.
  void listen(void Function() onShared) =>
      _ch.setMethodCallHandler((call) async {
        if (call.method == 'sharedTextReady') onShared();
      });

  Future<RoleStatus> roleStatus() => _role('roleStatus');
  Future<RoleStatus> requestRole() => _role('requestRole');
  Future<RoleStatus> _role(String method) async =>
      RoleStatus.values.byName((await _ch.invokeMethod<String>(method))!);

  Future<bool> requestNotifications() async =>
      await _ch.invokeMethod<bool>('requestNotifications') ?? false;

  /// Báo service đọc lại quy tắc từ SQLite.
  Future<void> reload() => _ch.invokeMethod('reload');

  Future<String?> takeSharedText() => _ch.invokeMethod('takeSharedText');

  /// Dữ liệu của bản Kotlin cũ (SharedPreferences).
  Future<(bool, List<String>)> legacy() async {
    final m = (await _ch.invokeMapMethod<String, Object?>('legacy'))!;
    return (m['enabled'] as bool, (m['prefixes'] as List).cast<String>());
  }
}
