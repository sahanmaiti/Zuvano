import CoreGraphics
import CoreText
import Darwin
import Foundation
import ImageIO
import SwiftData
import UniformTypeIdentifiers

struct Fixture {
    let id: String
    let group: String
    let source: String
    let text: String
}

struct IntentObservation: Encodable {
    let kind: String
    let phrase: String
    let entities: [String]
    let attribution: String

    init(_ intent: Intent) {
        kind = intent.kind.rawValue
        phrase = intent.sourcePhrase
        entities = intent.entities.map(\.rawExpression)
        attribution = intent.attribution.rawValue
    }
}

struct Draft: Encodable {
    let intent: String
    let kind: String
    let title: String
    let phrase: String
    let person: String?
    let location: String?
    let start: String?
    let end: String?
    let allDay: Bool
    let ambiguous: Bool
    let canCreate: Bool
    /// Added by "Add All" without the person including it first.
    let includedByDefault: Bool
    let confidence: String
    let pending: Bool

    init(_ value: ActionDraftSnapshot) {
        intent = value.intentKind.rawValue
        kind = value.actionKind.rawValue
        title = value.title
        phrase = value.sourcePhrase
        person = value.person
        location = value.location
        start = value.when?.startDate?.formatted(.iso8601)
        end = value.when?.endDate?.formatted(.iso8601)
        allDay = value.when?.allDay ?? false
        ambiguous = value.ambiguous
        canCreate = DraftValidator.canCreate(value)
        includedByDefault = canCreate && !DraftValidator.needsCheckBeforeBatch(value)
        confidence = value.confidence.rawValue
        pending = value.confirmationState == .pending && value.executionState == .notStarted
    }
}

struct Sample: Encodable {
    let id: String
    let group: String
    let engine: String
    let variant: String
    let attempt: Int
    let source: String
    let extractionMs: Double?
    let inferenceMs: Double?
    let pipelineMs: Double
    let actualEngine: String?
    let status: String
    let text: String?
    let observations: [IntentObservation]
    let drafts: [Draft]
}

actor Trace: TextExtracting, UnderstandingEngine {
    let engine: any UnderstandingEngine
    var candidates: [IntentObservation] = []
    var actualEngine: String?
    var extractionMs: Double?
    var inferenceMs: Double?

    init(_ engine: any UnderstandingEngine) { self.engine = engine }

    func extract(from source: Source) async throws -> ExtractedText {
        let start = ContinuousClock.now
        defer { extractionMs = milliseconds(since: start) }
        return try await VisionTextExtractor().extract(from: source)
    }

    func understand(_ text: String) async throws -> UnderstandingResult {
        let start = ContinuousClock.now
        defer { inferenceMs = milliseconds(since: start) }
        let result = try await engine.understand(text)
        candidates = result.intents.map(IntentObservation.init)
        actualEngine = result.engine.rawValue
        return result
    }
}

func milliseconds(since start: ContinuousClock.Instant) -> Double {
    let duration = start.duration(to: .now).components
    return Double(duration.seconds) * 1_000 + Double(duration.attoseconds) / 1e15
}

enum BenchmarkError: Error { case badInput, imageFailed }

func screenshot(_ text: String, id: String) throws -> Data {
    let lines = text.components(separatedBy: "\n")
    let width = 2_000
    let height = max(160, 92 + lines.count * 48)
    let rotated = id == "rotated"
    let context = CGContext(
        data: nil, width: rotated ? height : width, height: rotated ? width : height,
        bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )
    guard let context else { throw BenchmarkError.imageFailed }
    if rotated {
        context.translateBy(x: 0, y: Double(width))
        context.rotate(by: -.pi / 2)
    }
    context.setFillColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    if id == "sloped" {
        context.translateBy(x: 0, y: -10)
        context.rotate(by: .pi / 90)
    }
    let font = CTFontCreateWithName("Helvetica" as CFString, id == "noisy" ? 26 : 35, nil)
    let color = CGColor(gray: 0.09, alpha: 1)
    let attributes: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
    ]
    for (index, line) in lines.enumerated() {
        context.textPosition = CGPoint(x: 36, y: height - 68 - 48 * index)
        CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: line, attributes: attributes)), context)
    }
    guard let image = context.makeImage() else { throw BenchmarkError.imageFailed }
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
        throw BenchmarkError.imageFailed
    }
    let properties: [CFString: Any] = [
        kCGImagePropertyOrientation: (rotated ? CGImagePropertyOrientation.left : .up).rawValue,
        kCGImageDestinationLossyCompressionQuality: id == "noisy" ? 0.45 : 0.90
    ]
    CGImageDestinationAddImage(destination, image, properties as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { throw BenchmarkError.imageFailed }
    return data as Data
}

func loadFixtures(_ directory: URL) throws -> [Fixture] {
    let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "txt" }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
    return try files.flatMap { url in
        try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map { line in
            let fields = line.split(separator: "|", maxSplits: 3, omittingEmptySubsequences: false)
            guard fields.count == 4 else { throw BenchmarkError.badInput }
            return Fixture(id: String(fields[0]), group: url.deletingPathExtension().lastPathComponent,
                           source: String(fields[1]), text: fields[3].replacingOccurrences(of: "\\n", with: "\n"))
        }
    }
}

