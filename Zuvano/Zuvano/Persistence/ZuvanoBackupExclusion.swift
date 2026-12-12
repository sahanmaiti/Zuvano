import Foundation

/// Marks a file or directory, and everything currently inside a directory, as excluded from backup.
///
/// The flag is not reliable as a directory-only setting: files created inside it need the flag themselves.
enum ZuvanoBackupExclusion {
    nonisolated static func excludeFromBackup(_ root: URL) {
        mark(root)
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return }
        for case let url as URL in enumerator {
            mark(url)
        }
    }

    nonisolated private static func mark(_ url: URL) {
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutableURL = url
        try? mutableURL.setResourceValues(values)
    }
}
