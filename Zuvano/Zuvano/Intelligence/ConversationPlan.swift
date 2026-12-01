import Foundation

/// A scheduling exchange can establish interest in meeting before either person
/// accepts the exact time. Keep the proposed slot and its uncertainty together.
enum ConversationPlan {
    nonisolated private static let weekday = #"(?:Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday)"#
    nonisolated private static let day = #"(?:(?:(?:this|next)\s+)?"# + weekday + #"|today|tomorrow)"#
    nonisolated private static let period = #"(?:"# + day + #"|this weekend)"#
    nonisolated private static let activity = #"(?:meet(?: up)?|catch up|(?:(?:grab|have|get)\s+(?:a\s+)?)?(?:breakfast|brunch|lunch|dinner|coffee|tea))"#
    nonisolated private static let opening = expression(
        #"(?:(?:are you|will you be)\s+(?:free|available)|(?:let['’]s|shall we|do you want to)\s+(?<activity>"#
        + activity + #"))(?:\s+(?:on\s+)?(?<period>"# + period + #"))?\s*[?.!]*"#
    )
    nonisolated private static let venue = expression(
        #"(?:we (?:can|could)|shall we|let['’]s)\s+(?:try|go to|meet at)\s+(?:(?:that|the|a)\s+(?:new\s+)?place\s+in\s+)?(?<place>(?-i:\p{Lu}[\p{L}’'-]*(?:\s+\p{Lu}[\p{L}’'-]*)*))\s*[?.!]*"#
    )
    nonisolated private static let assent = #"(?:yes|yeah|sure|okay|ok|absolutely|sounds (?:good|great)|that works(?: for me)?)"#
    nonisolated private static let time = #"(?:noon|midnight|(?:1[0-2]|0?[1-9])(?::[0-5]\d)?\s*[ap]\.?m\.?|(?:[01]?\d|2[0-3]):[0-5]\d)"#
    nonisolated private static let proposal = expression(
        assent + #"[\s,.!]+(?:(?:how about|what about|does)\s+)?(?<slot>(?:on\s+)?(?:(?<day>"#
        + day + #")\s*,?\s+)?(?:at\s+)?"# + time + #"(?:\s+(?:on\s+)?(?<trailingDay>"# + day + #"))?)(?:\s+work(?: for you)?)?\s*[?.!]*"#
    )
    nonisolated private static let confirmation = expression(assent + #"\s*[!.]*"#)

    nonisolated static func match(_ source: String) -> Intent? {
        let start = source.drop(while: \.isWhitespace).prefix(16).lowercased()
        guard ["are you", "will you", "let's", "let’s", "shall we", "do you"].contains(where: start.hasPrefix) else {
            return nil
        }
        let turns = source.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        // Separate sentence boundaries too, so a pasted chat and its flattened
        // OCR transcript can carry the same evidence.
        let clauses = turns.flatMap {
            $0.replacingOccurrences(of: #"(?<=[.!?])\s+"#, with: "\n", options: .regularExpression)
                .components(separatedBy: "\n")
        }
        guard let first = clauses.first, let invitation = opening.match(first) else { return nil }
        var replies = clauses.dropFirst()
        var entities: [IntentEntity] = []
        if let line = replies.first, let place = venue.match(line)?.value("place") {
            entities.append(IntentEntity(kind: .location, rawExpression: place))
            replies = replies.dropFirst()
        }
        let confirmed = replies.last.flatMap { confirmation.match($0) } != nil
        if confirmed { replies = replies.dropLast() }
        guard let offer = proposal.match(replies.joined(separator: " ")), let slot = offer.value("slot") else {
            return nil
        }
        // A slot with two day labels needs contextual review.
        guard offer.value("day") == nil || offer.value("trailingDay") == nil else { return nil }
        let proposedDay = offer.value("day") ?? offer.value("trailingDay")
        let openingPeriod = invitation.value("period")
        guard proposedDay != nil || openingPeriod != nil else { return nil }
        if let openingPeriod {
            // A specific weekend day refines "this weekend". Inconsistent or
            // unresolved day clues still go through the shared ambiguity checks.
            let refinesWeekend = openingPeriod.lowercased() == "this weekend"
                && ["saturday", "sunday"].contains(proposedDay?.lowercased() ?? "")
            if !refinesWeekend {
                entities.append(IntentEntity(kind: .dateTime, rawExpression: openingPeriod))
            }
        }
        entities.append(IntentEntity(kind: .dateTime, rawExpression: slot, ambiguous: !confirmed))
        return Intent(kind: .meeting, sourcePhrase: source, entities: entities,
                      confidence: .medium, ambiguous: !confirmed, attribution: .userAction,
                      actionTitle: invitation.value("activity") ?? "Meeting", timingSource: slot)
    }

    nonisolated private static func expression(_ body: String) -> NSRegularExpression {
        // All patterns above are static grammar, independent of user content.
        try! NSRegularExpression(pattern: #"\A(?:"# + body + #")\z"#, options: .caseInsensitive)
    }
}

private extension NSRegularExpression {
    nonisolated func match(_ text: String) -> ConversationMatch? {
        firstMatch(in: text, range: NSRange(text.startIndex..., in: text)).map {
            ConversationMatch(text: text, result: $0)
        }
    }
}

nonisolated private struct ConversationMatch {
    let text: String
    let result: NSTextCheckingResult

    nonisolated func value(_ name: String) -> String? {
        Range(result.range(withName: name), in: text).map { String(text[$0]) }
    }
}
