import Foundation
import ImageIO
import SwiftData
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import Zuvano

struct ProcessingRegressionTests {
    struct Expected: Sendable {
        let kind: ActionKind
        let start: String?
        let end: String?
        let allDay: Bool

        init(_ kind: ActionKind, _ start: String? = nil, _ end: String? = nil, allDay: Bool = false) {
            self.kind = kind
            self.start = start
            self.end = end
            self.allDay = allDay
        }
    }

    private static let cases: [(String, [Expected])] = [
        ("Let's meet tomorrow at 7 PM.", [Expected(.calendarEvent, "2026-11-26T19:00:00Z")]),
        ("Let's meet Friday.", [Expected(.calendarEvent)]),
        ("Let's meet at 7 pm Friday.", [Expected(.calendarEvent, "2026-11-27T19:00:00Z")]),
        ("Did Mia write ‘remind me to pay rent’?", []),
        ("Let's meet Thursday at 7:90 pm.", [Expected(.calendarEvent)]),
        ("I'm not going to meet at 7 pm.", []),
        ("Let's meet Friday from 2 to 3:30 PM.", [Expected(.calendarEvent, "2026-11-27T14:00:00Z", "2026-11-27T15:30:00Z")]),
        ("Remind me to call Nia tomorrow and remind me to submit receipts Friday.", [
            Expected(.reminder, "2026-11-26T00:00:00Z", allDay: true),
            Expected(.reminder, "2026-11-27T00:00:00Z", allDay: true)
        ]),
        ("Remind me to call Nia tomorrow. Remind me to call Nia tomorrow.", [
            Expected(.reminder, "2026-11-26T00:00:00Z", allDay: true)
        ]),
        ("Friday works. Let’s meet at 7 p.m. at the café.", [Expected(.calendarEvent, "2026-11-27T19:00:00Z")]),
        ("Let's meet on December 8, 2026 at 14:30 UTC.", [Expected(.calendarEvent, "2026-12-08T14:30:00Z")]),
        ("Let's meet Friday or Saturday at 5 pm.", [Expected(.calendarEvent)]),
        ("Remind me to call Nia.", [Expected(.reminder)]),
        ("Maybe we can meet Friday.", []),
        ("Sam will send the slides tomorrow.", []),
        ("Let's meet today at 7 pm.", [Expected(.calendarEvent, "2026-11-25T19:00:00Z")]),
        ("Remind me to call Nia tomorrow and submit receipts Friday.", [
            Expected(.reminder, "2026-11-26T00:00:00Z", allDay: true),
            Expected(.reminder, "2026-11-27T00:00:00Z", allDay: true)
        ]),
        ("Let's meet Friday at 7. It's cancelled.", []),
        ("Let's meet Friday at 7 pm. Actually, Saturday at 6 pm.", [Expected(.calendarEvent, "2026-11-28T18:00:00Z")]),
        ("Remind me to check the mail tomorrow at 7:9 PM.", [Expected(.reminder)]),
        ("Remind me to call Nia tomorrow after lunch.", [Expected(.reminder)]),
        ("Let's meet Friday after 3 PM.", [Expected(.calendarEvent)]),
        ("Remind me to call Nia tomorrow and send the deck Friday and pay the invoice Saturday.", [
            Expected(.reminder, "2026-11-26T00:00:00Z", allDay: true),
            Expected(.reminder, "2026-11-27T00:00:00Z", allDay: true),
            Expected(.reminder, "2026-11-28T00:00:00Z", allDay: true)
        ]),
        ("Could you remind me to call Nia tomorrow?", [Expected(.reminder, "2026-11-26T00:00:00Z", allDay: true)]),
        ("Let's meet Friday morning at 9.", [Expected(.calendarEvent, "2026-11-27T09:00:00Z")]),
        ("Let's meet 2026-11-27T15:30+05:30.", [Expected(.calendarEvent, "2026-11-27T10:00:00Z")]),
        ("Let's meet tomorrow at 09:00 IST.", [Expected(.calendarEvent)]),
        ("Let's meet February 30, 2027 at 7 pm.", [Expected(.calendarEvent)]),
        ("Let's meet Friday at noon for 45 minutes.", [Expected(.calendarEvent, "2026-11-27T12:00:00Z", "2026-11-27T12:45:00Z")]),
        ("Let's meet at 9 am.", [Expected(.calendarEvent)]),
        ("Let's meet 3/4 at 7 PM.", [Expected(.calendarEvent)]),
        ("Let's meet 27/11/2026 at 7 PM.", [Expected(.calendarEvent, "2026-11-27T19:00:00Z")]),
        ("Let's meet Friday at noon for 1 hour 30 minutes.", [
            Expected(.calendarEvent, "2026-11-27T12:00:00Z", "2026-11-27T13:30:00Z")
        ]),
        ("Remind me to buy apples or oranges tomorrow.", [Expected(.reminder, "2026-11-26T00:00:00Z", allDay: true)]),
        ("Mia: I'll send the deck. Me: I'll review the deck tomorrow.", [
            Expected(.reminder, "2026-11-26T00:00:00Z", allDay: true)
        ]),
        ("Remind me in 45 minutes to leave.", [Expected(.reminder, "2026-11-25T12:45:00Z")]),
        ("Let's meet all day Friday.", [Expected(.calendarEvent, "2026-11-27T00:00:00Z", allDay: true)]),
        ("Remind me to call Nia\nTomorrow at 7 PM.", [Expected(.reminder, "2026-11-26T19:00:00Z")])
    ]

