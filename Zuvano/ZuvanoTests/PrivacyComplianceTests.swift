import Foundation
import SwiftData
import Testing
@testable import Zuvano

struct PrivacyComplianceTests {
    @Test func privacyPolicyURLAcceptsOnlyHTTPSWithAHost() {
        #expect(ZuvanoPrivacyPolicy.url(in: nil) == nil)
        #expect(ZuvanoPrivacyPolicy.url(in: [:]) == nil)
        #expect(ZuvanoPrivacyPolicy.url(in: [ZuvanoPrivacyPolicy.infoDictionaryKey: ""]) == nil)
        #expect(ZuvanoPrivacyPolicy.url(in: [ZuvanoPrivacyPolicy.infoDictionaryKey: "   "]) == nil)
        #expect(ZuvanoPrivacyPolicy.url(in: [ZuvanoPrivacyPolicy.infoDictionaryKey: "http://zuvano.example/privacy"]) == nil)
        #expect(ZuvanoPrivacyPolicy.url(in: [ZuvanoPrivacyPolicy.infoDictionaryKey: "not a url"]) == nil)
        #expect(ZuvanoPrivacyPolicy.url(in: [ZuvanoPrivacyPolicy.infoDictionaryKey: "https://"]) == nil)

        let url = ZuvanoPrivacyPolicy.url(in: [
            ZuvanoPrivacyPolicy.infoDictionaryKey: " https://zuvano.example/privacy "
        ])
        #expect(url?.absoluteString == "https://zuvano.example/privacy")
    }

    @Test func productionLinksRejectLocalAddresses() {
        let key = ZuvanoPrivacyPolicy.infoDictionaryKey
        #expect(ZuvanoExternalLinks.httpsURL(forKey: key, in: [key: "https://localhost/privacy"]) == nil)
        #expect(ZuvanoExternalLinks.httpsURL(forKey: key, in: [key: "http://127.0.0.1/privacy"]) == nil)
        #expect(ZuvanoExternalLinks.supportEmailURL(in: [
            ZuvanoExternalLinks.supportEmailInfoDictionaryKey: "not-an-email"
        ]) == nil)

        let email = ZuvanoExternalLinks.supportEmailURL(in: [
            ZuvanoExternalLinks.supportEmailInfoDictionaryKey: " sahanmaiti@gmail.com "
        ])
        #expect(email?.absoluteString == "mailto:sahanmaiti@gmail.com")
    }

    @Test func releaseInfoPlistShipsThePublishedPrivacyPolicyURL() {
        let raw = appBundle.object(forInfoDictionaryKey: ZuvanoPrivacyPolicy.infoDictionaryKey) as? String
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        #expect(trimmed == "https://zuvano.sahanmaiti.workers.dev/privacy")
        #expect(ZuvanoPrivacyPolicy.url(in: appBundle.infoDictionary)?.absoluteString == trimmed)
    }

    @Test func releaseInfoPlistShipsTheProductionWebsiteTermsSupportAndEmail() {
        let info = appBundle.infoDictionary
        let links = ZuvanoExternalLinks.links(in: info)
        #expect(links.map(\.title) == ["Privacy Policy", "Website", "Terms of Use", "Support", "Support Email"])
        #expect(links.map(\.url.absoluteString) == [
            "https://zuvano.sahanmaiti.workers.dev/privacy",
            "https://zuvano.sahanmaiti.workers.dev",
            "https://zuvano.sahanmaiti.workers.dev/terms",
            "https://zuvano.sahanmaiti.workers.dev/support",
            "mailto:sahanmaiti@gmail.com"
        ])
        let addresses = links.map { $0.url.absoluteString }
        let joined = addresses.joined(separator: " ")
        #expect(!joined.contains("zuvano-website.sahanmaiti.workers.dev"))
        #expect(!joined.contains("localhost"))
    }

    @Test func backupExclusionCoversTheDirectoryAndFilesInsideIt() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("zuvano-backup-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = root.appendingPathComponent("default.store")
        let wal = root.appendingPathComponent("default.store-wal")
        try Data("store".utf8).write(to: store)
        try Data("wal".utf8).write(to: wal)

        ZuvanoBackupExclusion.excludeFromBackup(root)

        for url in [root, store, wal] {
            let values = try url.resourceValues(forKeys: [.isExcludedFromBackupKey])
            #expect(values.isExcludedFromBackup == true)
        }
    }

    @Test func productionStoreDisablesCloudKitAndExcludesTheStoreDirectory() throws {
        let container = try ZuvanoModelContainer.make()
        let configuration = try #require(container.configurations.first)
        #expect(String(reflecting: configuration.cloudKitDatabase) == String(reflecting: ModelConfiguration.CloudKitDatabase.none))
        #expect(String(reflecting: configuration.cloudKitDatabase) != String(reflecting: ModelConfiguration.CloudKitDatabase.automatic))

        let directory = configuration.url.deletingLastPathComponent()
        #expect(directory.lastPathComponent == "ZuvanoStore")
        let directoryValues = try directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(directoryValues.isExcludedFromBackup == true)

        if FileManager.default.fileExists(atPath: configuration.url.path) {
            let storeValues = try configuration.url.resourceValues(forKeys: [.isExcludedFromBackupKey])
            #expect(storeValues.isExcludedFromBackup == true)
        }
    }

    @Test func appPrivacyManifestDeclaresOnlyTheAPIsTheAppUses() throws {
        let manifest = try privacyManifest(in: appBundle)
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
        let domains = manifest["NSPrivacyTrackingDomains"] as? [Any]
        #expect(domains?.isEmpty == true)
        let collected = manifest["NSPrivacyCollectedDataTypes"] as? [Any]
        #expect(collected?.isEmpty == true)

        let reasons = try accessedAPIReasons(in: manifest)
        #expect(reasons["NSPrivacyAccessedAPICategoryUserDefaults"] == ["CA92.1"])
        #expect(reasons["NSPrivacyAccessedAPICategoryFileTimestamp"] == ["C617.1"])
        #expect(reasons.count == 2)
    }

    @Test func shareExtensionPrivacyManifestDeclaresNoRequiredReasonUse() throws {
        let plugins = try #require(appBundle.builtInPlugInsURL)
        let extensionBundle = try #require(Bundle(url: plugins.appendingPathComponent("ZuvanoShare.appex")))
        let manifest = try privacyManifest(in: extensionBundle)
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
        let collected = manifest["NSPrivacyCollectedDataTypes"] as? [Any]
        #expect(collected?.isEmpty == true)
        let reasons = try accessedAPIReasons(in: manifest)
        #expect(reasons.isEmpty)
    }

    private var appBundle: Bundle { Bundle(for: IntakeRecord.self) }

    private func privacyManifest(in bundle: Bundle) throws -> [String: Any] {
        let url = try #require(
            bundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
            "PrivacyInfo.xcprivacy is missing from \(bundle.bundlePath)"
        )
        let data = try Data(contentsOf: url)
        let object = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try #require(object as? [String: Any])
    }

    private func accessedAPIReasons(in manifest: [String: Any]) throws -> [String: [String]] {
        let accessed = try #require(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        var reasons: [String: [String]] = [:]
        for entry in accessed {
            let type = try #require(entry["NSPrivacyAccessedAPIType"] as? String)
            let values = try #require(entry["NSPrivacyAccessedAPITypeReasons"] as? [String])
            reasons[type] = values
        }
        return reasons
    }
}
