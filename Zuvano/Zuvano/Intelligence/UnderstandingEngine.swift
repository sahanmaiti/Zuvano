import Foundation

protocol UnderstandingEngine: Sendable {
    func understand(_ text: String) async throws -> UnderstandingResult
}

struct MockUnderstandingEngine: UnderstandingEngine {
    nonisolated let result: Result<UnderstandingResult, UnderstandingError>

    nonisolated init(result: Result<UnderstandingResult, UnderstandingError>) {
        self.result = result
    }

    nonisolated func understand(_ text: String) async throws -> UnderstandingResult {
        _ = text
        return try result.get()
    }
}

/// Route complete direct requests locally. Contextual input uses the primary engine with error recovery.
struct CompositeUnderstandingEngine: UnderstandingEngine {
    private let primary: any UnderstandingEngine
    private let fallback: any UnderstandingEngine
    private let usesDefaultPrimary: Bool

    nonisolated init(
        primary: (any UnderstandingEngine)? = nil,
        fallback: any UnderstandingEngine = FallbackUnderstandingEngine()
    ) {
        // An explicitly injected primary retains control of engine selection.
        self.usesDefaultPrimary = primary == nil
        self.primary = primary ?? FoundationModelsUnderstandingEngine()
        self.fallback = fallback
    }

    nonisolated func understand(_ text: String) async throws -> UnderstandingResult {
        try Task.checkCancellation()
        if usesDefaultPrimary, let plan = ConversationPlan.match(text) {
            return UnderstandingResult(intents: [plan], engine: .fallback)
        }
        if usesDefaultPrimary, let direct = try await FallbackUnderstandingEngine.explicitRequests(in: text) {
            return direct
        }
        do {
            return try await primary.understand(text)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try Task.checkCancellation()
            return try await fallback.understand(text)
        }
    }
}

/// Explicit reference blocks in pasted text, OCR and shares have the same scope.
/// Work in source order and leave live text on each side in separate segments
/// so the extractor cannot borrow a date or a speaker across a removed block.
enum ActionSource {
    nonisolated static func segments(in source: String) -> [String] {
        var segments: [String] = []
        var lines: [String] = []
        var insideReference = false

        func flush() {
            let segment = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !segment.isEmpty { segments.append(segment) }
            lines.removeAll(keepingCapacity: true)
        }

        for line in source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                insideReference = false
                lines.append(line)
                continue
            }
            // Only a structural label marks a block. The same words inside a
            // request ("remind me to review the example") carry no such meaning.
            let label = #"^(?:(?:worked |usage )?example(?: sentence| input)?|(?:sample|test) input|advertisement|sponsored content)$"#
            let fields = trimmed.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            if let heading = fields.first?.trimmingCharacters(in: .whitespaces),
               heading.range(of: label, options: [.regularExpression, .caseInsensitive]) != nil {
                flush()
                insideReference = fields.count == 1 || fields[1].trimmingCharacters(in: .whitespaces).isEmpty
            } else if !insideReference {
                lines.append(line)
            }
        }
        flush()
        return segments
    }
}
