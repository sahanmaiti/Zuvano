import EventKit
import Testing
@testable import Zuvano

struct EventKitCalendarResolutionTests {
    private func calendar(
        _ identifier: String,
        title: String = "Calendar",
        writable: Bool = true,
        source: String = "iCloud"
    ) -> EventKitCalendarSnapshot {
        EventKitCalendarSnapshot(
            calendarIdentifier: identifier,
            title: title,
            allowsContentModifications: writable,
            sourceIdentifier: source,
            sourceTypeRawValue: EKSourceType.calDAV.rawValue,
            sourceTitle: source
        )
    }

    @Test func usesWritableDefaultCalendar() {
        let decision = EventKitCalendarResolution.writableContainerDecision(
            defaultCalendarIdentifier: "default",
            calendars: [calendar("default"), calendar("other")]
        )
        #expect(decision == .useCalendar(identifier: "default"))
    }

    @Test func neverFallsBackToAnotherWritableCalendar() {
        let decision = EventKitCalendarResolution.writableContainerDecision(
            defaultCalendarIdentifier: "default",
            calendars: [calendar("default", writable: false), calendar("work", title: "Work", source: "Exchange")]
        )
        #expect(decision == .noWritableContainer)
    }

    @Test func neverUsesOrCreatesAZuvanoCalendarWithoutADefault() {
        let decision = EventKitCalendarResolution.writableContainerDecision(
            defaultCalendarIdentifier: nil,
            calendars: [calendar("zuvano", title: "Zuvano")]
        )
        #expect(decision == .noWritableContainer)
    }

    @Test func missingDefaultHasNoDestination() {
        let decision = EventKitCalendarResolution.writableContainerDecision(
            defaultCalendarIdentifier: "gone",
            calendars: [calendar("other")]
        )
        #expect(decision == .noWritableContainer)
    }

    @Test func destinationNameIncludesTheAccount() {
        #expect(calendar("home", title: "Home", source: "iCloud").displayName == "Home (iCloud)")
        #expect(calendar("local", title: "Calendar", source: "").displayName == "Calendar")
    }
}
