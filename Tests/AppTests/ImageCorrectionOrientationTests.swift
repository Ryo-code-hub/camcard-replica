import UIKit
import XCTest
import CardCore
@testable import CamCardReplica

final class ImageCorrectionOrientationTests: XCTestCase {
    private func loadCardImage() throws -> UIImage {
        let bundle = Bundle(for: ImageCorrectionOrientationTests.self)
        let url = try XCTUnwrap(
            bundle.url(forResource: "card_01_en", withExtension: "png")
                ?? bundle.url(forResource: "card_01_en", withExtension: "png", subdirectory: "cards"),
            "缺少测试图片 card_01_en.png"
        )
        let data = try Data(contentsOf: url)
        return try XCTUnwrap(UIImage(data: data))
    }

    func testAutoOrientRecoversRotatedCards() async throws {
        let base = try loadCardImage()
        let corrector = ImageCorrectionService()
        let ocr = VisionOCRService()
        let parser = FieldParser()

        for turns in [1, 2, 3] {
            let rotated = corrector.rotate(base, quarterTurnsClockwise: turns)
            let oriented = corrector.autoOrient(rotated)
            let result = try await ocr.recognize(image: oriented.image)
            let fields = parser.parse(result.blocks)
            XCTAssertEqual(
                fields.name,
                "David Chen",
                "旋转 \(turns * 90)° 的名片自动摆正后未识别出 David Chen（实际 applied=\(oriented.appliedQuarterTurns * 90)°，raw=\(result.rawText)）"
            )
        }
    }
}
