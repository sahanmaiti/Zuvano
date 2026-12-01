import Foundation
import NaturalLanguage

/// Recognizes a small set of explicit requests and plans when the model is unavailable.
struct FallbackUnderstandingEngine: UnderstandingEngine {
    nonisolated private static let reminder = #"^(?:please\s+)?remind me\b"#
    nonisolated private static let directTask = #"^(?:please\s+)?(?:send|submit|return|upload|pay|complete|verify|sign|provide|email|bring|renew|file|check|review|finish)\s+\S"#
    nonisolated private static let deadline = #"\b(?:by|before|no later than)\b"#
    nonisolated private static let task = #"^(?:please\s+)?(?:don't|do not) forget\b"#
    nonisolated private static let meeting = #"^(?:let's\s+(?:meet|have\s+(?:a\s+)?(?:call|meeting))|meet\s+(?:with|at|on)|(?:please\s+)?(?:schedule|book|add)\s+(?:a\s+|the\s+)?(?:meeting|appointment|call)|(?:meeting|appointment)\s+(?:with|on|at))\b"#
    nonisolated private static let commitment = #"^i(?:'ll| will| need to| have to)\s+(?!(?:not|never|probably|maybe|see if)\b)\S"#
    // A personal event noun plus an affirmative booking predicate establishes attendance.
    // Require both so a public timetable or a confirmed payment cannot become a meeting.
    nonisolated private static let personalBooking = #"^(?:(?:confirmation|update):\s*)?(?:my|your)\s+[^.!?;:]*?\b(?:appointment|meeting|lesson|review|hearing|inspection|exam|session|conference|interview|visit|tour|shift|class)\b\s+(?:is\s+|has been\s+)?(?:confirmed|booked|scheduled)\b"#
    nonisolated private static let requestFrame = #"^(?:(?:can|could|would|will) you\s+(?:please\s+)?|please\s+)"#
    nonisolated private static let acceptedDay = #"^(?:(?:yes|yeah|sure)[, ]+)?((?:(?:this|next)\s+)?(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)|today|tomorrow)(?:\s+works(?: for me)?|\s+is (?:fine|good))\.?$"#
    nonisolated private static let cancellation = #"\b(?:cancel(?:l?ed|ing)?|called off|no longer|won't|will not)\b"#
    nonisolated private static let correction = #"^(?:actually\b|correction\b|make that\b|instead\b|rescheduled\b|moved to\b)"#
    nonisolated private static let separator = #"(?:\r\n|[\r\n;])\s*|(?<=[!?])\s+|(?<=[.])\s+(?=[A-Z“‘]|$)|\s+(?:and|then)\s+(?=(?:please\s+)?(?:remind me|don['’]t forget|do not forget|let['’]s meet|i['’]ll|i will)\b)"#

    @concurrent
    nonisolated func understand(_ text: String) async throws -> UnderstandingResult {
        var intents: [Intent] = []
        for segment in ActionSource.segments(in: text) {
            intents.append(contentsOf: try Self.actions(in: segment))
        }
        return UnderstandingResult(intents: intents, engine: .fallback)
    }

