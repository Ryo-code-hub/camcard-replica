import SwiftUI
import ContactsUI
import UIKit
import CardCore

/// 导出前逐字段核对页（对应同伴审核 F1 / T19）：
/// 解决原先直接弹 share sheet 空白且无法核对系统通讯录字段映射的问题。
struct ExportPreviewSheet: View {
    let payload: VCFExportPayload

    @Environment(\.dismiss) private var dismiss
    @State private var activeSharePayload: VCFExportPayload?
    @State private var showSystemContactSheet = false
    @State private var copiedFeedback = false

    private var nameSplit: (family: String, given: String) {
        VCFService.splitName(payload.card.name)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("将导出的字段核对") {
                    fieldRow("显示名 (FN)", payload.card.displayName)
                    if !payload.card.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        fieldRow("姓 / 名 (N)", "姓：\(nameSplit.family.isEmpty ? "—" : nameSplit.family) · 名：\(nameSplit.given.isEmpty ? "—" : nameSplit.given)")
                    }
                    fieldRow("公司 (ORG)", payload.card.company)
                    fieldRow("职位 (TITLE)", payload.card.jobTitle)
                    ForEach(payload.card.mobiles, id: \.self) { fieldRow("手机 (CELL)", $0) }
                    ForEach(payload.card.phones, id: \.self) { fieldRow("办公电话 (WORK)", $0) }
                    ForEach(payload.card.faxes, id: \.self) { fieldRow("传真 (FAX)", $0) }
                    ForEach(payload.card.emails, id: \.self) { fieldRow("邮箱 (EMAIL)", $0) }
                    fieldRow("网址 (URL)", payload.card.website)
                    fieldRow("地址 (ADR)", payload.card.address)
                    if !payload.card.tags.isEmpty {
                        fieldRow("标签 (CATEGORIES)", payload.card.tags.joined(separator: ", "))
                    }
                    fieldRow("备注 (NOTE)", payload.card.notes)
                }

                Section {
                    Button {
                        activeSharePayload = payload
                    } label: {
                        Label("分享 / 存储 VCF 文件", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("export.shareVCF")

                    Button {
                        showSystemContactSheet = true
                    } label: {
                        Label("在系统通讯录中核对 / 保存", systemImage: "person.crop.circle.badge.plus")
                    }
                    .accessibilityIdentifier("export.saveContact")

                    Button {
                        UIPasteboard.general.string = payload.vcfContent
                        copiedFeedback = true
                    } label: {
                        Label(copiedFeedback ? "已复制 vCard 内容" : "复制 vCard 文本",
                              systemImage: copiedFeedback ? "checkmark.circle.fill" : "doc.on.doc")
                            .foregroundStyle(copiedFeedback ? Color.green : Color.accentColor)
                    }
                    .accessibilityIdentifier("export.copyVCF")
                } footer: {
                    Text("文件名：\(payload.fileURL.lastPathComponent)")
                }

                Section("vCard 3.0 原文") {
                    DisclosureGroup("展开查看原文") {
                        Text(payload.vcfContent)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("导出名片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            // 使用 .sheet(item:) 绑定不可变 payload，彻底消除 .sheet(isPresented:) 捕获空数组导致分享面板空白的问题。
            .sheet(item: $activeSharePayload) { item in
                ActivityView(items: [VCFActivityItemSource(payload: item)])
            }
            .sheet(isPresented: $showSystemContactSheet) {
                UnknownContactPreviewView(contact: payload.contact) {
                    showSystemContactSheet = false
                }
            }
        }
    }

    @ViewBuilder
    private func fieldRow(_ label: String, _ value: String) -> some View {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(trimmed)
            }
        }
    }
}

struct UnknownContactPreviewView: UIViewControllerRepresentable {
    let contact: CNMutableContact
    let onDismiss: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onDismiss: onDismiss)
    }

    func makeUIViewController(context: Context) -> UINavigationController {
        let controller = CNContactViewController(forUnknownContact: contact)
        controller.contactStore = CNContactStore()
        controller.allowsEditing = true
        controller.allowsActions = true
        controller.navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "关闭",
            style: .plain,
            target: context.coordinator,
            action: #selector(Coordinator.close)
        )
        return UINavigationController(rootViewController: controller)
    }

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {}

    final class Coordinator: NSObject {
        private let onDismiss: () -> Void

        init(onDismiss: @escaping () -> Void) {
            self.onDismiss = onDismiss
        }

        @objc func close() {
            onDismiss()
        }
    }
}
