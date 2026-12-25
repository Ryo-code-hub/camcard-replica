import Foundation
import CoreImage
import ImageIO
import Vision
import CardCore

// macOS 命令行 OCR 评测：对 sample_data 里的合成名片跑 Vision OCR，
// 用 FieldParser 解析并与 ground truth 比对，输出字段准确率、"虚构字段"统计，
// 以及按名片类型 / 拍摄场景分组的准确率（对应作业 7.3、7.4 的覆盖要求）。

enum EvalError: Error {
    case imageLoadFailed(String)
    case badManifest
}

func normalized(_ value: String) -> String {
    value.lowercased()
        .replacingOccurrences(of: " ", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

func digits(_ value: String) -> String {
    value.filter { $0.isNumber }
}

func matchesText(_ actual: String?, expected: String) -> Bool {
    guard let actual else { return false }
    return normalized(actual) == normalized(expected)
}

func containsNumber(_ actual: [String], expected: String) -> Bool {
    let target = digits(expected)
    guard !target.isEmpty else { return false }
    return actual.contains { digits($0) == target }
}

func containsText(_ actual: [String], expected: String) -> Bool {
    actual.contains { normalized($0) == normalized(expected) }
}

/// ground truth 里多值字段既可以是字符串，也可以是字符串数组。
func expectedList(_ value: Any?) -> [String] {
    if let string = value as? String {
        return string.isEmpty ? [] : [string]
    }
    if let array = value as? [String] {
        return array.filter { !$0.isEmpty }
    }
    return []
}

let sharedCIContext = CIContext()

func runVisionOCR(on cgImage: CGImage) throws -> [OCRTextBlock] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
    let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
    try handler.perform([request])
    let observations = (request.results ?? []).sorted { lhs, rhs in
        if abs(lhs.boundingBox.midY - rhs.boundingBox.midY) > 0.01 {
            return lhs.boundingBox.midY > rhs.boundingBox.midY
        }
        return lhs.boundingBox.minX < rhs.boundingBox.minX
    }
    return observations.compactMap { observation in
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

func rectifyIfDetected(_ cgImage: CGImage) -> CGImage? {
    let request = VNDetectRectanglesRequest()
    request.minimumConfidence = 0.75
    request.maximumObservations = 1
    request.minimumAspectRatio = 0.35
    request.maximumAspectRatio = 1.0
    request.minimumSize = 0.25
    let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
    guard (try? handler.perform([request])) != nil,
          let rect = request.results?.first,
          let filter = CIFilter(name: "CIPerspectiveCorrection") else {
        return nil
    }
    let ciImage = CIImage(cgImage: cgImage)
    let w = ciImage.extent.width
    let h = ciImage.extent.height
    filter.setValue(ciImage, forKey: kCIInputImageKey)
    filter.setValue(CIVector(cgPoint: CGPoint(x: rect.topLeft.x * w, y: rect.topLeft.y * h)), forKey: "inputTopLeft")
    filter.setValue(CIVector(cgPoint: CGPoint(x: rect.topRight.x * w, y: rect.topRight.y * h)), forKey: "inputTopRight")
    filter.setValue(CIVector(cgPoint: CGPoint(x: rect.bottomRight.x * w, y: rect.bottomRight.y * h)), forKey: "inputBottomRight")
    filter.setValue(CIVector(cgPoint: CGPoint(x: rect.bottomLeft.x * w, y: rect.bottomLeft.y * h)), forKey: "inputBottomLeft")
    guard let output = filter.outputImage,
          output.extent.width > 100, output.extent.height > 100 else {
        return nil
    }
    return sharedCIContext.createCGImage(output, from: output.extent)
}

func preprocessForOCR(_ cgImage: CGImage) -> CGImage? {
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

    return sharedCIContext.createCGImage(ciImage, from: ciImage.extent)
}

func ocrQualityScore(_ blocks: [OCRTextBlock]) -> Double {
    guard !blocks.isEmpty else { return 0 }
    let fields = FieldParser().parse(blocks)
    var count = 0
    if fields.name != nil { count += 1 }
    if fields.company != nil { count += 1 }
    if fields.jobTitle != nil { count += 1 }
    if !fields.mobiles.isEmpty { count += 1 }
    if !fields.phones.isEmpty { count += 1 }
    if !fields.faxes.isEmpty { count += 1 }
    if !fields.emails.isEmpty { count += 1 }
    if fields.website != nil { count += 1 }
    if fields.address != nil { count += 1 }
    let meanConf = blocks.reduce(0.0) { $0 + $1.confidence } / Double(blocks.count)
    let totalChars = min(blocks.reduce(0) { $0 + $1.text.count }, 120)
    return Double(count) * 10.0 + meanConf * 5.0 + Double(totalChars) * 0.05
}

func runOCR(on url: URL) throws -> [OCRTextBlock] {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        throw EvalError.imageLoadFailed(url.lastPathComponent)
    }

    var bestBlocks = try runVisionOCR(on: cgImage)
    var bestScore = ocrQualityScore(bestBlocks)
    let meanConf = bestBlocks.isEmpty ? 0 : bestBlocks.reduce(0.0) { $0 + $1.confidence } / Double(bestBlocks.count)
    let needsExtraPass = min(cgImage.width, cgImage.height) < 400 || bestBlocks.count < 4 || meanConf < 0.78

    if needsExtraPass, let enhanced = preprocessForOCR(cgImage),
       let enhancedBlocks = try? runVisionOCR(on: enhanced) {
        let score = ocrQualityScore(enhancedBlocks)
        if score > bestScore {
            bestBlocks = enhancedBlocks
            bestScore = score
        }
    }

    if let rectified = rectifyIfDetected(cgImage) {
        if let rectBlocks = try? runVisionOCR(on: rectified) {
            let score = ocrQualityScore(rectBlocks)
            if score > bestScore {
                bestBlocks = rectBlocks
                bestScore = score
            }
        }
        let rectMeanConf = bestBlocks.isEmpty ? 0 : bestBlocks.reduce(0.0) { $0 + $1.confidence } / Double(bestBlocks.count)
        if (min(rectified.width, rectified.height) < 400 || rectMeanConf < 0.78),
           let enhancedRect = preprocessForOCR(rectified),
           let enhancedRectBlocks = try? runVisionOCR(on: enhancedRect) {
            let score = ocrQualityScore(enhancedRectBlocks)
            if score > bestScore {
                bestBlocks = enhancedRectBlocks
                bestScore = score
            }
        }
    }

    return bestBlocks
}

// MARK: - 统计容器

struct Counter {
    var correct = 0
    var total = 0
    mutating func add(_ ok: Bool) {
        total += 1
        if ok { correct += 1 }
    }
    var accuracy: Double { total == 0 ? 0 : Double(correct) / Double(total) }
}

var fieldStats: [String: Counter] = [:]
var groupFieldStats: [String: [String: Counter]] = [:]
var groupCards: [String: [String]] = [:]

func record(field: String, ok: Bool, groups: [String]) {
    fieldStats[field, default: Counter()].add(ok)
    for group in groups {
        groupFieldStats[group, default: [:]][field, default: Counter()].add(ok)
    }
}

// MARK: - 主流程

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
    print("usage: OCREval <sample_data_dir> [output.json]")
    exit(1)
}
let sampleRoot = URL(fileURLWithPath: arguments[1], isDirectory: true)
let manifestURL = sampleRoot.appendingPathComponent("ground_truth.json")
let outputURL: URL? = arguments.count >= 3 ? URL(fileURLWithPath: arguments[2]) : nil

let manifestData = try Data(contentsOf: manifestURL)
guard let manifest = try JSONSerialization.jsonObject(with: manifestData) as? [[String: Any]] else {
    throw EvalError.badManifest
}

var perCard: [[String: Any]] = []
var hallucinationCount = 0
let parser = FieldParser()

for entry in manifest {
    guard let id = entry["id"] as? String,
          let imageName = entry["image"] as? String,
          let groundTruth = entry["ground_truth"] as? [String: Any] else { continue }

    let groups = (entry["tags"] as? [String]) ?? []
    for group in groups { groupCards[group, default: []].append(id) }

    let imageURL = sampleRoot.appendingPathComponent("cards").appendingPathComponent(imageName)
    let blocks: [OCRTextBlock]
    do {
        blocks = try runOCR(on: imageURL)
    } catch {
        print("OCR failed for \(id): \(error)")
        continue
    }
    let rawText = blocks.map(\.text).joined(separator: "\n")
    let fields = parser.parse(blocks)

    var checks: [String: Bool] = [:]
    var detail: [String: [String: Any]] = [:]

    func checkText(_ key: String, actual: String?) {
        let expectedValues = expectedList(groundTruth[key])
        guard let expected = expectedValues.first else { return }
        let ok = matchesText(actual, expected: expected)
        checks[key] = ok
        detail[key] = ["expected": expected, "actual": actual ?? "", "ok": ok]
        record(field: key, ok: ok, groups: groups)
    }

    func checkMulti(_ key: String, actual: [String], groundTruthKey: String) {
        let expectedValues = expectedList(groundTruth[groundTruthKey])
        guard !expectedValues.isEmpty else { return }
        let missing = expectedValues.filter { expected in
            key == "email" ? !containsText(actual, expected: expected) : !containsNumber(actual, expected: expected)
        }
        let ok = missing.isEmpty
        checks[key] = ok
        detail[key] = [
            "expected": expectedValues.joined(separator: " | "),
            "actual": actual.joined(separator: " | "),
            "missing": missing.joined(separator: " | "),
            "ok": ok,
        ]
        record(field: key, ok: ok, groups: groups)
    }

    checkText("name", actual: fields.name)
    checkText("company", actual: fields.company)
    checkText("jobTitle", actual: fields.jobTitle)
    checkText("website", actual: fields.website)
    checkText("address", actual: fields.address)
    checkMulti("mobile", actual: fields.mobiles, groundTruthKey: "mobile")
    checkMulti("officePhone", actual: fields.phones, groundTruthKey: "officePhone")
    checkMulti("fax", actual: fields.faxes, groundTruthKey: "fax")
    checkMulti("email", actual: fields.emails, groundTruthKey: "email")

    // 虚构字段检测：ground truth 没有的字段，解析结果必须为空
    var hallucinations: [String] = []
    if groundTruth["website"] == nil, let website = fields.website, !website.isEmpty {
        hallucinations.append("website=\(website)")
    }
    if groundTruth["email"] == nil, !fields.emails.isEmpty {
        hallucinations.append("email=\(fields.emails.joined(separator: "|"))")
    }
    if groundTruth["mobile"] == nil, !fields.mobiles.isEmpty {
        hallucinations.append("mobile=\(fields.mobiles.joined(separator: "|"))")
    }
    hallucinationCount += hallucinations.count

    perCard.append([
        "id": id,
        "image": imageName,
        "tags": groups,
        "rawText": rawText,
        "fields": [
            "name": fields.name ?? "",
            "company": fields.company ?? "",
            "jobTitle": fields.jobTitle ?? "",
            "mobile": fields.mobiles,
            "phones": fields.phones,
            "faxes": fields.faxes,
            "emails": fields.emails,
            "website": fields.website ?? "",
            "address": fields.address ?? "",
        ],
        "checks": detail,
        "hallucinations": hallucinations,
    ])
}

// MARK: - 汇总输出

func accuracyTable(_ stats: [String: Counter]) -> String {
    var text = "| 字段 | 正确 / 总数 | 准确率 |\n| --- | --- | --- |\n"
    for (field, counter) in stats.sorted(by: { $0.key < $1.key }) {
        text += String(format: "| %@ | %d / %d | %.1f%% |\n",
                       field, counter.correct, counter.total, counter.accuracy * 100)
    }
    return text
}

var fieldAccuracy: [[String: Any]] = []
for (field, counter) in fieldStats.sorted(by: { $0.key < $1.key }) {
    fieldAccuracy.append([
        "field": field, "correct": counter.correct,
        "total": counter.total, "accuracy": counter.accuracy,
    ])
}

var markdown = "# OCR / 字段解析评测（Vision + FieldParser）\n\n"
markdown += "名片数量：\(perCard.count)\n\n"
markdown += "## 总体准确率\n\n" + accuracyTable(fieldStats)
markdown += "\n虚构字段数（ground truth 不存在但解析出来）：\(hallucinationCount)\n"

markdown += "\n## 分场景准确率\n\n"
for (group, stats) in groupFieldStats.sorted(by: { $0.key < $1.key }) {
    let cards = groupCards[group] ?? []
    markdown += "\n### \(group)（\(cards.count) 张）\n\n" + accuracyTable(stats)
}

markdown += "\n## 逐张明细\n\n| 名片 | 类型 | 通过 | 失败字段 |\n| --- | --- | --- | --- |\n"
for card in perCard {
    let id = card["id"] as? String ?? ""
    let tags = (card["tags"] as? [String] ?? []).joined(separator: "/")
    let checks = card["checks"] as? [String: [String: Any]] ?? [:]
    let failed = checks.filter { ($0.value["ok"] as? Bool) == false }.keys.sorted()
    let status = failed.isEmpty ? "✅" : "❌"
    markdown += "| \(id) | \(tags) | \(status) \(checks.count - failed.count)/\(checks.count) | \(failed.joined(separator: ", ")) |\n"
}

var summary: [String: Any] = [
    "cards": perCard.count,
    "fieldAccuracy": fieldAccuracy,
    "hallucinationCount": hallucinationCount,
    "generatedAt": ISO8601DateFormatter().string(from: Date()),
]
if let outputURL {
    summary["cases"] = perCard
    summary["groups"] = groupFieldStats.mapValues { stats in
        stats.mapValues { ["correct": $0.correct, "total": $0.total, "accuracy": $0.accuracy] }
    }
    let directory = outputURL.deletingLastPathComponent()
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let data = try JSONSerialization.data(withJSONObject: summary, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: outputURL)
    let markdownURL = outputURL.deletingPathExtension().appendingPathExtension("md")
    try markdown.write(to: markdownURL, atomically: true, encoding: .utf8)
}

print(markdown)
print("\nJSON: \(outputURL?.path ?? "(not written)")")
