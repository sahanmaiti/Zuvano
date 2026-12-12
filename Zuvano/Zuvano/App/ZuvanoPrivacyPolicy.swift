import Foundation

/// Public website, legal, and support destinations.
///
/// Values come from the app Info.plist so shipping links are not copied through
/// the views. An empty value, a non-HTTPS URL, or a local address produces no link.
enum ZuvanoExternalLinks: Sendable {
    nonisolated static let privacyPolicyInfoDictionaryKey = "ZuvanoPrivacyPolicyURL"
    nonisolated static let websiteInfoDictionaryKey = "ZuvanoWebsiteURL"
    nonisolated static let termsOfUseInfoDictionaryKey = "ZuvanoTermsOfUseURL"
    nonisolated static let supportInfoDictionaryKey = "ZuvanoSupportURL"
    nonisolated static let supportEmailInfoDictionaryKey = "ZuvanoSupportEmail"

    nonisolated struct Link: Identifiable, Sendable {
        enum Kind: String, Sendable {
            case privacyPolicy
            case website
            case termsOfUse
            case support
            case supportEmail
        }

        let kind: Kind
        let title: String
        let systemImage: String
        let url: URL

        var id: String { kind.rawValue }

        var accessibilityHint: String {
            let action: String
            switch kind {
            case .privacyPolicy:
                action = "Opens the privacy policy."
            case .website:
                action = "Opens the Zuvano website."
            case .termsOfUse:
                action = "Opens the terms of use."
            case .support:
                action = "Opens support and frequently asked questions."
            case .supportEmail:
                let address = url.absoluteString.replacingOccurrences(of: "mailto:", with: "")
                action = "Opens Mail to \(address)."
            }
            return "\(action) No calendar, reminders, or photo access is required."
        }
    }

    nonisolated static var current: [Link] {
        links(in: Bundle.main.infoDictionary)
    }

    nonisolated static func links(in infoDictionary: [String: Any]?) -> [Link] {
        var links: [Link] = []
        if let url = httpsURL(forKey: privacyPolicyInfoDictionaryKey, in: infoDictionary) {
            links.append(Link(kind: .privacyPolicy, title: "Privacy Policy", systemImage: "hand.raised.fill", url: url))
        }
        if let url = httpsURL(forKey: websiteInfoDictionaryKey, in: infoDictionary) {
            links.append(Link(kind: .website, title: "Website", systemImage: "safari", url: url))
        }
        if let url = httpsURL(forKey: termsOfUseInfoDictionaryKey, in: infoDictionary) {
            links.append(Link(kind: .termsOfUse, title: "Terms of Use", systemImage: "doc.text", url: url))
        }
        if let url = httpsURL(forKey: supportInfoDictionaryKey, in: infoDictionary) {
            links.append(Link(kind: .support, title: "Support", systemImage: "questionmark.circle", url: url))
        }
        if let url = supportEmailURL(in: infoDictionary) {
            links.append(Link(kind: .supportEmail, title: "Support Email", systemImage: "envelope", url: url))
        }
        return links
    }

    nonisolated static func httpsURL(forKey key: String, in infoDictionary: [String: Any]?) -> URL? {
        guard let trimmed = string(forKey: key, in: infoDictionary), let url = URL(string: trimmed) else { return nil }
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased(), !host.isEmpty else { return nil }
        guard host != "localhost", host != "127.0.0.1" else { return nil }
        return url
    }

    nonisolated static func supportEmailURL(in infoDictionary: [String: Any]?) -> URL? {
        guard let trimmed = string(forKey: supportEmailInfoDictionaryKey, in: infoDictionary) else { return nil }
        let parts = trimmed.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains("."), !trimmed.contains("/") else { return nil }
        return URL(string: "mailto:\(trimmed)")
    }

    private nonisolated static func string(forKey key: String, in infoDictionary: [String: Any]?) -> String? {
        guard let raw = infoDictionary?[key] as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// The production privacy policy URL, read from `ZuvanoPrivacyPolicyURL`.
enum ZuvanoPrivacyPolicy: Sendable {
    nonisolated static let infoDictionaryKey = ZuvanoExternalLinks.privacyPolicyInfoDictionaryKey

    nonisolated static var current: URL? {
        url(in: Bundle.main.infoDictionary)
    }

    nonisolated static func url(in infoDictionary: [String: Any]?) -> URL? {
        ZuvanoExternalLinks.httpsURL(forKey: infoDictionaryKey, in: infoDictionary)
    }
}
