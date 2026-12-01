import Foundation
import FoundationModels

@Generable
enum GenerableIntentKind: String {
    case task
    case reminder
    case meeting
    case followUp
    case commitment
}

@Generable
enum GenerableAttribution: String {
    case userAction
    case otherPerson
    case question
    case historical
    case hypothetical
    case entityOnly
}

@Generable
enum GenerableConfidence: String {
    case high
    case medium
    case low
}

@Generable
enum GenerableEntityKind: String {
    case dateTime
    case location
    case person
}

@Generable
struct GenerableIntentEntity {
    var kind: GenerableEntityKind

    @Guide(description: "Exact wording from the source span")
    var rawExpression: String

    @Guide(description: "Whether this detail is uncertain")
    var ambiguous: Bool
}

@Generable
struct GenerableIntentCandidate {
    var kind: GenerableIntentKind

    @Guide(description: "Contiguous verbatim source span for this action")
    var sourcePhrase: String

    @Guide(description: "Short verbatim task or event title from the span, if present")
    var actionTitle: String?

    @Guide(description: "Who should act")
    var attribution: GenerableAttribution

    @Guide(description: "Confidence in this interpretation")
    var confidence: GenerableConfidence

    @Guide(description: "Whether timing or details are ambiguous")
    var ambiguous: Bool

    @Guide(description: "Extracted dates, times, locations, and people")
    var entities: [GenerableIntentEntity]
}

@Generable
struct GenerableIntentExtraction {
    @Guide(description: "Distinct actions in source order")
    var intents: [GenerableIntentCandidate]
}

@Generable
enum ActionAssessment: String {
    case actionable
    case notActionable
    case uncertain
}

@Generable
struct AssessedAction {
    @Guide(description: "Integer ID supplied with this candidate")
    var id: Int
    @Guide(description: "Verbatim words from the source that show who is acting and whether the action is still live")
    var evidence: String
    @Guide(description: "Whether the reader is currently expected to do or attend this action")
    var assessment: ActionAssessment
}

@Generable
struct ActionAssessments {
    @Guide(description: "Assess each candidate once")
    var actions: [AssessedAction]
}
