import Foundation

enum AppGroupConstants: Sendable {
    nonisolated static let identifier = "group.com.zuvano.app"
    nonisolated static let handoffDirectoryName = "zuvano-handoff"
    nonisolated static let urlScheme = "zuvano"
    nonisolated static let handoffHost = "handoff"
    /// Unopened shares older than this are deleted on stale sweep. People open Zuvano
    /// themselves after sharing, so this bounds retention without losing a share overnight.
    nonisolated static let handoffMaxAge: TimeInterval = 7 * 24 * 60 * 60
}
