import Foundation

/// Maps normalized intents to independently reviewable actions.
enum DraftMapper {
    nonisolated static func map(_ intents: [Intent], intakeID: UUID, ocrConfidence: Double? = nil) -> [ActionDraftSnapshot] {
        var drafts: [ActionDraftSnapshot] = []
        var indices: [DraftKey: Int] = [:]

        for intent in intents {
            let when = intent.schedule
            let locations = distinctEntities(.location, in: intent)
            let people = distinctEntities(.person, in: intent)
            // Vision's aggregate confidence is a weak signal. Surface it in review without dropping drafts.
            let confidence: ConfidenceLevel = ocrConfidence.map { $0 < 0.5 } == true ? .low : intent.confidence
            let draft = ActionDraftSnapshot(
                intakeID: intakeID,
                intentKind: intent.kind,
                actionKind: intent.kind == .meeting ? .calendarEvent : .reminder,
                title: deriveTitle(from: intent),
                sourcePhrase: intent.sourcePhrase,
                when: when,
                location: locations.count == 1 ? locations.first : nil,
                person: people.isEmpty ? nil : people.joined(separator: ", "),
                confidence: confidence,
                ambiguous: intent.ambiguous || when?.ambiguous == true || locations.count > 1
                    || confidence == .low
            )
            let key = DraftKey(draft)
            if let index = indices[key] {
                if confidenceRank(draft.confidence) > confidenceRank(drafts[index].confidence) {
                    drafts[index] = draft
                }
                continue
            }
            indices[key] = drafts.count
            drafts.append(draft)
        }
        return drafts
    }

    nonisolated private static func deriveTitle(from intent: Intent) -> String {
        if let title = intent.actionTitle { return capitalizeFirst(title) }
        let phrase = intent.sourcePhrase.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .replacingOccurrences(of: "’", with: "'")
        let prefix = #"(?i)^\s*(?:(?:[-•*]|\d+[.)])\s+|(?:also|then|actually|correction|please)[,:]?\s+|(?:me|you):\s*)*(?:(?:can|could|would|will) you (?:please )?)?(?:remind me(?: to)?|don't forget(?: to)?|do not forget(?: to)?|let's|i'll|i will|i need to|i have to)\b\s*"#
        var title = phrase.replacingOccurrences(of: prefix, with: "", options: .regularExpression)
        if intent.kind != .meeting {
            // Keep the actual task when a reminder leads with its schedule.
            title = title.replacingOccurrences(
                of: #"(?i)^(?:on\s+)?(?:(?:today|tomorrow|tonight|(?:next |this )?[a-z]+day)\b[^,.!?]*?)\s+to\s+"#,
                with: "", options: .regularExpression
            )
        }
        return capitalizeFirst(title.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".!?"))))
    }

    nonisolated private static func distinctEntities(_ kind: EntityKind, in intent: Intent) -> [String] {
        var seen: Set<String> = []
        return intent.entities.filter { $0.kind == kind }.map(\.rawExpression)
            .filter { seen.insert(canonical($0)).inserted }
    }

    nonisolated private static func capitalizeFirst(_ string: String) -> String {
        guard let first = string.first else { return string }
        return first.uppercased() + string.dropFirst()
    }

    nonisolated private static func canonical(_ text: String?) -> String {
        guard let text else { return "" }
        return text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: .punctuationCharacters)
            .lowercased()
    }

    nonisolated private static func confidenceRank(_ confidence: ConfidenceLevel) -> Int {
        switch confidence {
        case .low: 0
        case .medium: 1
        case .high: 2
        }
    }

    nonisolated private struct DraftKey: Hashable, Sendable {
        let kind: ActionKind
        let title: String
        let start: Date?
        let end: Date?
        let allDay: Bool
        let unresolved: String
        let location: String
        let person: String

        nonisolated init(_ draft: ActionDraftSnapshot) {
            kind = draft.actionKind
            title = DraftMapper.canonical(draft.title)
            start = draft.when?.startDate
            end = draft.when?.endDate
            allDay = draft.when?.allDay ?? false
            unresolved = start == nil ? DraftMapper.canonical(draft.when?.rawExpression) : ""
            location = DraftMapper.canonical(draft.location)
            person = DraftMapper.canonical(draft.person)
        }
    }
}
