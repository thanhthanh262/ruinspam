import CallKit
import Flutter
import UIKit

/// Phía native của `lib/services/call_directory.dart`.
enum CallDirectoryChannel {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "vn.thanh.ruinspam/directory", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "enabled":
        enabled(call.arguments as? [String] ?? [], result)
      case "load":
        guard let args = call.arguments as? [String: String],
          let name = args["name"], let text = args["text"]
        else { return result(FlutterMethodNotImplemented) }
        load(name, text, result)
      case "openSettings":
        CXCallDirectoryManager.sharedInstance.openSettings { error in
          DispatchQueue.main.async { result(error == nil) }
        }
      case "openUrl":
        guard let text = call.arguments as? String, let url = URL(string: text) else {
          return result(false)
        }
        UIApplication.shared.open(url) { result($0) }
      case "takeShared":
        result(SharedText.inGroup?.take())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func identifier(_ name: String) -> String {
    "\(Bundle.main.bundleIdentifier!).\(name)"
  }

  /// Những extension trong `names` mà người dùng đã bật trong Cài đặt.
  private static func enabled(_ names: [String], _ result: @escaping FlutterResult) {
    let group = DispatchGroup()
    var on: [String] = []
    for name in names {
      group.enter()
      CXCallDirectoryManager.sharedInstance.getEnabledStatusForExtension(
        withIdentifier: identifier(name)
      ) { status, _ in
        DispatchQueue.main.async {
          if status == .enabled { on.append(name) }
          group.leave()
        }
      }
    }
    group.notify(queue: .main) { result(on) }
  }

  /// Ghi danh sách rồi bảo iOS nạp lại. Trả về null khi xong, hoặc mã lỗi của
  /// CallKit. Danh sách đã nạp thành công thì không nạp lại: một danh sách đầy
  /// mất hàng chục giây.
  private static func load(_ name: String, _ text: String, _ result: @escaping FlutterResult) {
    let loaded = "loaded.\(name)"
    guard let url = DirectoryList.url(name) else {
      return result(CXErrorCodeCallDirectoryManagerError.unknown.rawValue)
    }
    do {
      if try DirectoryList.read(name) != text {
        UserDefaults.standard.set(false, forKey: loaded)
        // Extension có thể chạy khi máy đang khoá, sau lần mở khoá đầu tiên.
        try Data(text.utf8).write(
          to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
      }
    } catch {
      return result(CXErrorCodeCallDirectoryManagerError.unknown.rawValue)
    }
    if UserDefaults.standard.bool(forKey: loaded) { return result(nil) }
    CXCallDirectoryManager.sharedInstance.reloadExtension(withIdentifier: identifier(name)) {
      error in
      DispatchQueue.main.async {
        UserDefaults.standard.set(error == nil, forKey: loaded)
        result(error.map { ($0 as NSError).code })
      }
    }
  }
}