    @Test(arguments: ProcessingRegressionTests.cases)
    func fallbackDraftsMatchExpectedTiming(input: String, expected: [Expected]) async throws {
        let drafts = try await drafts(for: input)
        let formatter = ISO8601DateFormatter()
        try #require(drafts.count == expected.count)
        for (draft, expectation) in zip(drafts, expected) {
            #expect(draft.actionKind == expectation.kind)
            #expect(draft.when?.startDate.map(formatter.string) == expectation.start)
            #expect(draft.when?.endDate.map(formatter.string) == expectation.end)
            #expect((draft.when?.allDay ?? false) == expectation.allDay)
            #expect(draft.confirmationState == .pending)
            #expect(draft.executionState == .notStarted)
        }
    }

    @Test func explicitDatedImperativeCanDraftAnOfflineTask() async throws {
        let result = try await drafts(for: "Please file the consent form by Monday.")
        let draft = try #require(result.first)
        #expect(result.count == 1)
        #expect(draft.intentKind == .task)
        #expect(draft.when?.allDay == true)

        let examples = try await drafts(for: "Sample entry: ‘Please file the consent form by Monday.’")
        #expect(examples.isEmpty)
    }

    @Test func explicitOwnershipAndStatusAcrossSpeakers() async throws {
        let request = try await drafts(for: "Lin: Could you return the library pass? Me: Yes.")
        #expect(request.count == 1)
        #expect(request.first?.intentKind == .task)
        #expect(request.first?.when?.startDate == nil)
        #expect(try await drafts(for: "Me: Could you return the library pass? Lin: Yes.").isEmpty)
        #expect(try await drafts(for: "Lin: Could you return the library pass? Jo: Yes.").isEmpty)
        #expect(try await drafts(for: "Your inspection has been booked for tomorrow at noon.").first?.actionKind == .calendarEvent)
        #expect(try await drafts(for: "Your payment is confirmed for tomorrow at noon.").isEmpty)
        #expect(try await drafts(for: "Your inspection was cancelled yesterday.").isEmpty)
    }

    @Test func correctionReplacesThePriorReminderWithoutBorrowingItsDate() async throws {
        let revised = try await drafts(for: "Remind me to call the tailor Friday. Correction: remind me to call the tailor Monday.")
        #expect(revised.count == 1)
        #expect(revised.first?.when?.startDate?.formatted(.iso8601) == "2026-11-30T00:00:00Z")
        let separate = try await drafts(for: "Remind me to call the tailor. The appointment is cancelled.")
        #expect(separate.count == 1)
    }

    @Test func contextualMaterialCannotTakeTheDirectRequestRoute() async throws {
        let context = [
            "Remind me to pack the bag Friday. That was an example.",
            "Could you send the itinerary if travel is approved?",
            "Please send the slides. It's cancelled.",
            "Remind me to finish the ‘Remind me to pay rent’ example.",
            "Me: Could you send me the invoice?",
            "Remind me to call the vet. Actually, I'll call them myself."
        ]
        for source in context {
            #expect(try await FallbackUnderstandingEngine.explicitRequests(in: source) == nil)
        }
        let direct = try await CompositeUnderstandingEngine().understand("Would you email the receipt?")
        #expect(direct.engine == .fallback)
        #expect(direct.intents.count == 1)
        #expect(direct.intents.first?.kind == .task)
    }

