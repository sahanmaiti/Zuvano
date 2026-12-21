import Foundation
import Testing
@testable import Zuvano

@MainActor
struct RecentSectionsTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func item(_ title: String, hoursAgo: Double) -> RecentActionItem {
        RecentActionItem(title: title, whenText: nil, location: nil, actionKind: .reminder, intentKind: .task,
                         createdAt: now.addingTimeInterval(-hoursAgo * 3600))
    }

    @Test func groupsByDayNewestFirst() {
        let startOfToday = calendar.startOfDay(for: now)
        let hoursIntoToday = now.timeIntervalSince(startOfToday) / 3600
        let items = [
            item("Older", hoursAgo: hoursIntoToday + 30),
            item("Today A", hoursAgo: 0.1),
            item("Yesterday", hoursAgo: hoursIntoToday + 1),
            item("Today B", hoursAgo: 0.5),
        ]
        let sections = RecentActionItemsView.sections(for: items, now: now, calendar: calendar)
        #expect(sections.map(\.title).prefix(2) == ["Today", "Yesterday"])
        #expect(sections.count == 3)
        #expect(sections[0].items.map(\.title) == ["Today A", "Today B"])
        #expect(sections[2].items.map(\.title) == ["Older"])
    }

    @Test func clearHistoryCopyNamesTheRange() {
        #expect(RecentClearHistoryCopy.title(for: .all) == "All time")
        #expect(RecentClearHistoryCopy.summary(for: .lastHour) == "This removes items saved in the last hour from Zuvano on this iPhone.")
        #expect(RecentClearHistoryCopy.summary(for: .all) == "This removes all recently saved items from Zuvano on this iPhone.")
    }
}
