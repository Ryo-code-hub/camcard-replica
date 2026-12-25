import AVFoundation
import XCTest
import UIKit
@testable import CamCardReplica

/// 固定失败的 OCR 替身，用来覆盖「无法识别」这条异常路径（T20）。
private struct FailingOCRService: OCRService {
    func recognize(image: UIImage) async throws -> OCRResult {
        throw OCRServiceError.noText
    }
}

@MainActor
final class ScanFlowFailureTests: XCTestCase {

    private func blankImage() -> UIImage {
        let size = CGSize(width: 600, height: 400)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            UIColor(white: 0.92, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    /// 识别不出文字时，流程必须进入 failed 并给出可读的错误文案，而不是空表单或崩溃。
    func testScanFlowEndsInFailedPhaseWhenOCRReturnsNoText() async throws {
        let services = ServiceContainer(ocrService: FailingOCRService())
        let model = ScanFlowModel(services: services)

        model.handleImage(blankImage())
        try await waitUntil("进入四角确认") { model.phase == .cropping }

        let card = try XCTUnwrap(model.detectedCard, "检测失败时也应该给出兜底四角")
        model.confirmCrop(card)

        try await waitUntil("进入失败状态") {
            if case .failed = model.phase { return true }
            return false
        }
        guard case .failed(let message) = model.phase else {
            return XCTFail("没有进入 failed 状态")
        }
        XCTAssertEqual(message, "没有识别到文字，请换一张更清晰的名片")
    }

    /// 失败之后点「重拍 / 重新导入」要能回到拍摄态，并且清空上一次的中间结果。
    func testRetakeResetsStateAfterFailure() async throws {
        let services = ServiceContainer(ocrService: FailingOCRService())
        let model = ScanFlowModel(services: services)

        model.handleImage(blankImage())
        try await waitUntil("进入四角确认") { model.phase == .cropping }
        let card = try XCTUnwrap(model.detectedCard)
        model.confirmCrop(card)
        try await waitUntil("进入失败状态") {
            if case .failed = model.phase { return true }
            return false
        }

        model.retake()

        XCTAssertEqual(model.phase, .capture)
        XCTAssertNil(model.capturedImage)
        XCTAssertNil(model.processedImage)
        XCTAssertNil(model.detectedCard)
        XCTAssertTrue(model.rawOCRText.isEmpty)
        XCTAssertTrue(model.fields.isEmpty)
    }

    /// 没有输入图片时「确认并识别」不应该崩，也不应该跳到 review。
    func testConfirmWithoutCapturedImageIsIgnored() async {
        let services = ServiceContainer(ocrService: FailingOCRService())
        let model = ScanFlowModel(services: services)

        model.confirmCrop(ScanFlowModel.defaultCorners())

        XCTAssertEqual(model.phase, .capture)
    }

    /// 相机权限状态机全分支单测（弥补无真机环境 T03 验证）。
    func testCameraPermissionStateResolution() {
        XCTAssertEqual(CameraPermissionState.resolve(cameraAvailable: false, status: .authorized), .unavailable)
        XCTAssertEqual(CameraPermissionState.resolve(cameraAvailable: false, status: .notDetermined), .unavailable)
        XCTAssertEqual(CameraPermissionState.resolve(cameraAvailable: true, status: .authorized), .authorized)
        XCTAssertEqual(CameraPermissionState.resolve(cameraAvailable: true, status: .notDetermined), .requestAuthorization)
        XCTAssertEqual(CameraPermissionState.resolve(cameraAvailable: true, status: .denied), .showDeniedAlert)
        XCTAssertEqual(CameraPermissionState.resolve(cameraAvailable: true, status: .restricted), .showDeniedAlert)
    }

    // MARK: - 辅助

    private func waitUntil(_ what: String,
                           timeout: TimeInterval = 15,
                           _ condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTFail("等待超时：\(what)")
    }
}