func run(
    _ fixture: Fixture, engine name: String, variant: String, attempt: Int,
    store: ActionStore, handoff: ShareHandoffStore, reference: Date
) async throws -> Sample {
    let engine: any UnderstandingEngine
    switch name {
    case "fallback": engine = FallbackUnderstandingEngine()
    case "composite": engine = CompositeUnderstandingEngine()
    default: engine = FoundationModelsUnderstandingEngine()
    }
    let trace = Trace(engine)
    let pipeline = IntakePipeline(store: store, extractor: trace, understandingEngine: trace, now: { reference })
    let start = ContinuousClock.now
    let source: Source
    let sourceName = variant == "paste" ? "text" : fixture.source
    switch sourceName {
    case "text":
        source = .pastedText(fixture.text)
    case "shared-text", "share-image":
        let payload: Source = sourceName == "shared-text"
            ? .sharedText(fixture.text) : .sharedImage(try screenshot(fixture.text, id: fixture.id))
        let token = try handoff.write(source: payload).token
        defer { handoff.delete(token: token) }
        source = try handoff.load(token: token)
    case "image":
        source = .pickedImage(try screenshot(fixture.text, id: fixture.id))
    default:
        throw BenchmarkError.badInput
    }

    let outcome: ReviewOutcome?
    let status: String
    do {
        let review = try await pipeline.startIntake(from: source)
        outcome = review
        status = review.snapshot.failureReason?.rawValue ?? review.snapshot.processingState.rawValue
    } catch {
        outcome = nil
        status = String(describing: error)
    }

    let duration = milliseconds(since: start)
    let sample = await Sample(
        id: fixture.id, group: fixture.group, engine: name, variant: variant, attempt: attempt, source: sourceName,
        extractionMs: trace.extractionMs, inferenceMs: trace.inferenceMs, pipelineMs: duration,
        actualEngine: trace.actualEngine, status: status, text: outcome?.snapshot.extractedText,
        observations: trace.candidates, drafts: outcome?.drafts.map(Draft.init) ?? []
    )
    if let outcome { try await pipeline.discard(intakeID: outcome.snapshot.id) }
    return sample
}

let arguments = CommandLine.arguments
guard arguments.count >= 4, ["fallback", "foundationModels", "composite"].contains(arguments[2]) else {
    FileHandle.standardError.write(Data("Usage: benchmark FIXTURE_DIR ENGINE MODE [START END]\n".utf8))
    exit(64)
}
let fixtureDirectory = URL(fileURLWithPath: arguments[1])
if arguments[2] == "foundationModels", !FoundationModelsAvailability.isAvailable {
    FileHandle.standardError.write(Data("Foundation Models unavailable on this host. No model cases executed.\n".utf8))
    exit(69)
}
let fixtures = try loadFixtures(fixtureDirectory)
let output = JSONEncoder()
output.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
let reference = ISO8601DateFormatter().date(from: "2026-11-25T12:00:00Z")!
let container = try ModelContainer(
    for: IntakeRecord.self, ActionDraftRecord.self,
    configurations: ModelConfiguration(isStoredInMemoryOnly: true)
)
let store = ActionStore(modelContainer: container)
let directory = FileManager.default.temporaryDirectory.appendingPathComponent("zuvano-eval-\(UUID())")
defer { try? FileManager.default.removeItem(at: directory) }
await store.setImageStoreDirectory(directory.appendingPathComponent("images"))
let handoff = ShareHandoffStore(handoffDirectoryURL: directory.appendingPathComponent("handoff"))
let mode = arguments[3]
let lower = arguments.count > 4 ? (Int(arguments[4]) ?? 0) : 0
let upper = arguments.count > 5 ? (Int(arguments[5]) ?? fixtures.count) : fixtures.count
guard lower >= 0, upper <= fixtures.count, lower <= upper,
      ["primary", "consistency", "stability", "all"].contains(mode) else { throw BenchmarkError.badInput }
let firstTwoByGroup = Set(Dictionary(grouping: fixtures, by: \.group).values.flatMap { $0.prefix(2).map(\.id) })
let consistencyIDs = Set(fixtures.filter { $0.source != "text" && !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
    .prefix(24).map(\.id))

for fixture in fixtures[lower..<upper] {
    var variations: [(String, Int)] = []
    if mode == "primary" || mode == "all" { variations.append(("original", 1)) }
    if (mode == "consistency" || mode == "all"), consistencyIDs.contains(fixture.id) {
        variations.append(("paste", 1))
    }
    if (mode == "stability" || mode == "all"), firstTwoByGroup.contains(fixture.id) {
        variations += [("original", 2), ("original", 3)]
    }
    for (variant, attempt) in variations {
        let sample = try await run(fixture, engine: arguments[2], variant: variant, attempt: attempt,
                                   store: store, handoff: handoff, reference: reference)
        var record = try output.encode(sample)
        record.append(0x0A)
        try FileHandle.standardOutput.write(contentsOf: record)
    }
}
