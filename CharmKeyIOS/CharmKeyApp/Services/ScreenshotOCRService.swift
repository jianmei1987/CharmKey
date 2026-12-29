import Foundation
import UIKit
import Vision
import CharmKeyCore

public struct OnDeviceOCRResult: Sendable {
    public let transcript: ParsedScreenshotTranscript
    public let compressedImageBase64: String?
}

/// Performs on-device Apple Vision OCR + spatial bubble classification,
/// and prepares a bandwidth-friendly JPEG base64 payload for the backend Vision LLM.
public final class ScreenshotOCRService: @unchecked Sendable {
    private let bubbleParser = VisionBubbleParser()

    public init() {}

    public func process(image: UIImage, includeBase64: Bool = true) async throws -> OnDeviceOCRResult {
        let base64 = includeBase64 ? compressToBase64(image: image, maxDimension: 1080, quality: 0.72) : nil
        let lines = try await recognizeTextLines(in: image)
        let transcript = bubbleParser.parse(lines: lines)
        return OnDeviceOCRResult(transcript: transcript, compressedImageBase64: base64)
    }

    private func recognizeTextLines(in image: UIImage) async throws -> [RecognizedTextLine] {
        guard let cgImage = image.cgImage else {
            return []
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { req, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                let observations = (req.results as? [VNRecognizedTextObservation]) ?? []
                let mapped: [RecognizedTextLine] = observations.compactMap { obs in
                    guard let candidate = obs.topCandidates(1).first else { return nil }
                    let box = obs.boundingBox
                    // Convert Vision bottom-left normalized coordinates to top-left origin
                    return RecognizedTextLine(
                        text: candidate.string,
                        minX: Double(box.minX),
                        topY: Double(1.0 - box.maxY),
                        width: Double(box.width),
                        height: Double(box.height),
                        confidence: Double(candidate.confidence)
                    )
                }
                continuation.resume(returning: mapped)
            }

            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func compressToBase64(image: UIImage, maxDimension: CGFloat, quality: CGFloat) -> String? {
        let size = image.size
        let longest = max(size.width, size.height)
        let targetImage: UIImage
        if longest > maxDimension, longest > 0 {
            let scale = maxDimension / longest
            let newSize = CGSize(width: size.width * scale, height: size.height * scale)
            let renderer = UIGraphicsImageRenderer(size: newSize)
            targetImage = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: newSize))
            }
        } else {
            targetImage = image
        }
        return targetImage.jpegData(compressionQuality: quality)?.base64EncodedString()
    }
}
