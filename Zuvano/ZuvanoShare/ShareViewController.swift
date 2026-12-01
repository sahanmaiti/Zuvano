import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    private let statusLabel = UILabel()
    private var didResolveOpen = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        statusLabel.text = "Opening Zuvano…"
        statusLabel.textAlignment = .center
        statusLabel.font = .preferredFont(forTextStyle: .body)
        statusLabel.numberOfLines = 0
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)

        NSLayoutConstraint.activate([
            statusLabel.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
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
            showHandoffFailure()
        }
    }

    @MainActor
    private func openContainingApp(with url: URL) {
        guard let application = applicationFromResponderChain() else {
            showHandoffFailure()
            return
        }

        application.open(url, options: [:]) { [weak self] success in
            Task { @MainActor in
                self?.resolveOpen(success: success)
            }
        }

        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            self?.resolveOpen(success: false)
        }
    }

    @MainActor
    private func resolveOpen(success: Bool) {
        guard !didResolveOpen else { return }
        didResolveOpen = true

        if success {
            finish()
        } else {
            showHandoffFailure()
        }
    }

    @MainActor
    private func applicationFromResponderChain() -> UIApplication? {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                return application
            }
            responder = current.next
        }
        return nil
    }

    @MainActor
    private func showHandoffFailure() {
        statusLabel.text = "Couldn't open that share. Try pasting the text instead."
        Task {
            try? await Task.sleep(for: .seconds(2))
            finish()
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
