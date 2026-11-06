import Foundation
import SwiftUI
import CardCore

/// 预览与演示用的示例名片。
///
/// 刻意不写进用户的存储：作业 T01 要求“首次启动必须是空名片夹”，
/// 所以这份数据只服务于 SwiftUI Preview 和手工演示，不参与首启播种。
enum MockData {
    static let davidChen = BusinessCard(
        name: "David Chen",
        company: "ABC University",
        jobTitle: "Professor",
        mobiles: ["+86 138 0013 8000"],
        emails: ["david@abc.edu"],
        website: "www.abc.edu",
        tags: ["Professor"],
        rawOCRText: "Dr. David Chen\nProfessor\nSchool of Computer Science\nABC University\nMobile: +86 138 0013 8000\nEmail: david@abc.edu\nWebsite: www.abc.edu"
    )

    static let zhuHongming = BusinessCard(
        name: "朱宏明",
        company: "同济大学",
        jobTitle: "教授",
        mobiles: ["13800138000"],
        emails: ["zhu@tongji.edu.cn"],
        address: "上海市杨浦区四平路1239号",
        tags: ["Professor", "Conference"],
        rawOCRText: "朱宏明\n教授\n同济大学\n手机：13800138000\n邮箱：zhu@tongji.edu.cn\n地址：上海市杨浦区四平路1239号"
    )

    static let jordanLee = BusinessCard(
        name: "Jordan Lee",
        company: "Lee Consulting",
        jobTitle: "Director",
        mobiles: ["13900139000"],
        phones: ["021-12345678"],
        faxes: ["021-87654321"],
        emails: ["jordan@leeconsulting.com"],
        tags: ["Customer"],
        notes: "2026 Mobile Computing Conference",
        rawOCRText: "Jordan Lee\nDirector\nLee Consulting\nTel: 021-12345678\nMobile: 13900139000\nFax: 021-87654321\nEmail: jordan@leeconsulting.com"
    )

    static var cards: [BusinessCard] {
        [davidChen, zhuHongming, jordanLee]
    }

    /// 字段确认页的预填样例（对应作业 7.5 的示例名片）。
    static var parsedFields: ParsedFields {
        ParsedFields(
            name: davidChen.name,
            company: davidChen.company,
            jobTitle: davidChen.jobTitle,
            mobiles: davidChen.mobiles,
            emails: davidChen.emails,
            website: davidChen.website
        )
    }
}

#if DEBUG
#Preview("名片夹（示例数据）") {
    let repository = try! BusinessCardRepository(store: InMemoryCardStore(cards: MockData.cards))
    return NavigationStack {
        CardListView()
    }
    .environmentObject(AppStore(repository: repository, imageStore: ImageStore()))
}

#Preview("字段确认表单") {
    NavigationStack {
        CardFormView(mode: .create, initialDraft: CardDraft(fields: MockData.parsedFields)) { _ in }
    }
}
#endif