    // Recognize a whole document consisting of simple direct requests. A partial
    // match cannot bypass discourse analysis: every clause and every intervening
    // character must be accounted for. Ambiguous cases continue to the model.
    @concurrent
    nonisolated static func explicitRequests(in source: String) async throws -> UnderstandingResult? {
        let text = source.trimmingCharacters(in: .whitespacesAndNewlines)
        let frame = #"^(?:(?:please\s+)?remind me to\s+|(?:can|could|would|will) you\s+|please\s+)"#
        guard text.range(of: frame, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
        let intents = try actions(in: text)
        var tail = text[...]
        for intent in intents {
            let phrase = intent.sourcePhrase
            guard intent.kind == .task || intent.kind == .reminder,
                  phrase.range(of: frame, options: [.regularExpression, .caseInsensitive]) != nil,
                  tail.hasPrefix(phrase) else { return nil }
            // A simple directive can contain words, a clock and terminal punctuation.
            // Reported speech, conditional complements and revisions need full context.
            let body = phrase.trimmingCharacters(in: CharacterSet(charactersIn: ".?!"))
            guard body.range(of: #"^[\p{L}\d\s-]+(?::\d{2}[\p{L}\d\s-]*)?$"#,
                             options: .regularExpression) != nil,
                  body.range(of: #"\b(?:if|unless|whether|but|instead|except|when|because|although|was|were|would have|already|not|never|and|or)\b"#,
                             options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
            tail = tail.dropFirst(phrase.count).drop(while: \.isWhitespace)
        }
        guard !intents.isEmpty, tail.isEmpty else { return nil }
        return UnderstandingResult(intents: intents, engine: .fallback)
    }

    nonisolated private static func actions(in text: String) throws -> [Intent] {
        var intents: [Intent] = []
        if let plan = ConversationPlan.match(text) { return [plan] }
        var precedingDay: String?
        var precedingAction: Int?
        let clauses = Self.clauses(in: text)
        let actions = clauses.enumerated().flatMap { index, clause in
            // A named speaker's "you" is grounded in the reader's accepting reply.
            // Without that reply a group conversation has no determinate addressee.
            let next = clauses.dropFirst(index + 1).first
            if let next, next.range(of: #"^(?:me|you):\s*(?:yes|sure|okay|ok|will do|i(?:'|’)ll)\b"#,
                                    options: [.regularExpression, .caseInsensitive]) != nil,
               let colon = clause.firstIndex(of: ":"),
               clause[..<colon].range(of: #"^[\p{Lu}][\p{L} ’'-]*$"#, options: .regularExpression) != nil {
                let request = clause[clause.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                if request.range(of: requestFrame, options: [.regularExpression, .caseInsensitive]) != nil {
                    return coordinatedActions(request)
                }
            }
            return coordinatedActions(clause)
        }
        for (clause, kindHint) in actions {
            try Task.checkCancellation()
            let normalized = Self.normalized(clause)
            if let day = Self.agreedDay(in: normalized) {
                precedingDay = day
                precedingAction = nil
                continue
            }

            defer { precedingDay = nil }
            let lower = normalized.lowercased()
            if let index = precedingAction,
               isRevision(clause, of: intents[index]) {
                let previous = intents.remove(at: index)
                precedingAction = nil
                if let replacement = Self.intent(from: clause, inheritedDay: nil) {
                    intents.append(replacement)
                    precedingAction = intents.count - 1
                } else if lower.range(of: Self.cancellation, options: .regularExpression) == nil {
                    // A correction without a complete replacement leaves timing for review.
                    intents.append(Intent(
                        kind: previous.kind,
                        sourcePhrase: clause,
                        entities: previous.entities.filter { $0.kind != .dateTime },
                        confidence: .low,
                        ambiguous: true,
                        attribution: .userAction,
                        actionTitle: previous.actionTitle ?? previous.sourcePhrase
                    ))
                }
                continue
            }

            precedingAction = nil
            if let intent = Self.intent(from: clause, inheritedDay: precedingDay, kindHint: kindHint) {
                intents.append(intent)
                precedingAction = intents.count - 1
            }
        }
        return intents
    }

    nonisolated private static func isRevision(_ clause: String, of previous: Intent) -> Bool {
        let lower = clause.lowercased().replacingOccurrences(of: "’", with: "'")
        if lower.range(of: correction, options: .regularExpression) != nil { return true }
        let subject = previous.kind == .meeting ? "the (?:meeting|appointment)" : "the (?:task|reminder)"
        let status = "^(?:(?:it's|it is|\(subject) is)\\s+)?(?:cancelled|canceled|called off)\\b"
        return lower.range(of: status, options: .regularExpression) != nil
    }

    nonisolated private static func clauses(in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: separator, options: [.caseInsensitive]) else { return [text] }
        var start = text.startIndex
        var clauses: [String] = []
        for separatorMatch in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let range = Range(separatorMatch.range, in: text) else { continue }
            let clause = String(text[start..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            // A dotted meridiem can end a sentence or be followed by a time qualifier.
            if clause.range(of: #"(?i)[ap]\.$"#, options: .regularExpression) != nil,
               text[range.upperBound...].range(of: #"(?i)^m\b"#, options: .regularExpression) != nil { continue }
            if clause.range(of: #"(?i)(?<![a-z])[ap]\.\s*m\.$"#, options: .regularExpression) != nil,
               text[range.upperBound...].range(of: #"(?i)^(?:at|in|on|utc|gmt|today|tomorrow|[a-z]+day)\b"#, options: .regularExpression) != nil {
                continue
            }
            if !clause.isEmpty { appendClause(clause, to: &clauses) }
            start = range.upperBound
        }
        let last = String(text[start...]).trimmingCharacters(in: .whitespacesAndNewlines)
        if !last.isEmpty { appendClause(last, to: &clauses) }
        return clauses
    }

    nonisolated private static func appendClause(_ clause: String, to clauses: inout [String]) {
        if let preceding = clauses.last, let last = preceding.last, !".?!".contains(last),
           !clause.hasSuffix("?"), let _ = intent(from: preceding, inheritedDay: nil) {
            let lower = clause.lowercased()
            let startsWithTiming = lower.range(
                of: #"^(?:(?:at|on|by|from|today|tomorrow|tonight|this|next|mon(?:day)?|tue(?:sday)?|wed(?:nesday)?|thu(?:rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)\b|\d{1,2}(?::\d{2}|\s*[ap]m\b))"#,
                options: .regularExpression
            ) != nil
            let previousIsIncomplete = preceding.range(
                of: #"(?i)\b(?:to|at|with|on|by|from)$"#,
                options: .regularExpression
            ) != nil
            if case nil = intent(from: clause, inheritedDay: nil), startsWithTiming || previousIsIncomplete {
                clauses[clauses.count - 1] += "\n" + clause
                return
            }
        }
        clauses.append(clause)
    }

    nonisolated private static func coordinatedActions(_ clause: String) -> [(String, IntentKind?)] {
        // Split a shared reminder request only when both tasks have their own explicit day.
        let pattern = #"(?i)\s+(?:and(?: then)?|then)\s+(?:to\s+)?"#
        guard let action = intent(from: clause, inheritedDay: nil),
              action.kind == .reminder || action.kind == .task,
              let regex = try? NSRegularExpression(pattern: pattern) else { return [(clause, nil)] }
        let boundaries = regex.matches(in: clause, range: NSRange(clause.startIndex..., in: clause))
        guard !boundaries.isEmpty else { return [(clause, nil)] }
        var parts: [String] = []
        var start = clause.startIndex
        for boundary in boundaries {
            guard let range = Range(boundary.range, in: clause) else { continue }
            let head = String(clause[start..<range.lowerBound])
            let tail = String(clause[range.upperBound...])
            guard ScheduleParser.mentionsDay(head), !tail.isEmpty, startsWithPredicate(tail) else { continue }
            parts.append(head)
            start = range.upperBound
        }
        parts.append(String(clause[start...]))
        guard parts.count > 1, parts.allSatisfy(ScheduleParser.mentionsDay) else { return [(clause, nil)] }
        return parts.enumerated().map { ($0.element, $0.offset == 0 ? nil : action.kind) }
    }

    // Use the grammatical position in the actual clause. Noun lists with multiple
    // dates do not acquire a new action merely because they contain a conjunction.
    nonisolated private static func startsWithPredicate(_ phrase: String) -> Bool {
        if phrase.range(of: directTask, options: [.regularExpression, .caseInsensitive]) != nil { return true }
        if phrase.range(of: #"^(?:call|buy|book|pick up|drop off)\s+\S"#,
                        options: [.regularExpression, .caseInsensitive]) != nil { return true }
        if NLTagger.availableTagSchemes(for: .word, language: .english).contains(.lexicalClass) {
            let tagger = NLTagger(tagSchemes: [.lexicalClass])
            tagger.string = phrase
            tagger.setLanguage(.english, range: phrase.startIndex..<phrase.endIndex)
            return tagger.tag(at: phrase.startIndex, unit: .word, scheme: .lexicalClass).0 == .verb
        }
        // Some offline environments have tokenization only. Within an established
        // request with two separately dated clauses, recognize a transitive verb
        // followed by a determiner and object. Exclude prepositional continuations.
        let objectFrame = #"^[\p{L}]+\s+(?:the|a|an|my|our|your|this|that|these|those)\s+\p{L}"#
        let modifier = #"^(?:at|in|on|to|from|for|by|with|without|of|off|as|over|under|around|near|beside|between|behind|before|after|during|until|through|past|inside|outside|across|above|below|along|against|towards?|into|onto|since|like|within|again|also|especially|only)\b"#
        return phrase.range(of: objectFrame, options: [.regularExpression, .caseInsensitive]) != nil
            && phrase.range(of: modifier, options: [.regularExpression, .caseInsensitive]) == nil
    }

    nonisolated private static func normalized(_ clause: String) -> String {
        clause.replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(
                of: #"^\s*(?:(?:[-•*]|\d+[.)])\s+|(?:also|then|actually|correction)[,:]?\s+|(?:me|you):\s*)*"#,
                with: "", options: [.regularExpression, .caseInsensitive]
            )
    }

    nonisolated private static func intent(
        from clause: String, inheritedDay: String?, kindHint: IntentKind? = nil
    ) -> Intent? {
        let text = normalized(clause)
        let lower = text.lowercased()
        let requestText = lower
        let readerSpeaking = clause.range(of: #"^(?:me|you):"#, options: [.regularExpression, .caseInsensitive]) != nil
        if readerSpeaking, lower.range(of: requestFrame, options: .regularExpression) != nil { return nil }
        let request = requestText.range(of: requestFrame, options: .regularExpression)
        let requestedTask = request.map { String(requestText[$0.upperBound...]) }
        let isRequest = requestedTask?.range(of: directTask, options: .regularExpression) != nil
        let politeRequest = requestText.range(of: #"^(?:(?:can|could|would|will) you|can u) (?:please )?remind me\b"#, options: .regularExpression)
        guard !lower.hasSuffix("?") || politeRequest != nil || isRequest else { return nil }
        guard lower.range(of: #"^(?:if|unless)\b|\b(?:maybe|perhaps|might|if needed|just kidding)\b"#,
                          options: .regularExpression) == nil else { return nil }

        let kind: IntentKind
        if let kindHint {
            kind = kindHint
        } else if politeRequest != nil || lower.range(of: reminder, options: .regularExpression) != nil {
            kind = .reminder
        } else if lower.range(of: task, options: .regularExpression) != nil
                    || isRequest || isDirectTask(lower) {
            kind = .task
        } else if lower.range(of: meeting, options: .regularExpression) != nil
                    || lower.range(of: personalBooking, options: .regularExpression) != nil {
            guard lower.range(of: cancellation, options: .regularExpression) == nil else { return nil }
            kind = .meeting
        } else if lower.range(of: commitment, options: .regularExpression) != nil {
            kind = lower.range(of: #"^i(?:'ll| will)\s+(?:meet|attend)\b"#, options: .regularExpression) != nil
                ? .meeting : .commitment
        } else {
            return nil
        }

        var entities: [IntentEntity] = []
        if kind == .meeting, let inheritedDay, !ScheduleParser.mentionsDay(text) {
            entities.append(IntentEntity(kind: .dateTime, rawExpression: inheritedDay))
        }
        if let location = capture(
            #"(?i)\b(?:at|in) ((?:the\s+|[A-Z][\p{L}.'’-]*\s+)[^,;.!?]*?)(?=\s+(?:at|on|from|today|tomorrow|[a-z]+day)\b|[,.!?]|$)"#,
            in: text
        )?.trimmingCharacters(in: .whitespaces), !location.isEmpty,
           !ScheduleParser.mentionsDay(location),
           location.range(of: #"(?i)^(?:noon|midnight|dawn|dusk|sunrise|sunset)\b"#,
                          options: .regularExpression) == nil {
            entities.append(IntentEntity(kind: .location, rawExpression: location))
        }
        if let person = capture(#"\b(?:[Cc]all|[Mm]eet(?: with)?|with) ([\p{Lu}][\p{L}'’-]*(?: [\p{Lu}][\p{L}'’-]*)?)\b"#, in: text),
           !ScheduleParser.mentionsDay(person) {
            entities.append(IntentEntity(kind: .person, rawExpression: person))
        }
        return Intent(
            kind: kind,
            sourcePhrase: clause,
            entities: entities,
            confidence: .medium,
            attribution: .userAction
        )
    }

    nonisolated private static func isDirectTask(_ lower: String) -> Bool {
        guard lower.range(of: directTask, options: .regularExpression) != nil,
              let boundary = lower.range(of: deadline, options: .regularExpression) else { return false }
        return ScheduleParser.mentionsDay(String(lower[boundary.upperBound...]))
    }

    nonisolated static func agreedDay(in clause: String) -> String? {
        capture("(?i)" + acceptedDay, in: clause.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    nonisolated private static func capture(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }
}
