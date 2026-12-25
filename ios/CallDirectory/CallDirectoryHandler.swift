import CallKit

/// Nạp danh sách của một extension vào hệ thống. Mọi extension dùng chung file
/// này; khoá `DirectoryName` trong Info.plist cho biết phải đọc danh sách nào.
///
/// iOS không gọi app lúc có cuộc gọi mà tự tra danh sách đã nạp ở đây.
final class CallDirectoryHandler: CXCallDirectoryProvider {
  override func beginRequest(with context: CXCallDirectoryExtensionContext) {
    do {
      guard let name = Bundle.main.object(forInfoDictionaryKey: "DirectoryName") as? String
      else { throw DirectoryList.BadLine() }
      let entries = try DirectoryList.parse(DirectoryList.read(name))
      if context.isIncremental {
        context.removeAllBlockingEntries()
        context.removeAllIdentificationEntries()
      }
      entries.forEach { Self.add($0, to: context) }
      context.completeRequest()
    } catch {
      // Giữ danh sách hệ thống đang có thay vì xoá trắng.
      context.cancelRequest(withError: error)
    }
  }

  private static func add(_ entry: DirectoryList.Entry, to context: CXCallDirectoryExtensionContext)
  {
    switch entry {
    case .name(let number, let label):
      context.addIdentificationEntry(withNextSequentialPhoneNumber: number, label: label)
    case .block(let range):
      // Một dải có thể tới hàng triệu số, mà extension chỉ có vài MB bộ nhớ.
      var next = range.lowerBound
      while next <= range.upperBound {
        let end = min(next + 9_999, range.upperBound)
        autoreleasepool {
          for number in next...end {
            context.addBlockingEntry(withNextSequentialPhoneNumber: number)
          }
        }
        next = end + 1
      }
    }
  }
}