    @Test func weekdayAbbreviationsNeedSchedulingContext() async throws {
        let undated = ["Remind me to put the sun screen away.", "Remind me to protect the seedlings from the sun."]
        for source in undated {
            let draft = try #require(try await drafts(for: source).first)
            #expect(draft.when?.startDate == nil)
        }
        for source in ["Remind me to check the screen on Sun.", "Remind me to check the screen Sun."] {
            let draft = try #require(try await drafts(for: source).first)
            #expect(draft.when?.startDate?.formatted(.iso8601) == "2026-11-29T00:00:00Z")
        }
        let meeting = try #require(try await drafts(for: "Let's meet Thu at 8 AM.").first)
        #expect(meeting.when?.startDate?.formatted(.iso8601) == "2026-11-26T08:00:00Z")
    }

    @Test func damagedCalendarTokenLeavesTheClockUnresolved() async throws {
        let draft = try #require(try await drafts(for: "Let's meet on 2027-0B-12 at 8 PM.").first)
        #expect(draft.when?.ambiguous == true)
        #expect(draft.when?.startDate == nil)
        let ordinary = try #require(try await drafts(for: "Let's meet at 8 PM.").first)
        #expect(ordinary.when?.startDate != nil)
    }

    @Test func coordinatedPredicatesKeepSeparateSchedulesAndNounListsStayTogether() async throws {
        let paired = try await drafts(for: "Remind me to buy paint tomorrow and wash the roller Sunday.")
        #expect(paired.count == 2)
        #expect(paired.last?.sourcePhrase == "wash the roller Sunday.")
        let single = try await drafts(for: "Remind me to buy paint and tape on Saturday.")
        #expect(single.count == 1)
        let locations = try await drafts(for: "Remind me to check the station Friday and at the pier Saturday.")
        #expect(locations.count == 1)
    }

    @Test func negotiatingATimeCreatesOnePendingEventWithTheGroundedDay() async throws {
        let examples = [
            ("Are you free tomorrow ?\u{00A0} \n\nSure! How about 11 am?", "2026-11-26T11:00:00Z", nil as String?),
            ("Let's grab dinner this weekend.\nWe can try that new place in Salt Lake?\nSounds Great! Saturday 8PM?",
             "2026-11-28T20:00:00Z", "Salt Lake"),
            ("Shall we have lunch? Sure, what about noon on Monday?", "2026-11-30T12:00:00Z", nil)
        ]
        for (source, start, place) in examples {
            let items = try await drafts(for: source)
            let item = try #require(items.first)
            #expect(items.count == 1)
            #expect(item.actionKind == .calendarEvent)
            #expect(item.when?.startDate?.formatted(.iso8601) == start)
            #expect(item.location == place)
            #expect(item.person == nil)
            #expect(item.ambiguous)
            #expect(item.sourcePhrase == source)
            #expect(item.confirmationState == .pending)
            #expect(item.executionState == .notStarted)
        }
    }

    @Test func aCounterproposalDoesNotOverrideAConflictingDay() async throws {
        let source = "Are you free Friday? Sure! What about Saturday at 10 AM?"
        let draft = try #require(try await drafts(for: source).first)
        #expect(draft.when?.startDate == nil)
        #expect(!DraftValidator.canCreate(draft))
        let accepted = try #require(try await drafts(for: "Are you available tomorrow? Sure! How about noon? Yes!").first)
        #expect(!accepted.ambiguous)
        #expect(accepted.confirmationState == .pending)
    }

    @Test func schedulingQuestionsNeedAdjacentAssentAndALiveProposal() {
        for text in ["Are you free tomorrow?", "Are you available Friday? How about 4 pm?",
                     "Are you free Friday? No! What about 4 PM?",
                     "Are you free Friday? Sure! Saturday 5 PM? Actually, cancel that.",
                     "Are you free Friday? Sure! Is the last train at 4 PM?",
                     "Example: Are you free Friday? Sure! How about 4 PM?",
                     "Are you free tomorrow? Sure! How about 10 AM or 3 PM?",
                     "Are you free tomorrow? Sure! How about 10 AM? Remind me to buy milk."] {
            #expect(ConversationPlan.match(text) == nil)
        }
    }

