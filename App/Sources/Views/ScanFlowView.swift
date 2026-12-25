import SwiftUI
import PhotosUI
import UIKit
import AVFoundation

enum CameraPermissionState: Equatable {
    case unavailable
    case authorized
    case requestAuthorization
    case showDeniedAlert

    static func resolve(cameraAvailable: Bool, status: AVAuthorizationStatus) -> CameraPermissionState {
        guard cameraAvailable else { return .unavailable }
        switch status {
        case .authorized:
            return .authorized
        case .notDetermined:
            return .requestAuthorization
        case .denied, .restricted:
            return .showDeniedAlert
        @unknown default:
            return .showDeniedAlert
        }
    }
}

struct ScanFlowView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model = ScanFlowModel()
    @State private var selectedItem: PhotosPickerItem?
    @State private var showCameraPicker = false
    @State private var showPermissionAlert = false
    @State private var showPhotoPicker = false

    private var cameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(navigationTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    // 确认页（review）由 CardFormView 自带「取消」，
                    // 这里再加一个就会在导航栏并排出现两个「取消」。
                    if model.phase != .review {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("取消") { dismiss() }
                        }
                    }
                }
        }
        .onChange(of: selectedItem) { _, newItem in
            guard let newItem else { return }
            Task { @MainActor in
                defer { selectedItem = nil }
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    model.handleImage(image)
                }
            }
        }
        .photosPicker(
            isPresented: $showPhotoPicker,
            selection: $selectedItem,
            matching: .images
        )
        .fullScreenCover(isPresented: $showCameraPicker) {
            CameraPickerView(
                onImage: { image in
                    showCameraPicker = false
                    model.handleImage(image)
                },
                onCancel: {
                    showCameraPicker = false
                }
            )
            .ignoresSafeArea()
        }
        .alert("无法使用相机", isPresented: $showPermissionAlert) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("相机不可用或权限被拒绝。请改用「相册导入」；真机上可重新授权后再拍摄。")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .capture:
            captureView
        case .detecting:
            processingView("检测名片区域…")
        case .cropping:
            CropEditorView(model: model)
        case .processing(let message):
            processingView(message)
        case .review:
            reviewView
        case .failed(let message):
            failureView(message)
        }
    }

    // MARK: - Capture

    private var captureView: some View {
        VStack(spacing: 22) {
            VStack(spacing: 8) {
                Image(systemName: "person.text.rectangle")
                    .font(.system(size: 46))
                    .foregroundStyle(.secondary)
                Text("添加一张名片")
                    .font(.title3.bold())
                Text("拍一张名片的照片，或从相册里选一张已经拍好的")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 36)
            .padding(.horizontal, 24)

            VStack(spacing: 12) {
                optionRow(
                    title: "现场拍摄",
                    subtitle: cameraAvailable ? "打开相机拍摄一张名片" : "当前设备没有可用相机",
                    systemImage: "camera.fill",
                    enabled: cameraAvailable
                ) {
                    requestCamera()
                }

                optionRow(
                    title: "相册导入",
                    subtitle: "从「照片」中选择名片图片",
                    systemImage: "photo.on.rectangle",
                    enabled: true
                ) {
                    // 先清空上次的选择：重拍后再次导入同一张照片时，
                    // PhotosPickerItem 不会变化，onChange 就不会触发。
                    selectedItem = nil
                    showPhotoPicker = true
                }
            }
            .padding(.horizontal, 20)

            Spacer()
        }
    }

    private func optionRow(title: String,
                           subtitle: String,
                           systemImage: String,
                           enabled: Bool,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .frame(width: 34)
                    .foregroundStyle(enabled ? Color.accentColor : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if enabled {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(title)
    }

    private func requestCamera() {
        switch CameraPermissionState.resolve(
            cameraAvailable: cameraAvailable,
            status: AVCaptureDevice.authorizationStatus(for: .video)
        ) {
        case .authorized:
            showCameraPicker = true
        case .requestAuthorization:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        showCameraPicker = true
                    } else {
                        showPermissionAlert = true
                    }
                }
            }
        case .unavailable, .showDeniedAlert:
            showPermissionAlert = true
        }
    }

    // MARK: - Processing / Review / Failure

    private func processingView(_ message: String) -> some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text(message)
                .font(.headline)
            Text("首次识别可能需要几秒")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var reviewView: some View {
        CardFormView(
            mode: .create,
            initialDraft: CardDraft(fields: model.fields),
            lowConfidenceHints: model.lowConfidenceTexts
        ) { draft in
            if let card = model.makeCard(draft: draft) {
                store.add(card)
            }
        }
    }

    private func failureView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 44))
                .foregroundStyle(.orange)
            Text(message)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button("重拍 / 重新导入") {
                model.retake()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var navigationTitle: String {
        switch model.phase {
        case .capture: return "扫描名片"
        case .detecting: return "检测名片区域"
        case .cropping: return "调整名片区域"
        case .processing: return "识别中"
        case .review: return "确认信息"
        case .failed: return "识别失败"
        }
    }
}

// MARK: - System camera

struct CameraPickerView: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: CameraPickerView

        init(parent: CameraPickerView) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImage(image)
            } else {
                parent.onCancel()
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onCancel()
        }
    }
}
