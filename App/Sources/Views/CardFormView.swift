import SwiftUI
import CardCore

struct CardFormView: View {
    enum Mode {
        case create
        case edit

        var title: String {
            switch self {
            case .create: return "确认名片信息"
            case .edit: return "编辑名片"
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var draft: CardDraft
    @State private var showEmptyCardAlert = false
    @State private var showEmptyNameConfirm = false

    private let mode: Mode
    private let lowConfidenceHints: [String]
    private let onSave: (CardDraft) -> Void

    init(mode: Mode,
         initialDraft: CardDraft,
         lowConfidenceHints: [String] = [],
         onSave: @escaping (CardDraft) -> Void) {
        self.mode = mode
        self.lowConfidenceHints = lowConfidenceHints
        self.onSave = onSave
        _draft = State(initialValue: initialDraft)
    }

    var body: some View {
        Form {
            if !lowConfidenceHints.isEmpty {
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("部分文字清晰度较低，建议重点核对")
                                .font(.subheadline.weight(.medium))
                            Text(lowConfidenceHints.prefix(3).joined(separator: " · "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    .accessibilityIdentifier("form.lowConfidenceBanner")
                }
            }

            Section("基本信息") {
                TextField("姓名", text: $draft.name)
                TextField("公司", text: $draft.company)
                TextField("职位", text: $draft.jobTitle)
            }
            Section("电话（每行一个）") {
                TextField("手机", text: $draft.mobiles, axis: .vertical)
                TextField("办公电话", text: $draft.phones, axis: .vertical)
                TextField("传真", text: $draft.faxes, axis: .vertical)
            }
            Section("联系方式") {
                TextField("邮箱（每行一个）", text: $draft.emails, axis: .vertical)
                TextField("网站", text: $draft.website)
                TextField("地址", text: $draft.address, axis: .vertical)
            }
            Section("标签与备注") {
                TextField("标签（逗号分隔）", text: $draft.tags)
                TextField("备注", text: $draft.notes, axis: .vertical)
            }
        }
        // 表单较长：向下滚动时收起键盘，避免下方输入框被键盘挡住、点击落空
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") {
                    attemptSave()
                }
            }
        }
        .alert("无法保存空白名片", isPresented: $showEmptyCardAlert) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("请至少填写姓名、公司或一种联系方式。")
        }
        .alert("姓名为空", isPresented: $showEmptyNameConfirm) {
            Button("去填写", role: .cancel) {}
            Button("仍要保存") {
                onSave(draft)
                dismiss()
            }
        } message: {
            Text("未填写姓名，建议补充以便在列表与通讯录中识别。仍要继续保存吗？")
        }
    }

    private func attemptSave() {
        if draft.isEffectivelyEmpty {
            showEmptyCardAlert = true
        } else if !draft.hasName {
            showEmptyNameConfirm = true
        } else {
            onSave(draft)
            dismiss()
        }
    }
}
