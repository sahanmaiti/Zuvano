import Foundation
import Testing
@testable import Zuvano

struct ModelGroundingTests {
    @Test func groundsEveryFieldAndKeepsValidSiblings() throws {
        let candidate = GenerableIntentCandidate(
            kind: .reminder, sourcePhrase: "Remind me to call Nia tomorrow.",
            actionTitle: "Call Nia in Rome", attribution: .userAction,
            confidence: .high, ambiguous: false,
            entities: [
                GenerableIntentEntity(kind: .dateTime, rawExpression: "tomorrow", ambiguous: false),
                GenerableIntentEntity(kind: .person, rawExpression: "Nia", ambiguous: false),
                GenerableIntentEntity(kind: .location, rawExpression: "Rome", ambiguous: false)
            ]
        )
        var fabricated = candidate
        fabricated.sourcePhrase = "Remind me to buy gold."
        let intents = try FoundationModelsUnderstandingEngine.groundedIntents(
            from: GenerableIntentExtraction(intents: [fabricated, candidate]),
            source: "Rome is beautiful.\nRemind me to call Nia\ntomorrow."
        )
        let intent = try #require(intents.first)
        #expect(intents.count == 1)
        #expect(intent.entities.map(\.rawExpression) == ["tomorrow", "Nia"])
        #expect(intent.actionTitle == nil)
        #expect(intent.ambiguous)
        #expect(intent.confidence == .low)
    }

    @Test func capitalizationDifferencesReturnOriginalEvidence() throws {
        let candidate = GenerableIntentCandidate(
            kind: .reminder, sourcePhrase: "remind me to call nia tomorrow.",
            actionTitle: "Call Nia", attribution: .userAction, confidence: .high, ambiguous: false,
            entities: [GenerableIntentEntity(kind: .person, rawExpression: "NIA", ambiguous: false)]
        )
        let result = try FoundationModelsUnderstandingEngine.groundedIntents(
            from: GenerableIntentExtraction(intents: [candidate]), source: "Remind me to call Nia tomorrow."
        )
        let intent = try #require(result.first)
        #expect(intent.sourcePhrase == "Remind me to call Nia tomorrow.")
        #expect(intent.actionTitle == "call Nia")
        #expect(intent.entities.first?.rawExpression == "Nia")
        #expect(intent.confidence == .high)
    }

