import Foundation
import Vision

struct VisionTextExtractor: TextExtracting {
    nonisolated private let passthrough = PassthroughTextExtractor()

    nonisolated init() {}

    nonisolated func extract(from source: Source) async throws -> ExtractedText {
        switch source.type {
        case .text, .shareText:
            return try await passthrough.extract(from: source)
        case .image, .shareImage:
            guard let imageData = source.imageData, !imageData.isEmpty else {
                throw ExtractionError.invalidImage
            }
            return try await recognizeText(in: imageData)
        }
    }

    @concurrent
    nonisolated private func recognizeText(in imageData: Data) async throws -> ExtractedText {
        try Task.checkCancellation()
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true

        // The data overload lets Vision read orientation metadata along with the image.
        let observations = try await request.perform(on: imageData)
        try Task.checkCancellation()
        let candidates = observations.compactMap { $0.topCandidates(1).first }
        let text = candidates.map(\.string).joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw ExtractionError.emptyResult }
        let confidence = candidates.reduce(0.0) { $0 + Double($1.confidence) } / Double(candidates.count)
        return ExtractedText(text: text, method: .ocr, ocrConfidence: confidence)
    }
}
