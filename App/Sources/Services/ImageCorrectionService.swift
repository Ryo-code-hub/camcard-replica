import UIKit
import CoreImage
import Vision

/// Core Image 透视校正与方向摆正：把检测到的四角校正成矩形名片，并在需要时自动/手动旋转 90°/180°/270°。
struct ImageCorrectionService {
    private let context = CIContext()

    func correct(_ image: UIImage, card: DetectedCard) -> UIImage? {
        let normalized = image.normalizedUp()
        guard let ciImage = CIImage(image: normalized) else { return nil }
        let width = ciImage.extent.width
        let height = ciImage.extent.height
        guard width > 0, height > 0 else { return nil }

        func point(_ p: CGPoint) -> CGPoint {
            CGPoint(x: p.x * width, y: p.y * height)
        }

        guard let filter = CIFilter(name: "CIPerspectiveCorrection") else { return nil }
        filter.setValue(ciImage, forKey: kCIInputImageKey)
        filter.setValue(CIVector(cgPoint: point(card.topLeft)), forKey: "inputTopLeft")
        filter.setValue(CIVector(cgPoint: point(card.topRight)), forKey: "inputTopRight")
        filter.setValue(CIVector(cgPoint: point(card.bottomRight)), forKey: "inputBottomRight")
        filter.setValue(CIVector(cgPoint: point(card.bottomLeft)), forKey: "inputBottomLeft")
        guard let output = filter.outputImage,
              output.extent.width > 1,
              output.extent.height > 1,
              let cgImage = context.createCGImage(output, from: output.extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage, scale: normalized.scale, orientation: .up)
    }

    /// 检测失败时的兜底：轻微内缩裁剪（并在差异分析中记录）。
    func fallbackCrop(_ image: UIImage, insetRatio: CGFloat = 0.03) -> UIImage {
        let normalized = image.normalizedUp()
        guard let cgImage = normalized.cgImage else { return normalized }
        let width = CGFloat(cgImage.width)
        let height = CGFloat(cgImage.height)
        let insetX = width * insetRatio
        let insetY = height * insetRatio
        let rect = CGRect(x: insetX, y: insetY, width: width - insetX * 2, height: height - insetY * 2).integral
        guard let cropped = cgImage.cropping(to: rect) else { return normalized }
        return UIImage(cgImage: cropped, scale: normalized.scale, orientation: .up)
    }

    /// 按顺时针 90° 的倍数旋转图像，并统一输出 `.up` 方向。
    func rotate(_ image: UIImage, quarterTurnsClockwise turns: Int) -> UIImage {
        let normalized = image.normalizedUp()
        let mod = ((turns % 4) + 4) % 4
        guard mod != 0, let ciImage = CIImage(image: normalized) else { return normalized }
        let orientation: CGImagePropertyOrientation
        switch mod {
        case 1: orientation = .right
        case 2: orientation = .down
        case 3: orientation = .left
        default: return normalized
        }
        let oriented = ciImage.oriented(orientation)
        guard let cgImage = context.createCGImage(oriented, from: oriented.extent) else { return normalized }
        return UIImage(cgImage: cgImage, scale: normalized.scale, orientation: .up)
    }

    /// 自动检测 0°/90°/180°/270° 方向并摆正到最可读的朝向（对应同伴审核 F2 / T06）。
    func autoOrient(_ image: UIImage) -> (image: UIImage, appliedQuarterTurns: Int) {
        let normalized = image.normalizedUp()
        let baseScore = orientationScore(for: normalized)

        // 常见正向名片直接放行，避免额外 OCR 开销
        if baseScore.chars >= 10 && baseScore.horizontalRatio >= 0.70 && baseScore.meanConfidence >= 0.65 {
            return (normalized, 0)
        }

        var bestTurns = 0
        var bestScore = baseScore
        var bestImage = normalized

        for turns in [1, 3, 2] {
            let candidate = rotate(normalized, quarterTurnsClockwise: turns)
            let score = orientationScore(for: candidate)
            if score.total > bestScore.total {
                bestScore = score
                bestTurns = turns
                bestImage = candidate
            }
        }

        // 仅当备选方向明显更优（至少 +20% 且至少 4 个字符）才旋转，防止误转
        if bestTurns != 0 && bestScore.chars >= 4 && bestScore.total >= baseScore.total * 1.20 {
            return (bestImage, bestTurns)
        }
        return (normalized, 0)
    }

    private struct OrientationScore {
        let total: Double
        let chars: Int
        let horizontalRatio: Double
        let meanConfidence: Double
    }

    private func orientationScore(for image: UIImage) -> OrientationScore {
        guard let cgImage = image.cgImage else {
            return OrientationScore(total: 0, chars: 0, horizontalRatio: 0, meanConfidence: 0)
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        #if targetEnvironment(simulator)
        request.usesCPUOnly = true
        #endif

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return OrientationScore(total: 0, chars: 0, horizontalRatio: 0, meanConfidence: 0)
        }

        let observations = request.results ?? []
        guard !observations.isEmpty else {
            return OrientationScore(total: 0, chars: 0, horizontalRatio: 0, meanConfidence: 0)
        }

        var weightedChars = 0.0
        var totalChars = 0
        var confidenceSum = 0.0
        var horizontalCount = 0

        for obs in observations {
            guard let top = obs.topCandidates(1).first else { continue }
            let count = top.string.trimmingCharacters(in: .whitespacesAndNewlines).count
            let conf = Double(top.confidence)
            totalChars += count
            weightedChars += Double(count) * conf
            confidenceSum += conf
            let box = obs.boundingBox
            if box.width >= box.height * 1.10 {
                horizontalCount += 1
            }
        }

        let obsCount = Double(observations.count)
        let horizontalRatio = Double(horizontalCount) / max(obsCount, 1)
        let meanConfidence = confidenceSum / max(obsCount, 1)
        let score = weightedChars * (0.55 + 0.45 * horizontalRatio)
        return OrientationScore(
            total: score,
            chars: totalChars,
            horizontalRatio: horizontalRatio,
            meanConfidence: meanConfidence
        )
    }
}