    @Test(arguments: [
        ("Can you book the table for Friday at 7 PM?", "table", false),
        ("Book the table for Friday.", "the table", false),
        ("Fix the sink tomorrow.", "sink", false),
        ("Remind me to buy milk.", "milk", false),
        ("Also remind me to buy peaches tomorrow at 6 PM.", "tomorrow at 6 PM", false),
        ("Put the bins out in the evening.", "the evening", false),
        ("Meet on December 8, 2026 at noon.", "December 8, 2026 at noon", false),
        ("Meet at Sunday Market tomorrow.", "Sunday Market", true),
        ("Your hearing is Friday in Room 4.", "Room 4", true),
        ("Book a table at the grill on Friday.", "grill", true),
        ("Book a table downtown on Friday.", "downtown", true),
        ("Book Maple Studio for Friday.", "Maple Studio", true),
        ("Book The Ivy for Friday.", "The Ivy", true),
        ("Meet at the table Friday at 3 PM.", "the table", true),
        ("Call me from the studio Friday.", "studio", true)
    ])
    func tasksAndTimesAreNotPlaces(source: String, location: String, isPlace: Bool) throws {
        let candidate = GenerableIntentCandidate(
            kind: .task, sourcePhrase: source, actionTitle: nil,
            attribution: .userAction, confidence: .high, ambiguous: false,
            entities: [GenerableIntentEntity(kind: .location, rawExpression: location, ambiguous: false)]
        )
        let intent = try #require(try FoundationModelsUnderstandingEngine.groundedIntents(
            from: GenerableIntentExtraction(intents: [candidate]), source: source
        ).first)
        #expect(intent.entities.map(\.rawExpression) == (isPlace ? [location] : []))
        #expect(!intent.ambiguous)
        #expect(intent.confidence == .high)
    }

    @Test func rejectsInventedSpansAndWordFragments() throws {
        let candidate = GenerableIntentCandidate(
            kind: .task, sourcePhrase: "pay rent", actionTitle: nil,
            attribution: .userAction, confidence: .high, ambiguous: false, entities: []
        )
        #expect(throws: UnderstandingError.malformedOutput) {
            try FoundationModelsUnderstandingEngine.groundedIntents(
                from: GenerableIntentExtraction(intents: [candidate]),
                source: "I will repay rental fees."
            )
        }
    }

    @Test func verificationBindsEvidenceToItsCandidate() {
        let candidates = ["I'll clean the oven.", "I'll buy flour.", "I'll visit the shop."].map {
            Intent(kind: .commitment, sourcePhrase: $0, entities: [], confidence: .high, attribution: .userAction)
        }
        let source = candidates.map(\.sourcePhrase).joined(separator: " ")
        func accepted(_ decisions: [AssessedAction]) -> [String] {
            FoundationModelsUnderstandingEngine.applyAssessments(
                ActionAssessments(actions: decisions), to: candidates, source: source
            ).map(\.sourcePhrase)
        }
        let good = AssessedAction(id: 1, evidence: "buy flour", assessment: .actionable)
        let unrelated = AssessedAction(id: 0, evidence: "visit the shop", assessment: .actionable)
        let invented = AssessedAction(id: 2, evidence: "agreed to visit the shop", assessment: .actionable)
        #expect(accepted([invented, unrelated, good]) == [candidates[1].sourcePhrase])
        #expect(accepted([good, good]).isEmpty)
        #expect(accepted([AssessedAction(id: 1, evidence: "flour", assessment: .uncertain)]).isEmpty)
        #expect(accepted([AssessedAction(id: 9, evidence: "flour", assessment: .actionable)]).isEmpty)
    }

    @Test func referenceBlocksHaveLocalScopeAcrossLineEndings() {
        for newline in ["\n", "\r\n"] {
            let text = ["Remind me to review the example.", "Sample input:", "Book a call at noon.",
                        "", "I'll call back tomorrow."].joined(separator: newline)
            #expect(ActionSource.segments(in: text) == ["Remind me to review the example.", "I'll call back tomorrow."])
        }
        #expect(ActionSource.segments(in: "Example: Please send a parcel.\nPlease send my receipt.")
                == ["Please send my receipt."])
    }

    @Test func meetingCanInheritOnlyAnAdjacentAcceptedDay() throws {
        let candidate = GenerableIntentCandidate(kind: .meeting, sourcePhrase: "Let's meet at noon",
                                                actionTitle: "meet", attribution: .userAction,
                                                confidence: .medium, ambiguous: false, entities: [])
        for (prefix, expectedDay) in [("Yeah Monday works.", "Monday" as String?),
                                      ("Monday works?", nil), ("Monday works. Lunch is cancelled.", nil)] {
            let intents = try FoundationModelsUnderstandingEngine.groundedIntents(
                from: GenerableIntentExtraction(intents: [candidate]), source: prefix + " Let's meet at noon."
            )
            #expect(intents.first?.entities.first?.rawExpression == expectedDay)
        }
    }

    @Test func emptyModelOutputRemainsAValidResult() throws {
        let results = try FoundationModelsUnderstandingEngine.groundedIntents(
            from: GenerableIntentExtraction(intents: []), source: "The invoice is already paid."
        )
        #expect(results.isEmpty)
    }

    @Test func contextRecoveryKeepsCompleteSourceSections() throws {
        let source = """
        Remind me to renew the permit tomorrow after lunch.

        Let's meet on Friday at noon to review the budget.
        """
        let parts = try #require(FoundationModelsUnderstandingEngine.split(source))
        #expect(parts == [
            "Remind me to renew the permit tomorrow after lunch.",
            "Let's meet on Friday at noon to review the budget."
        ])
    }

    @Test func sourceAndEntityOrderYieldOneSchedule() throws {
        let text = "Let's meet Friday from 2 to 3:30 PM."
        let components = [
            IntentEntity(kind: .dateTime, rawExpression: "3:30 PM"),
            IntentEntity(kind: .dateTime, rawExpression: "Friday")
        ]
        let intents = [components, Array(components.reversed())].map { entities in
            Intent(kind: .meeting, sourcePhrase: text, entities: Array(entities), confidence: .high, attribution: .userAction)
        }
        let now = try #require(ISO8601DateFormatter().date(from: "2026-11-25T12:00:00Z"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let results = IntentNormalizer.normalize(intents, referenceDate: now, calendar: calendar)
        #expect(results[0].schedule == results[1].schedule)
        #expect(results[0].schedule?.endDate?.timeIntervalSince(results[0].schedule?.startDate ?? now) == 5400)
        #expect(DraftMapper.map(results, intakeID: UUID()).count == 1)
    }
}
