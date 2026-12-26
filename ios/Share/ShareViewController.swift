import UIKit
import UniformTypeIdentifiers

/// Mục RuinSpam trong bảng Chia sẻ. Nhận danh thiếp của một cuộc gọi trong mục
/// Gần đây, một đoạn chữ hoặc một liên kết, rồi để lại cho app.
///
/// iOS không cho extension này tự mở app, nên phải nhờ người dùng mở.
@objc(ShareViewController)
class ShareViewController: UIViewController {
  private let label = UILabel()

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground

    label.font = .preferredFont(forTextStyle: .title3)
    label.adjustsFontForContentSizeCategory = true
    label.textAlignment = .center
    label.numberOfLines = 0

    var style = UIButton.Configuration.filled()
    style.title = "Xong"
    style.baseBackgroundColor = UIColor(red: 0.04, green: 0.25, blue: 0.26, alpha: 1)
    style.baseForegroundColor = .white
    style.cornerStyle = .large
    style.buttonSize = .large
    let done = UIButton(
      configuration: style,
      primaryAction: UIAction { [weak self] _ in
        self?.extensionContext?.completeRequest(returningItems: nil)
      })

    let stack = UIStackView(arrangedSubviews: [label, done])
    stack.axis = .vertical
    stack.spacing = 24
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor, constant: 8),
      stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor, constant: -8),
      stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
    ])

    Task { @MainActor in
      let saved = await save()
      label.text =
        saved
        ? "Đã lưu. Mở RuinSpam để xem, chặn hoặc đặt tên."
        : "RuinSpam không đọc được nội dung này."
      UIAccessibility.post(notification: .screenChanged, argument: label)
    }
  }

  private func save() async -> Bool {
    let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
    for provider in items.flatMap({ $0.attachments ?? [] }) {
      if let text = await read(provider) {
        return (try? SharedText.inGroup?.add(text)) != nil
      }
    }
    return false
  }

  private func read(_ provider: NSItemProvider) async -> String? {
    // Danh thiếp cũng là một loại chữ nên phải xét trước.
    for type in [UTType.vCard, .url, .plainText] {
      guard provider.hasItemConformingToTypeIdentifier(type.identifier) else { continue }
      switch try? await provider.loadItem(forTypeIdentifier: type.identifier) {
      case let data as Data:
        return String(data: data, encoding: .utf8)
      case let url as URL where url.isFileURL:
        return try? String(contentsOf: url, encoding: .utf8)
      case let url as URL:
        return url.absoluteString
      case let text as String:
        return text
      default:
        continue
      }
    }
    return nil
  }
}
