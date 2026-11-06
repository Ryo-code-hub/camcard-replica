import Foundation
import CardCore

/// 服务容器：App 内共享的 OCR / 检测 / 校正 / 图片存储 / 解析器。
@MainActor
final class ServiceContainer {
    static let shared = ServiceContainer()

    let imageStore: ImageStore
    let ocrService: OCRService
    let detectionService: CardDetectionService
    let correctionService: ImageCorrectionService
    let parser: FieldParser
    let vcfExporter: VCFExporter

    /// 允许测试注入替身（例如固定失败的 OCR），生产路径全部用真实实现。
    init(imageStore: ImageStore = ImageStore(),
         ocrService: OCRService = VisionOCRService(),
         detectionService: CardDetectionService = CardDetectionService(),
         correctionService: ImageCorrectionService = ImageCorrectionService(),
         parser: FieldParser = FieldParser(),
         vcfExporter: VCFExporter = VCFExporter()) {
        self.imageStore = imageStore
        self.ocrService = ocrService
        self.detectionService = detectionService
        self.correctionService = correctionService
        self.parser = parser
        self.vcfExporter = vcfExporter
    }
}
