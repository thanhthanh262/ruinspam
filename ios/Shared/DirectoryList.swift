import Foundation

/// Danh sách số app ghi ra cho extension Call Directory đọc, qua App Group.
/// `lib/models/call_plan.dart` tạo nội dung; đổi định dạng thì sửa cả hai nơi.
///
/// Mỗi dòng là `đầu<tab>cuối` (dải số cần chặn, tính cả hai đầu) hoặc
/// `số<tab>=<tab>tên` (số cần hiện tên). Số gồm mã nước, không có dấu +, và
/// tăng dần vì CallKit từ chối cả danh sách nếu sai thứ tự.
enum DirectoryList {
  static let group = "group.vn.thanh.ruinspam"

  enum Entry: Equatable {
    case block(ClosedRange<Int64>)
    case name(Int64, String)
  }

  struct BadLine: Error {}

  static func parse(_ text: String) throws -> [Entry] {
    var last: Int64 = 0
    return try text.split(separator: "\n").map { line in
      let parts = line.split(separator: "\t", maxSplits: 2)
      guard parts.count > 1, let start = Int64(parts[0]), start > last else {
        throw BadLine()
      }
      if parts.count == 3, parts[1] == "=" {
        last = start
        return .name(start, String(parts[2]))
      }
      guard parts.count == 2, let end = Int64(parts[1]), end >= start else {
        throw BadLine()
      }
      last = end
      return .block(start...end)
    }
  }

  static func url(_ name: String) -> URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: group)?
      .appendingPathComponent("\(name).txt")
  }

  /// Rỗng khi app chưa ghi gì, ví dụ người dùng bật extension trước khi mở app.
  static func read(_ name: String) throws -> String {
    guard let url = url(name), FileManager.default.fileExists(atPath: url.path) else {
      return ""
    }
    return try String(contentsOf: url, encoding: .utf8)
  }
}
