import Foundation
import SwiftData

enum ZuvanoModelContainer: Sendable {
    nonisolated static func make() throws -> ModelContainer {
        let schema = Schema([IntakeRecord.self, ActionDraftRecord.self])

        guard let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else {
            let configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            return try ModelContainer(for: schema, configurations: configuration)
        }

        let storeDirectory = appSupport.appendingPathComponent("ZuvanoStore", isDirectory: true)
        try FileManager.default.createDirectory(
            at: storeDirectory,
            withIntermediateDirectories: true
        )
        ZuvanoBackupExclusion.excludeFromBackup(storeDirectory)

        let storeURL = storeDirectory.appendingPathComponent("default.store")
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: configuration)
        // The store file and its sidecars are created by SwiftData after the directory exists.
        ZuvanoBackupExclusion.excludeFromBackup(storeDirectory)
        return container
    }
}
