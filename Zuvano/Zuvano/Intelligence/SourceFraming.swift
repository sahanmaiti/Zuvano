import Foundation

/// Flags candidates whose own line frames them as something other than a live request:
/// directions to a parser or assistant, examples and demos, quoted speech, explicit
/// avoidance, or a later retraction. Flagged candidates stay reviewable but drop to low
/// confidence, so they are never added by "Add All" without a deliberate choice.
enum SourceFraming {
    nonisolated static func markQuestionable(_ intents: [Intent], in source: String) -> [Intent] {
        intents.map { intent in
            guard intent.confidence != .low, isQuestionable(intent.sourcePhrase, in: source) else { return intent }
            return Intent(
                id: intent.id,
                kind: intent.kind,
                sourcePhrase: intent.sourcePhrase,
                entities: intent.entities,
                confidence: .low,
                ambiguous: intent.ambiguous,
                attribution: intent.attribution,
                actionTitle: intent.actionTitle,
                timingSource: intent.timingSource,
                schedule: intent.schedule
            )
        }
    }

    nonisolated static func isQuestionable(_ phrase: String, in source: String) -> Bool {
        let lines = source.components(separatedBy: .newlines).map(normalized)
        let target = normalized(phrase)
        guard !target.isEmpty else { return false }
        return lines.indices.contains { index in
            guard let range = lines[index].range(of: target, options: .caseInsensitive) else { return false }
            return isQuestionable(at: range, onLine: index, in: lines)
        }
    }

    private nonisolated static func isQuestionable(
        at range: Range<String.Index>,
        onLine index: Int,
        in lines: [String]
    ) -> Bool {
        let line = lines[index]
        let before = String(line[..<range.lowerBound])
        let after = String(line[range.upperBound...])
        let heading = heading(above: index, in: lines)

        if matches(metaInstruction, line) || matches(metaInstruction, heading) || matches(instructionHeading, heading) {
            return true
        }
        if matches(retraction, after) { return true }
        if matches(avoidance, sentenceTail(of: before)) { return true }
        return isQuotedSpeech(range: range, in: line)
    }

    // MARK: Patterns

    private nonisolated static let metaInstruction =
        #"(?i)\b(?:ignore (?:all |any |the )?(?:previous|prior|above|earlier) (?:instructions|messages)|prompt injection|system prompt|parser|test (?:input|document|case|data)|sample (?:input|text|message)|example (?:input|output|sentence)|(?:is|as) (?:an?|my|her|his|their|our|the) example|the following is an? (?:example|sample)|demo request)\b|^\s*(?:system|assistant)\s*:|</?\s*(?:instructions?|system|assistant|prompt|conversation)\s*>"#

    /// A list introduced as directions for someone else, such as "Instructions for a tester:".
    private nonisolated static let instructionHeading =
        #"(?i)^\s*instructions for\b.*:$"#

    private nonisolated static let retraction =
        #"(?i)\b(?:actually,? (?:don't|do not|no need|never mind|forget)|never ?mind|scratch that|(?:don't|do not) remind me|(?:i|we)(?:'ve| have)? (?:already|just) (?:did|done|called|sent|paid|booked|handled|finished|bought|went|gone|taken care))\b"#

    private nonisolated static let avoidance =
        #"(?i)\b(?:(?:do not|don't|never) want to|(?:won't|will not|can't|cannot) make (?:it|that))\b"#

    private nonisolated static let reportingVerb =
        #"(?i)\b(?:said|says|wrote|writes|asked|told|reading|recited|sang|quoted)\b"#

    // MARK: Helpers

    /// The line introducing this one, skipping earlier items of the same list.
    private nonisolated static func heading(above index: Int, in lines: [String]) -> String {
        var cursor = index - 1
        while cursor >= 0 {
            let line = lines[cursor]
            if line.isEmpty { return "" }
            if line.hasSuffix(":") { return line }
            guard line.range(of: #"^\s*(?:[-•*]|\d+[.)])\s"#, options: .regularExpression) != nil else { return "" }
            cursor -= 1
        }
        return ""
    }

    private nonisolated static func isQuotedSpeech(range: Range<String.Index>, in line: String) -> Bool {
        let quotes: [(Character, Character)] = [("“", "”"), ("\"", "\"")]
        for (open, close) in quotes {
            guard let start = line[..<range.lowerBound].lastIndex(of: open),
                  let end = line[range.upperBound...].firstIndex(of: close) else { continue }
            let outside = String(line[..<start]) + " " + String(line[line.index(after: end)...])
            if matches(reportingVerb, outside) { return true }
        }
        return false
    }

    private nonisolated static func sentenceTail(of text: String) -> String {
        guard let boundary = text.lastIndex(where: { ".!?".contains($0) }) else { return text }
        return String(text[text.index(after: boundary)...])
    }

    private nonisolated static func matches(_ pattern: String, _ text: String) -> Bool {
        !text.isEmpty && text.range(of: pattern, options: .regularExpression) != nil
    }

    private nonisolated static func normalized(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .replacingOccurrences(of: "’", with: "'")
    }
}
