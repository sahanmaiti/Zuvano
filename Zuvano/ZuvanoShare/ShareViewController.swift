import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    /// Figma `65:7015` Opening and `65:7074` Failure: art, a serif title and one line of body copy.
    private let artView = UIImageView()
    private let titleLabel = UILabel()
    private let bodyLabel = UILabel()
    private let doneButton = UIButton(type: .system)
    private var phase = Phase.opening

    private enum Phase { case opening, ready, failed }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ShareStyle.paper

        artView.contentMode = .scaleAspectFit
        artView.isAccessibilityElement = false
        for label in [titleLabel, bodyLabel] {
            label.textAlignment = .center
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
        }
        titleLabel.accessibilityTraits = .header

        var done = UIButton.Configuration.filled()
        done.title = "Done"
        done.baseBackgroundColor = ShareStyle.ink
        done.baseForegroundColor = ShareStyle.paper
        done.cornerStyle = .capsule
        done.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 40, bottom: 14, trailing: 40)
        doneButton.configuration = done
        doneButton.addAction(UIAction { [weak self] _ in self?.finish() }, for: .touchUpInside)
        doneButton.isHidden = true

        let stack = UIStackView(arrangedSubviews: [artView, titleLabel, bodyLabel, doneButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.setCustomSpacing(27, after: artView)
        stack.setCustomSpacing(21, after: titleLabel)
        stack.setCustomSpacing(28, after: bodyLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            titleLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
            bodyLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])

        render()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self, UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.render()
        }
    }

    private func render() {
        doneButton.isHidden = phase != .ready
        switch phase {
        case .failed:
            // Drawn as a bitmap, so resolve the tile's colors in this view's appearance.
            traitCollection.performAsCurrent { artView.image = ShareStyle.warningTile() }
            titleLabel.attributedText = ShareStyle.title("Couldn’t save that share")
            bodyLabel.attributedText = ShareStyle.body("Try pasting the text instead.")
        case .ready:
            artView.image = UIImage(named: "PaperBoat")
            titleLabel.attributedText = ShareStyle.title("Ready in Zuvano")
            bodyLabel.attributedText = ShareStyle.body("Open Zuvano to review your plans.")
        case .opening:
            artView.image = UIImage(named: "PaperBoat")
            titleLabel.attributedText = ShareStyle.title("Opening Zuvano…")
            bodyLabel.attributedText = ShareStyle.body("Your message is ready to review in Zuvano.")
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        Task { await captureAndHandoff() }
    }

    @MainActor
    private func captureAndHandoff() async {
        guard let extensionContext else {
            finish()
            return
        }

        do {
            let result = try await writeHandoff(from: extensionContext)
            openContainingApp(with: result.openURL)
        } catch {
            show(.failed)
        }
    }

    /// Share extensions aren't a supported host for `open`, so this usually reports `false` (and the saved share
    /// is picked up when the user opens Zuvano). If a host does open the app, the sheet just closes.
    @MainActor
    private func openContainingApp(with url: URL) {
        guard let extensionContext else {
            show(.ready)
            return
        }

        extensionContext.open(url) { [weak self] success in
            Task { @MainActor in
                if success { self?.finish() } else { self?.show(.ready) }
            }
        }

        // shortcut: some hosts never call back; show the ready card after 1.5 s, upgrade if the host's behavior changes.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            if self?.phase == .opening { self?.show(.ready) }
        }
    }

    @MainActor
    private func show(_ next: Phase) {
        guard phase == .opening else { return }
        phase = next
        UIView.transition(with: view, duration: 0.2, options: .transitionCrossDissolve) { self.render() }
        UIAccessibility.post(notification: .screenChanged, argument: titleLabel)
        if next == .failed {
            Task {
                try? await Task.sleep(for: .seconds(2))
                finish()
            }
        }
    }

    @MainActor
    private func finish() {
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }

    private func writeHandoff(from context: NSExtensionContext) async throws -> ShareHandoffWriteResult {
        let items = context.inputItems.compactMap { $0 as? NSExtensionItem }

        for item in items {
            for provider in item.attachments ?? [] {
                try Task.checkCancellation()
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                   let value = try? await loadItem(from: provider, type: UTType.plainText.identifier),
                   let text = value.plainText?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !text.isEmpty {
                    return try ShareHandoffWriter.write(text: text)
                }

                if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier),
                   let value = try? await loadItem(from: provider, type: UTType.image.identifier) {
                    switch value {
                    case .data(let data) where !data.isEmpty:
                        return try ShareHandoffWriter.write(imageData: data)
                    case .url(let url) where url.isFileURL:
                        if let data = try? Data(contentsOf: url), !data.isEmpty {
                            return try ShareHandoffWriter.write(imageData: data)
                        }
                    default:
                        break
                    }
                }
            }
        }

        // Some hosts provide selected text with no attachment. Prefer an actual payload over a preview.
        for item in items {
            if let text = item.attributedContentText?.string.trimmingCharacters(in: .whitespacesAndNewlines),
               !text.isEmpty {
                return try ShareHandoffWriter.write(text: text)
            }
        }

        throw ShareHandoffWriteError.invalidPayload
    }

    private func loadItem(from provider: NSItemProvider, type: String) async throws -> LoadedHandoffItem {
        try await withCheckedThrowingContinuation { continuation in
            provider.loadItem(forTypeIdentifier: type, options: nil) { item, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                if let text = item as? String {
                    continuation.resume(returning: .text(text))
                } else if let text = item as? NSAttributedString {
                    continuation.resume(returning: .text(text.string))
                } else if let data = item as? Data {
                    continuation.resume(returning: .data(data))
                } else if let url = item as? URL {
                    continuation.resume(returning: .url(url))
                } else if let image = item as? UIImage, let data = image.pngData() {
                    continuation.resume(returning: .data(data))
                } else {
                    continuation.resume(throwing: ShareHandoffWriteError.invalidPayload)
                }
            }
        }
    }
}

