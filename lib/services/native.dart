import 'package:flutter/services.dart';

enum RoleStatus { held, missing, unavailable }

/// Cầu nối tới MainActivity.kt.
class Native {
  static const _ch = MethodChannel('vn.thanh.chandauso/native');

  /// Gọi [onShared] khi có số được chia sẻ tới, [onUrl] khi có liên kết cần
  /// kiểm tra, [onNumber] khi người dùng bấm thông báo tên người gọi, lúc app
  /// đang mở.
  void listen({
    required void Function() onShared,
    required void Function() onUrl,
    required void Function() onNumber,
  }) => _ch.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'sharedTextReady':
        onShared();
      case 'urlReady':
        onUrl();
      case 'numberReady':
        onNumber();
    }
  });

  Future<RoleStatus> roleStatus() => _role('roleStatus');
  Future<RoleStatus> requestRole() => _role('requestRole');
  Future<RoleStatus> _role(String method) async =>
      RoleStatus.values.byName((await _ch.invokeMethod<String>(method))!);

  Future<bool> requestNotifications() async =>
      await _ch.invokeMethod<bool>('requestNotifications') ?? false;

  /// Có được hiện tên đè lên màn hình cuộc gọi không. Từ Android 11 hệ thống
  /// tự cấp cho app giữ vai trò sàng lọc cuộc gọi.
  Future<bool> canOverlay() async =>
      await _ch.invokeMethod<bool>('canOverlay') ?? false;

  /// False nếu máy không có màn hình cài đặt này.
  Future<bool> openOverlaySettings() async =>
      await _ch.invokeMethod<bool>('openOverlaySettings') ?? false;

  /// Máy có vân tay hoặc khuôn mặt đã cài đặt.
  Future<bool> canBiometric() async =>
      await _ch.invokeMethod<bool>('canBiometric') ?? false;

  /// Hộp thoại sinh trắc học của Android. [cancel] là chữ trên nút dùng cách
  /// khác. False nếu người dùng không qua được hoặc bỏ.
  Future<bool> authenticate(String title, String cancel) async =>
      await _ch.invokeMethod<bool>('authenticate', {
        'title': title,
        'cancel': cancel,
      }) ??
      false;

  /// Báo service đọc lại quy tắc từ SQLite.
  Future<void> reload() => _ch.invokeMethod('reload');

  Future<String?> takeSharedText() => _ch.invokeMethod('takeSharedText');

  /// Liên kết người dùng vừa bấm, nếu app được mở từ một liên kết.
  Future<String?> takeUrl() => _ch.invokeMethod('takeUrl');

  /// Số vừa gọi, nếu app được mở từ thông báo tên người gọi.
  Future<String?> takeNumber() => _ch.invokeMethod('takeNumber');

  /// Chuyển [url] sang trình duyệt. False nếu máy không có trình duyệt nào.
  Future<bool> openUrl(String url) async =>
      await _ch.invokeMethod<bool>('openUrl', url) ?? false;

  /// Dữ liệu của bản Kotlin cũ (SharedPreferences).
  Future<(bool, List<String>)> legacy() async {
    final m = (await _ch.invokeMapMethod<String, Object?>('legacy'))!;
    return (m['enabled'] as bool, (m['prefixes'] as List).cast<String>());
  }
}
