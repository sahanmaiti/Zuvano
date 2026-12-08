import UIKit
import UniformTypeIdentifiers

/// Captures shared content into the App Group and stops there.
/// Share extensions can't open their containing app, so Zuvano imports the
/// saved share the next time the person opens it.
final class ShareViewController: UIViewController {
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()
    private let doneButton = UIButton(configuration: .filled())
    private var didStartCapture = false
    private var didFinish = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        titleLabel.text = "Saving…"
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityTraits.insert(.header)

        messageLabel.font = .preferredFont(forTextStyle: .body)
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        var doneConfiguration = UIButton.Configuration.filled()
        doneConfiguration.title = "Done"
        doneConfiguration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFont.preferredFont(forTextStyle: .headline)
            return attributes
        }
        doneButton.configuration = doneConfiguration
        doneButton.isHidden = true
        doneButton.addAction(UIAction { [weak self] _ in self?.finish() }, for: .primaryActionTriggered)

        let stack = UIStackView(arrangedSubviews: [titleLabel, messageLabel, doneButton])
        stack.axis = .vertical
        stack.spacing = 16
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false

        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)
        view.addSubview(scrollView)

        let centered = stack.centerYAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerYAnchor)
        centered.priority = .defaultLow
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40),
            stack.topAnchor.constraint(greaterThanOrEqualTo: scrollView.contentLayoutGuide.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            centered,
            doneButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didStartCapture else { return }
        didStartCapture = true
        Task { await capture() }
    }

    private func capture() async {
        guard let extensionContext else {
            finish()
            return
        }

        do {
            let payload = try await loadPayload(from: extensionContext)
            try await Self.persist(payload)
            show(
                title: "Saved for Zuvano",
                message: "Open Zuvano to review it. Nothing is added to Calendar or Reminders until you approve it."
            )
        } catch {
            show(
                title: "Couldn't save this share",
                message: "Nothing was saved. It may be too large. Copy the text and paste it in Zuvano instead."
            )
        }
    }

    private func show(title: String, message: String) {
        titleLabel.text = title
        messageLabel.text = message
        doneButton.isHidden = false
        UIAccessibility.post(notification: .screenChanged, argument: titleLabel)
    }

    private func finish() {
        guard !didFinish else { return }
        didFinish = true
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }

    private func loadPayload(from context: NSExtensionContext) async throws -> SharePayload {
        let items = context.inputItems.compactMap { $0 as? NSExtensionItem }

        for item in items {
            for provider in item.attachments ?? [] {
                try Task.checkCancellation()
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                   let value = try? await loadItem(from: provider, type: UTType.plainText.identifier) {
                    switch value {
                    case .text(let text) where !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
                        return .text(text)
                    case .data(let data) where !data.isEmpty: return .textData(data)
                    case .url(let url) where url.isFileURL: return .textFile(url)
                    default: break
                    }
                }

                if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier),
                   let value = try? await loadItem(from: provider, type: UTType.image.identifier) {
                    switch value {
                    case .data(let data) where !data.isEmpty: return .imageData(data)
                    case .url(let url) where url.isFileURL: return .imageFile(url)
                    default: break
                    }
                }
            }
        }

        // Some hosts provide selected text with no attachment. Prefer an actual payload over a preview.
        for item in items {
            if let text = item.attributedContentText?.string,
               !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return .text(text)
            }
        }

        throw ShareHandoffWriteError.invalidPayload
    }

    @concurrent
    nonisolated private static func persist(_ payload: SharePayload) async throws {
        switch payload {
        case .text(let text):
            _ = try ShareHandoffWriter.write(text: text)
        case .textData(let data):
            guard let text = String(data: data, encoding: .utf8) else { throw ShareHandoffWriteError.invalidPayload }
            _ = try ShareHandoffWriter.write(text: text)
        case .textFile(let url):
            _ = try ShareHandoffWriter.write(text: try String(contentsOf: url, encoding: .utf8))
        case .imageData(let data):
            _ = try ShareHandoffWriter.write(imageData: data)
        case .imageFile(let url):
            _ = try ShareHandoffWriter.write(imageData: try Data(contentsOf: url, options: .mappedIfSafe))
        }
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

private enum LoadedHandoffItem: Sendable {
    case text(String)
    case data(Data)
    case url(URL)
}

private enum SharePayload: Sendable {
    case text(String)
    case textData(Data)
    case textFile(URL)
    case imageData(Data)
    case imageFile(URL)
}