/// Mirrors the app's `ZuvanoColors` and type styles; the extension can't import the app's design system.
private enum ShareStyle {
    static let paper = color(light: 0xF8F7F2, dark: 0x101623)
    static let ink = color(light: 0x141E35, dark: 0xF7F7F1)
    static let body = color(light: 0x535D71, dark: 0xBDC7D9)
    static let sand = color(light: 0xFFF1D5, dark: 0x49371D)
    static let warningInk = color(light: 0x944F05, dark: 0xFFD18D)

    /// Figma `section`: Newsreader Medium 29/35, tracking −1.
    static func title(_ text: String) -> NSAttributedString {
        styled(text, font: "Newsreader-Medium", size: 29, lineHeight: 35, tracking: -1, style: .title1, color: ink)
    }

    /// Figma `detail`: DM Sans Regular 16/22, tracking −0.25.
    static func body(_ text: String) -> NSAttributedString {
        styled(text, font: "DMSans-Regular", size: 16, lineHeight: 22, tracking: -0.25, style: .callout, color: body)
    }

    /// Figma failure art: a 72 pt sand tile with a warning triangle.
    static func warningTile() -> UIImage {
        let side: CGFloat = 72
        let symbol = UIImage(systemName: "exclamationmark.triangle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .medium))
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            sand.setFill()
            UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: side, height: side), cornerRadius: 20).fill()
            if let symbol = symbol?.withTintColor(warningInk, renderingMode: .alwaysOriginal) {
                symbol.draw(at: CGPoint(x: (side - symbol.size.width) / 2, y: (side - symbol.size.height) / 2))
            }
        }
    }

    private static func styled(
        _ text: String, font name: String, size: CGFloat, lineHeight: CGFloat, tracking: CGFloat,
        style: UIFont.TextStyle, color: UIColor
    ) -> NSAttributedString {
        let metrics = UIFontMetrics(forTextStyle: style)
        let base = UIFont(name: name, size: size) ?? .preferredFont(forTextStyle: style)
        let font = metrics.scaledFont(for: base)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = max(0, metrics.scaledValue(for: lineHeight) - font.lineHeight)
        return NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: color, .kern: metrics.scaledValue(for: tracking), .paragraphStyle: paragraph,
        ])
    }

    private static func color(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) }
    }

    private static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1
        )
    }
}

private enum LoadedHandoffItem: Sendable {
    case text(String)
    case data(Data)
    case url(URL)

    var plainText: String? {
        switch self {
        case .text(let text): text
        case .data(let data): String(data: data, encoding: .utf8)
        case .url(let url) where url.isFileURL: try? String(contentsOf: url, encoding: .utf8)
        case .url: nil
        }
    }
}
