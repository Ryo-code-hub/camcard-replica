import SwiftUI
import UIKit
import CardCore

struct CardListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showScanner = false
    @State private var showTagManager = false
    /// 左滑删除先进入待确认状态：用户确认后才真正落库删除
    @State private var pendingDeletion: [BusinessCard] = []
    @State private var showDeleteConfirm = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                if store.cards.isEmpty {
                    emptyState
                } else {
                    cardList
                }
            }
            if let tag = store.selectedTag {
                tagBar(tag)
            }
        }
        .navigationTitle("名片夹")
        .searchable(text: $store.searchText, prompt: "搜索姓名 / 公司 / 电话 / 邮箱")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showTagManager = true
                } label: {
                    Image(systemName: "tag")
                }
                .disabled(store.tags.isEmpty)
                .accessibilityLabel("标签")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showScanner = true
                } label: {
                    Image(systemName: "camera.viewfinder")
                }
                .accessibilityLabel("扫描名片")
            }
        }
        .navigationDestination(for: BusinessCard.self) { card in
            CardDetailView(cardID: card.id)
        }
        .sheet(isPresented: $showTagManager) {
            TagManagerView()
                .environmentObject(store)
        }
        .fullScreenCover(isPresented: $showScanner) {
            ScanFlowView()
                .environmentObject(store)
        }
        .alert("出错了", isPresented: errorBinding) {
            Button("好的", role: .cancel) {}
        } message: {
            Text(store.lastErrorMessage ?? "")
        }
        // 居中弹窗：两个按钮分别是「取消」和「删除」，降低误删风险
        .alert(deleteTitle, isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {
                pendingDeletion = []
            }
            Button("删除", role: .destructive) {
                deletePendingCards()
            }
        } message: {
            Text(deleteMessage)
        }
    }

    private var cardList: some View {
        List {
            if store.filteredCards.isEmpty {
                ContentUnavailableView(
                    "没有匹配的名片",
                    systemImage: "magnifyingglass",
                    description: Text("换个关键词或标签试试")
                )
            } else {
                ForEach(store.filteredCards) { card in
                    NavigationLink(value: card) {
                        CardRow(card: card)
                    }
                }
                .onDelete(perform: deleteCards)
            }
        }
        .listStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.text.rectangle")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("还没有名片")
                .font(.title3.bold())
            Text("拍摄或导入一张名片，开始建立你的名片夹")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                showScanner = true
            } label: {
                Label("扫描第一张名片", systemImage: "camera.viewfinder")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func tagBar(_ tag: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "tag.fill")
            Text(tag)
            Spacer()
            Button {
                store.selectedTag = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
        }
        .font(.footnote)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.thinMaterial, in: Capsule())
        .padding(.bottom, 12)
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { store.lastErrorMessage != nil },
            set: { newValue in
                if !newValue { store.clearError() }
            }
        )
    }

    /// 左滑「删除」只记录待删名片并弹确认框，不在滑动回调里直接删除。
    private func deleteCards(at offsets: IndexSet) {
        let cards = store.filteredCards
        let selected = offsets.compactMap { index in
            cards.indices.contains(index) ? cards[index] : nil
        }
        guard !selected.isEmpty else { return }
        pendingDeletion = selected
        showDeleteConfirm = true
    }

    private func deletePendingCards() {
        let cards = pendingDeletion
        pendingDeletion = []
        for card in cards {
            store.delete(card)
        }
    }

    private var deleteTitle: String {
        pendingDeletion.count > 1
            ? "确定删除这 \(pendingDeletion.count) 张名片吗？"
            : "确定删除这张名片吗？"
    }

    private var deleteMessage: String {
        if pendingDeletion.count == 1, let card = pendingDeletion.first {
            return "「\(card.displayName)」及其名片图片将从本机删除，删除后无法恢复。"
        }
        return "删除后无法恢复，关联的名片图片与字段会一起移除。"
    }
}

struct CardRow: View {
    @EnvironmentObject private var store: AppStore
    let card: BusinessCard

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
            VStack(alignment: .leading, spacing: 4) {
                Text(card.displayName)
                    .font(.headline)
                if !card.subtitle.isEmpty {
                    Text(card.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let phone = card.primaryPhone {
                    Text(phone)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let image = store.image(for: card, processed: true) ?? store.image(for: card, processed: false) {
            Image(uiImage: image)
                .resizable()
                // 名片宽高比约 1.76，缩略框是 1.6：用 fill 会把左右文字裁掉，
                // 所以这里用 fit，并补一层底色和描边，避免白底名片糊进列表背景。
                .scaledToFit()
                .frame(width: 64, height: 40)
                .background(Color.secondary.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.5)
                )
        } else {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.secondary.opacity(0.15))
                .frame(width: 64, height: 40)
                .overlay(Image(systemName: "person.crop.rectangle").foregroundStyle(.secondary))
        }
    }
}
