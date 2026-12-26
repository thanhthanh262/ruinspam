import XCTest

final class ShareUITests: XCTestCase {
  func snap(_ name: String) {
    try? XCUIScreen.main.screenshot().image.jpegData(compressionQuality: 0.5)?
      .write(to: URL(fileURLWithPath: "/tmp/anh-\(name).jpg"))
  }
  func need(_ e: XCUIElement, _ name: String, _ app: XCUIApplication, _ t: TimeInterval = 30) {
    let ok = e.waitForExistence(timeout: t)
    print("@@KQ \(ok ? "DAT" : "HONG") \(name)")
    if !ok { snap("hong-\(name)"); print(app.debugDescription); XCTFail(name) }
  }
  func any(_ app: XCUIApplication, _ text: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
  }

  func testShareContact() {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "vn.thanh.ruinspam")
    app.launch()
    need(app.buttons["Tiếp tục"], "mo-app", app, 90)
    app.buttons["Tiếp tục"].tap()
    app.buttons["Để sau"].tap(); sleep(2)
    app.buttons["Để sau"].tap()
    let log = any(app, "Nhật ký")
    need(log, "tab-nhat-ky", app); log.tap(); sleep(2); snap("1-nhat-ky-trong")

    let c = XCUIApplication(bundleIdentifier: "com.apple.MobileAddressBook")
    c.launch()
    let who = c.staticTexts["Kate Bell"]
    need(who, "danh-ba", c); who.tap()
    let share = any(c, "Share Contact")
    for _ in 0..<4 where !share.isHittable { c.swipeUp(); sleep(1) }
    need(share, "nut-chia-se", c); share.tap(); sleep(3); snap("2-chon-truong")
    let done = c.buttons["Done"]
    if done.exists && !any(c, "RuinSpam").exists { done.tap(); sleep(3) }
    snap("3-bang-chia-se")
    let us = any(c, "RuinSpam")
    need(us, "co-ruinspam-trong-bang", c); us.tap()
    need(any(c, "Đã lưu"), "extension-luu-duoc", c); snap("4-da-luu")
    c.buttons["Xong"].tap(); sleep(1)

    app.activate()
    need(any(app, "555"), "app-mo-dung-so", app); sleep(2); snap("5-tra-cuu")
    app.buttons.firstMatch.tap(); sleep(2)
    need(any(app, "Số bạn đã chia sẻ"), "danh-sach-da-chia-se", app); snap("6-nhat-ky")
  }
}
