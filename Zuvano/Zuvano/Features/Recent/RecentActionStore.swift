import Foundation
import Observation

enum RecentActionClearRange: CaseIterable, Hashable, Sendable {
    case last15Minutes
    case lastHour
    case last24Hours
    case all

    var title: String {
        switch self {
        case .last15Minutes:
            "Last 15 Minutes"
        case .lastHour:
            "Last Hour"
        case .last24Hours:
            "Last 24 Hours"
        case .all:
            "All"
        }
    }

    var systemImage: String {
        switch self {
        case .last15Minutes:
            "clock"
        case .lastHour:
            "clock.arrow.circlepath"
        case .last24Hours:
            "calendar"
        case .all:
            "trash"
        }
    }

    fileprivate var timeInterval: TimeInterval? {
        switch self {
        case .last15Minutes:
            15 * 60
        case .lastHour:
            60 * 60
        case .last24Hours:
            24 * 60 * 60
        case .all:
            nil
        }
    }
}

/// Persists a short, capped list of successfully created actions for the Home "Recent" section.
///
/// Stores outcome metadata only (see `RecentActionItem`). No conversation content is retained.
@Observable
@MainActor
final class RecentActionStore {
    private(set) var items: [RecentActionItem] = []

    private let defaults: UserDefaults
    private let storageKey = "zuvano.recentActions.v1"
    private let maxItems = 20

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    func record(_ draft: ActionDraftSnapshot) {
        let item = RecentActionItem(
            title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
            whenText: ZuvanoDateFormatting.whenLine(for: draft),
            location: draft.location,
            actionKind: draft.actionKind,
            intentKind: draft.intentKind,
            createdAt: .now
        )
        guard !item.title.isEmpty else { return }

        items.insert(item, at: 0)
        if items.count > maxItems {
            items = Array(items.prefix(maxItems))
        }
        save()
    }

    func clear(_ range: RecentActionClearRange, now: Date = .now) {
        if let timeInterval = range.timeInterval {
            let cutoff = now.addingTimeInterval(-timeInterval)
            items.removeAll { $0.createdAt >= cutoff }
        } else {
            items = []
        }
        save()
    }

    func update(_ item: RecentActionItem) {
        guard !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let index = items.firstIndex(where: { $0.id == item.id }) else {
            return
        }

        items[index] = item
        save()
    }

    func delete(_ item: RecentActionItem) {
        let previousCount = items.count
        items.removeAll { $0.id == item.id }
        guard items.count != previousCount else { return }
        save()
    }

    private func load() {
        guard let data = defaults.data(forKey: storageKey) else { return }
        guard let decoded = try? JSONDecoder().decode([RecentActionItem].self, from: data) else { return }
        items = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
