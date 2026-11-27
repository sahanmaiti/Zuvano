import Foundation
import Testing
@testable import Zuvano

struct RecentActionStoreTests {
    @Test @MainActor func clearsOnlyTheRequestedRecentWindowAndPersistsTheResult() throws {
        let suiteName = "RecentActionStoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let newest = recentItem(title: "Newest", createdAt: now.addingTimeInterval(-5 * 60))
        let withinHour = recentItem(title: "Within Hour", createdAt: now.addingTimeInterval(-45 * 60))
        let older = recentItem(title: "Older", createdAt: now.addingTimeInterval(-26 * 60 * 60))
        let storageKey = "zuvano.recentActions.v1"
        defaults.set(try JSONEncoder().encode([newest, withinHour, older]), forKey: storageKey)

        let store = RecentActionStore(defaults: defaults)
        store.clear(.last15Minutes, now: now)

        #expect(store.items.map(\.id) == [withinHour.id, older.id])

        let reloadedStore = RecentActionStore(defaults: defaults)
        #expect(reloadedStore.items.map(\.id) == [withinHour.id, older.id])

        reloadedStore.clear(.all, now: now)
        #expect(reloadedStore.items.isEmpty)
    }

    @Test @MainActor func updatesAndDeletesIndividualRecentActions() throws {
        let suiteName = "RecentActionStoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let original = recentItem(title: "Original", createdAt: .now)
        let other = recentItem(title: "Keep", createdAt: .now)
        defaults.set(try JSONEncoder().encode([original, other]), forKey: "zuvano.recentActions.v1")

        let store = RecentActionStore(defaults: defaults)
        var edited = original
        edited.title = "Updated"
        edited.location = "Library"
        store.update(edited)

        #expect(store.items.first?.title == "Updated")
        #expect(store.items.first?.location == "Library")

        store.delete(edited)
        #expect(store.items.map(\.id) == [other.id])

        let reloadedStore = RecentActionStore(defaults: defaults)
        #expect(reloadedStore.items.map(\.id) == [other.id])
    }

    @MainActor
    private func recentItem(title: String, createdAt: Date) -> RecentActionItem {
        RecentActionItem(
            title: title,
            whenText: nil,
            location: nil,
            actionKind: .reminder,
            intentKind: .task,
            createdAt: createdAt
        )
    }
}
