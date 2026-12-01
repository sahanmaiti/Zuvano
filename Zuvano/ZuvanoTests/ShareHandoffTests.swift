import Foundation
import Testing
@testable import Zuvano

@Suite struct ShareHandoffTests {
    @Test func roundTripTextHandoff() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("zuvano-handoff-tests-\(UUID().uuidString)", isDirectory: true)
        let store = ShareHandoffStore(handoffDirectoryURL: directory)

        let writeResult = try store.write(source: .sharedText("Meet Friday at 7"))
        let loaded = try store.load(token: writeResult.token)

        #expect(loaded.type == .shareText)
        #expect(loaded.text == "Meet Friday at 7")
        #expect(loaded.imageData == nil)

        store.delete(token: writeResult.token)
        #expect(store.pendingTokens().isEmpty)
    }

    @Test func roundTripImageHandoff() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("zuvano-handoff-tests-\(UUID().uuidString)", isDirectory: true)
        let store = ShareHandoffStore(handoffDirectoryURL: directory)
        let imageBytes = Data([0x89, 0x50, 0x4E, 0x47])

        let writeResult = try store.write(source: .sharedImage(imageBytes))
        let loaded = try store.load(token: writeResult.token)

        #expect(loaded.type == .shareImage)
        #expect(loaded.imageData == imageBytes)

        store.delete(token: writeResult.token)
        #expect(store.pendingTokens().isEmpty)
    }

    @Test func pendingTokensAreOldestFirstAndStaleOrphanImagesAreRemoved() throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? files.removeItem(at: directory) }
        let store = ShareHandoffStore(handoffDirectoryURL: directory)
        let newer = try store.write(source: .sharedText("Check the estimate")).token
        let older = try store.write(source: .sharedText("Call the venue")).token
        let olderManifest = directory.appendingPathComponent("\(older.uuidString).json")
        try files.setAttributes([.modificationDate: Date.now.addingTimeInterval(-60)], ofItemAtPath: olderManifest.path)
        let orphan = directory.appendingPathComponent("\(UUID().uuidString).img")
        try Data([1]).write(to: orphan)
        try files.setAttributes([.modificationDate: Date.distantPast], ofItemAtPath: orphan.path)

        #expect(store.pendingTokens() == [older, newer])
        store.deleteStale()
        #expect(!files.fileExists(atPath: orphan.path))
        #expect(store.pendingTokens() == [older, newer])
    }

    @Test func parsesHandoffURL() {
        let token = UUID()
        let url = URL(string: "zuvano://handoff/\(token.uuidString)")!
        #expect(ShareHandoffStore.parseHandoffToken(from: url) == token)
    }
}
