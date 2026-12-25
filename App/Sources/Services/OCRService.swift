import CoreImage
import UIKit
import Vision
import CardCore

struct OCRResult {
    let rawText: String
    let blocks: [OCRTextBlock]
}

protocol OCRService {
    func recognize(image: UIImage) async throws -> OCRResult
}

enum OCRServiceError: Error, LocalizedError {
    case noText
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .noText: return "没有识别到文字，请换一张更清晰的名片"
        case .encodingFailed: return "图片处理失败"
        }
    }
}

/// Vision 原生 OCR：中英混合，支持低分辨率/低置信图像 Core Image 预处理多通道择优，输出原始文本 + 带位置的行。
final class VisionOCRService: OCRService {
    private static let ciContext = CIContext()

    func recognize(image: UIImage) async throws -> OCRResult {
        let normalized = image.normalizedUp()
        guard let cgImage = normalized.cgImage else {
            throw OCRServiceError.encodingFailed
        }
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<OCRResult, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let initialBlocks = try Self.performVisionOCR(on: cgImage)
                    let minSide = min(cgImage.width, cgImage.height)
                    let meanConf = Self.meanConfidence(initialBlocks)
                    var bestBlocks = initialBlocks

                    if minSide < 1000 || initialBlocks.count < 4 || meanConf < 0.80,
                       let preprocessed = Self.preprocessForOCR(cgImage),
                       let enhancedBlocks = try? Self.performVisionOCR(on: preprocessed) {
                        if Self.qualityScore(enhancedBlocks) > Self.qualityScore(bestBlocks) {
                            bestBlocks = enhancedBlocks
                        }
                    }

                    if bestBlocks.isEmpty {
                        continuation.resume(throwing: OCRServiceError.noText)
                        return
                    }
                    let rawText = bestBlocks.map(\.text).joined(separator: "\n")
                    continuation.resume(returning: OCRResult(rawText: rawText, blocks: bestBlocks))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func performVisionOCR(on cgImage: CGImage) throws -> [OCRTextBlock] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
        #if targetEnvironment(simulator)
        request.usesCPUOnly = true
        #endif
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        try handler.perform([request])
        let observations = request.results ?? []
        let sorted = observations.sorted { lhs, rhs in
            if abs(lhs.boundingBox.midY - rhs.boundingBox.midY) > 0.01 {
                return lhs.boundingBox.midY > rhs.boundingBox.midY
            }
            return lhs.boundingBox.minX < rhs.boundingBox.minX
        }
        return sorted.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let box = observation.boundingBox
            return OCRTextBlock(
                text: candidate.string,
                confidence: Double(candidate.confidence),
                boundingBox: NormalizedRect(
                    x: Double(box.minX),
                    y: Double(box.minY),
                    width: Double(box.width),
                    height: Double(box.height)
                )
            )
        }
    }

    static func preprocessForOCR(_ cgImage: CGImage) -> CGImage? {
        var ciImage = CIImage(cgImage: cgImage)
        let width = ciImage.extent.width
        let height = ciImage.extent.height
        let minSide = min(width, height)
        let maxSide = max(width, height)

        if minSide > 0 && minSide < 1000 {
            let desiredScale = 1200.0 / minSide
            let cappedScale = min(desiredScale, 2400.0 / max(maxSide, 1.0))
            if cappedScale > 1.05, let lanczos = CIFilter(name: "CILanczosScaleTransform") {
                lanczos.setValue(ciImage, forKey: kCIInputImageKey)
                lanczos.setValue(cappedScale, forKey: kCIInputScaleKey)
                lanczos.setValue(1.0, forKey: kCIInputAspectRatioKey)
                if let scaled = lanczos.outputImage {
                    ciImage = scaled
                }
            }
        }

        if let color = CIFilter(name: "CIColorControls") {
            color.setValue(ciImage, forKey: kCIInputImageKey)
            color.setValue(1.15, forKey: kCIInputContrastKey)
            color.setValue(0.85, forKey: kCIInputSaturationKey)
            if let out = color.outputImage { ciImage = out }
        }

        if let sharpen = CIFilter(name: "CIUnsharpMask") {
            sharpen.setValue(ciImage, forKey: kCIInputImageKey)
            sharpen.setValue(1.6, forKey: kCIInputRadiusKey)
            sharpen.setValue(0.70, forKey: kCIInputIntensityKey)
            if let out = sharpen.outputImage { ciImage = out }
        }

        return ciContext.createCGImage(ciImage, from: ciImage.extent)
    }

    private static func meanConfidence(_ blocks: [OCRTextBlock]) -> Double {
        guard !blocks.isEmpty else { return 0 }
        return blocks.reduce(0.0) { $0 + $1.confidence } / Double(blocks.count)
    }

    private static func qualityScore(_ blocks: [OCRTextBlock]) -> Double {
        guard !blocks.isEmpty else { return 0 }
        let parser = FieldParser()
        let fields = parser.parse(blocks)
        var fieldCount = 0
        if fields.name != nil { fieldCount += 1 }
        if fields.company != nil { fieldCount += 1 }
        if fields.jobTitle != nil { fieldCount += 1 }
        if !fields.mobiles.isEmpty { fieldCount += 1 }
        if !fields.phones.isEmpty { fieldCount += 1 }
        if !fields.faxes.isEmpty { fieldCount += 1 }
        if !fields.emails.isEmpty { fieldCount += 1 }
        if fields.website != nil { fieldCount += 1 }
        if fields.address != nil { fieldCount += 1 }
        let totalChars = min(blocks.reduce(0) { $0 + $1.text.count }, 120)
        return Double(fieldCount) * 10.0 + meanConfidence(blocks) * 5.0 + Double(totalChars) * 0.05
    }
}
