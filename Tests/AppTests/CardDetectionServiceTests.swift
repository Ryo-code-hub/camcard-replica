import XCTest
import UIKit
@testable import CamCardReplica

/// T06：名片区域检测 + 透视校正。
/// 之前测试集全是「满幅平铺」的名片图，没有背景边缘可检测，
/// Vision 一直走兜底分支——这条主路径等于从没被验证过。
/// 这里改用 sample_data 里带桌面背景/倾斜的拍摄图来验证。
final class CardDetectionServiceTests: XCTestCase {

    private func loadImage(_ name: String) throws -> UIImage {
        let bundle = Bundle(for: type(of: self))
        guard let url = bundle.url(forResource: name, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path) else {
            throw XCTSkip("测试图片 \(name).png 没有打包进测试 bundle")
        }
        return image
    }

    func testDetectsCardTiltedOnLightBackground() async throws {
        let image = try loadImage("card_11_tilted")
        let detected = try await CardDetectionService().detect(in: image)

        XCTAssertGreaterThan(detected.confidence, 0, "没有给出置信度")
        // 归一化坐标必须落在 [0,1] 内，且四角不能退化成一个点
        for point in [detected.topLeft, detected.topRight, detected.bottomRight, detected.bottomLeft] {
            XCTAssertTrue((0...1).contains(point.x), "x 超出归一化范围：\(point.x)")
            XCTAssertTrue((0...1).contains(point.y), "y 超出归一化范围：\(point.y)")
        }
        let width = abs(detected.topRight.x - detected.topLeft.x)
        let height = abs(detected.bottomLeft.y - detected.topLeft.y)
        XCTAssertGreaterThan(width, 0.2, "检测到的名片宽度过小")
        XCTAssertGreaterThan(height, 0.1, "检测到的名片高度过小")
    }

    func testDetectsCardOnComplexDeskBackground() async throws {
        let image = try loadImage("card_17_complex_desk")
        let detected = try await CardDetectionService().detect(in: image)
        XCTAssertGreaterThan(detected.confidence, 0)
    }

    func testPerspectiveCorrectionProducesCroppedCard() async throws {
        let image = try loadImage("card_11_tilted")
        let detected = try await CardDetectionService().detect(in: image)

        let corrected = ImageCorrectionService().correct(image, card: detected)
        let unwrapped = try XCTUnwrap(corrected, "透视校正没有输出图片")

        // 校正结果应该接近名片比例（约 1.7:1），而不是原图的 4:3
        let aspect = unwrapped.size.width / max(1, unwrapped.size.height)
        XCTAssertEqual(aspect, 1.76, accuracy: 0.35, "校正后宽高比异常：\(aspect)")
    }

    func testFallbackCropStillReturnsImage() {
        let size = CGSize(width: 400, height: 300)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }

        let cropped = ImageCorrectionService().fallbackCrop(image)
        XCTAssertEqual(cropped.size, CGSize(width: 376, height: 282))
    }
}