    @Test func writtenDurationMatchesNumericDuration() async throws {
        let written = try await drafts(for: "Remind me to check the meter in two hours and five minutes.")
        let numeric = try await drafts(for: "Remind me to check the meter in 125 minutes.")
        let expected = try #require(numeric.first?.when?.startDate)
        #expect(written.first?.when?.startDate == expected)
    }

    @Test func ambiguousDSTTimesStayUnresolved() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let reference = try #require(ISO8601DateFormatter().date(from: "2026-02-01T00:00:00Z"))
        let spring = ScheduleParser.resolve(["March 8, 2026 at 2:30 am"], kind: .meeting,
                                            referenceDate: reference, calendar: calendar)
        let autumn = ScheduleParser.resolve(["November 1, 2026 at 1:30 am"], kind: .meeting,
                                            referenceDate: reference, calendar: calendar)
        #expect(spring?.ambiguous == true)
        #expect(spring?.startDate == nil)
        #expect(autumn?.ambiguous == true)
        #expect(autumn?.startDate == nil)
    }

    @Test func sharedActionRetainsOriginalEvidenceAndIndependentTitles() async throws {
        let results = try await drafts(for: "Remind me to call Nia tomorrow and submit receipts Friday.")
        try #require(results.count == 2)
        #expect(results[0].title == "Call Nia tomorrow")
        #expect(results[0].person == "Nia")
        #expect(results[1].title == "Submit receipts Friday")
        #expect(results[1].sourcePhrase == "submit receipts Friday.")
    }

    @Test func delayedRetryUsesTheOriginalIntakeDate() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let reference = try #require(ISO8601DateFormatter().date(from: "2025-09-17T12:00:00Z"))
        let record = IntakeRecord(
            sourceType: .text,
            extractedText: "Remind me to call Nia tomorrow.",
            processingState: .failed,
            failedStage: .understanding,
            createdAt: reference
        )
        let id = record.id
        context.insert(record)
        try context.save()
        let store = ActionStore(modelContainer: container)
        let outcome = try await IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine())
            .retryUnderstanding(intakeID: id)
        let start = try #require(outcome.drafts.first?.when?.startDate)
        let tomorrow = try #require(Calendar.current.date(byAdding: .day, value: 1, to: reference))
        #expect(Calendar.current.isDate(start, inSameDayAs: tomorrow))
        #expect(outcome.snapshot.processingState == .readyForReview)
        #expect(try await store.fetchDrafts(for: id).map(\.id) == outcome.drafts.map(\.id))
    }

    @Test func aStaleDraftGenerationCannotReplaceReviewableDrafts() async throws {
        let store = try ActionStore(modelContainer: makeContainer())
        let outcome = try await IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine())
            .startIntake(from: .pastedText("Remind me to call Nia tomorrow."))
        await #expect(throws: ActionStore.StoreError.invalidIntakeState) {
            try await store.replaceDrafts(for: outcome.snapshot.id, drafts: [], completingIntake: true)
        }
        #expect(try await store.fetchDrafts(for: outcome.snapshot.id).map(\.id) == outcome.drafts.map(\.id))
        #expect(try await store.snapshot(for: outcome.snapshot.id)?.processingState == .readyForReview)
    }

    @Test func modelFailureAfterOCRPreservesConfidenceThroughRetry() async throws {
        let store = try ActionStore(modelContainer: makeContainer())
        let text = "Remind me to call Nia tomorrow."
        let outcome = try await IntakePipeline(
            store: store,
            extractor: StubTextExtractor(result: .success(ExtractedText(text: text, method: .ocr, ocrConfidence: 0.3))),
            understandingEngine: MockUnderstandingEngine(result: .failure(.malformedOutput))
        ).startIntake(from: .sharedImage(Data([1])))
        #expect(outcome.snapshot.failedStage == .understanding)
        #expect(outcome.snapshot.failureReason == .malformedOutput)
        #expect(outcome.snapshot.temporaryImageRef == nil)
        #expect(outcome.snapshot.ocrConfidence == 0.3)

        let retried = try await IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine())
            .retryUnderstanding(intakeID: outcome.snapshot.id)
        let draft = try #require(retried.drafts.first)
        #expect(draft.confidence == .low)
        #expect(draft.ambiguous)
        #expect(draft.when?.allDay == true)
    }

    @Test func interruptedDirectExtractionCanRetryPersistedText() async throws {
        let store = try ActionStore(modelContainer: makeContainer())
        let intake = try await store.createIntake(
            sourceType: .shareText, imageData: nil, sourceText: "Remind me to call Nia tomorrow."
        )
        let pipeline = IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine())
        let recovered = await pipeline.recoverSessionsOnLaunch()
        #expect(recovered.first?.failedStage == .extraction)
        let retried = try await pipeline.retryExtraction(intakeID: intake.id)
        #expect(retried.snapshot.processingState == .readyForReview)
        #expect(retried.drafts.count == 1)
    }

    @Test func missingRetryImageReturnsAnExtractionFailure() async throws {
        let store = try ActionStore(modelContainer: makeContainer())
        let intake = try await store.createIntake(sourceType: .image, imageData: nil)
        _ = try await store.updateIntake(id: intake.id, processingState: .failed, failedStage: .some(.extraction))
        let outcome = try await IntakePipeline(store: store).retryExtraction(intakeID: intake.id)
        #expect(outcome.snapshot.processingState == .failed)
        #expect(outcome.snapshot.failedStage == .extraction)
        #expect(outcome.snapshot.failureReason == .ocrFailed)
    }

    @Test func cancellationDoesNotFallBackOrPersistAnIntake() async throws {
        nonisolated struct CancelledEngine: UnderstandingEngine {
            func understand(_ text: String) async throws -> UnderstandingResult { throw CancellationError() }
        }
        let store = try ActionStore(modelContainer: makeContainer())
        let pipeline = IntakePipeline(
            store: store,
            understandingEngine: CompositeUnderstandingEngine(primary: CancelledEngine())
        )
        await #expect(throws: CancellationError.self) {
            try await pipeline.startIntake(from: .pastedText("Remind me to call Nia."))
        }
        #expect(try await store.fetchActiveSnapshots().isEmpty)
    }

    @MainActor @Test func pasteShareAndRotatedVisionInputProduceTheSameDraft() async throws {
        let text = "Remind me to call Nia tomorrow at 7 PM."
        let image = try rotatedJPEG(text: text)
        let store = try ActionStore(modelContainer: makeContainer())
        let pipeline = IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine())
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let handoff = ShareHandoffStore(handoffDirectoryURL: directory)
        let imageToken = try handoff.write(source: .sharedImage(image)).token
        let sharedImage = try handoff.load(token: imageToken)
        let textToken = try handoff.write(source: .sharedText(text)).token
        let sharedText = try handoff.load(token: textToken)

        let baseline = try await pipeline.startIntake(from: .pastedText(text))
        let expected = try #require(baseline.drafts.first)
        for source in [sharedText, .pickedImage(image), sharedImage] {
            let outcome = try await pipeline.startIntake(from: source)
            try #require(outcome.drafts.count == 1, "OCR fixture output: \(outcome.snapshot.extractedText ?? "No extraction")")
            let draft = outcome.drafts[0]
            #expect(draft.actionKind == expected.actionKind)
            #expect(draft.title == expected.title)
            #expect(draft.person == expected.person)
            #expect(draft.when?.startDate == expected.when?.startDate)
            #expect(draft.when?.allDay == expected.when?.allDay)
            #expect(outcome.snapshot.temporaryImageRef == nil)
        }
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(for: IntakeRecord.self, ActionDraftRecord.self,
                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    private func drafts(for source: String) async throws -> [ActionDraftSnapshot] {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-11-25T12:00:00Z"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let results = try await FallbackUnderstandingEngine().understand(source)
        let intents = UserActionableFilter.filter(results.intents)
        return DraftMapper.map(IntentNormalizer.normalize(intents, referenceDate: date, calendar: calendar), intakeID: UUID())
    }

    @MainActor
    private func rotatedJPEG(text: String) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: 1100, height: 150)
        let rotated = UIGraphicsImageRenderer(
            size: CGSize(width: size.height, height: size.width), format: format
        ).image { context in
            context.cgContext.translateBy(x: 0, y: size.width)
            context.cgContext.rotate(by: -.pi / 2)
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            (text as NSString).draw(at: CGPoint(x: 25, y: 40), withAttributes: [
                .font: UIFont.systemFont(ofSize: 43), .foregroundColor: UIColor.black
            ])
        }
        let bitmap = try #require(rotated.cgImage)
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, bitmap, [kCGImagePropertyOrientation: CGImagePropertyOrientation.right.rawValue] as CFDictionary)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }
}
