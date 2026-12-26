import Foundation

/// Những gì người dùng chia sẻ sang RuinSpam, chờ app đọc. Extension ghi vào
/// App Group, mỗi lần chia sẻ một file; app đọc xong thì xoá.
struct SharedText {
  let folder: URL

  /// null nếu máy không cho dùng App Group.
  static var inGroup: SharedText? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: DirectoryList.group)
      .map { SharedText(folder: $0.appendingPathComponent("chia-se", isDirectory: true)) }
  }

  /// Đủ cho một vCard không ảnh. Cùng mức với MainActivity.kt.
  static let maxLength = 64 * 1024

  func add(_ text: String, at time: Date = Date()) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    // Tên file có số chữ số cố định nên xếp theo tên là xếp theo thời gian.
    let name = String(format: "%015.0f-%@.txt", time.timeIntervalSince1970 * 1000, UUID().uuidString)
    try Data(text.prefix(Self.maxLength).utf8).write(
      to: folder.appendingPathComponent(name), options: [.atomic, .completeFileProtection])
  }

  /// Lấy ra lần chia sẻ cũ nhất, null khi đã hết.
  func take() -> String? {
    let files =
      (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil))
      ?? []
    for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
      let text = try? String(contentsOf: file, encoding: .utf8)
      try? FileManager.default.removeItem(at: file)
      if let text { return text }
    }
    return nil
  }
}
