import Testing

@testable import Runner

struct DirectoryListTests {
  @Test func parsesRangesAndNames() throws {
    #expect(
      try DirectoryList.parse("84868000000\t84868999999\n84911111111\t=\tAnh Tư\tshipper\n") == [
        .block(84_868_000_000...84_868_999_999),
        .name(84_911_111_111, "Anh Tư\tshipper"),
      ])
    #expect(try DirectoryList.parse("").isEmpty)
  }

  @Test(arguments: ["84868", "2\t1", "5\t9\n9\t12", "5\t=\tA\n5\t=\tB", "a\tb"])
  func rejectsBadLists(_ text: String) {
    #expect(throws: DirectoryList.BadLine.self) { try DirectoryList.parse(text) }
  }
}

struct SharedTextTests {
  @Test func takesOldestFirstAndOnlyOnce() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let shared = SharedText(folder: folder)
    #expect(shared.take() == nil)
    try shared.add("sau", at: Date(timeIntervalSince1970: 1_800_000_000))
    try shared.add("trước", at: Date(timeIntervalSince1970: 1_700_000_000))
    #expect(shared.take() == "trước")
    #expect(shared.take() == "sau")
    #expect(shared.take() == nil)
  }
}
