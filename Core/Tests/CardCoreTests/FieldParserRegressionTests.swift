import XCTest
import CardCore

/// 30 张测试集评测中暴露出来的字段解析回归问题。
/// 每个用例对应一次真实失败，防止以后再退回去。
final class FieldParserRegressionTests: XCTestCase {
    private let parser = FieldParser()

    private func block(_ text: String, y: Double) -> OCRTextBlock {
        OCRTextBlock(text: text, confidence: 0.9,
                     boundingBox: NormalizedRect(x: 0.1, y: y, width: 0.8, height: 0.06))
    }

    private func blocks(_ entries: [(String, Double)]) -> [OCRTextBlock] {
        entries.map { block($0.0, y: $0.1) }
    }

    /// "Maya Patel" 曾因为 "Patel" 含 "tel" 被判成电话标签行，姓名丢失。
    func testNameContainingLabelSubstringIsKept() {
        let result = parser.parse(blocks([
            ("Maya Patel", 0.86),
            ("Lumen Robotics", 0.62),
            ("Mobile: 13500135001", 0.40)
        ]))

        XCTAssertEqual(result.name, "Maya Patel")
        XCTAssertEqual(result.company, "Lumen Robotics")
    }

    /// 电话标签行仍然要排除，不能因为放宽上面那条而把 "Tel: ..." 当姓名。
    func testLabelLineIsStillNotAName() {
        let result = parser.parse(blocks([
            ("Tel: 021-12345678", 0.80),
            ("Alice Wang", 0.60)
        ]))

        XCTAssertEqual(result.name, "Alice Wang")
        XCTAssertEqual(result.phones, ["021-12345678"])
    }

    /// 公司名含「室」曾被地址规则提前消费，导致 company 永远为空。
    func testCompanyNameWithRoomKeywordIsNotTakenAsAddress() {
        let result = parser.parse(blocks([
            ("赵敏", 0.86),
            ("设计总监", 0.72),
            ("比目鱼设计工作室", 0.58),
            ("Mobile: 13700137002", 0.40)
        ]))

        XCTAssertEqual(result.name, "赵敏")
        XCTAssertEqual(result.jobTitle, "设计总监")
        XCTAssertEqual(result.company, "比目鱼设计工作室")
        XCTAssertNil(result.address)
    }

    /// 公司名里带城市名，不能被当成地址。
    func testCompanyNameWithCityNameIsNotTakenAsAddress() {
        let result = parser.parse(blocks([
            ("王思远", 0.86),
            ("中国国际商业银行 上海分行", 0.60),
            ("Tel: 021-58889999", 0.40)
        ]))

        XCTAssertEqual(result.company, "中国国际商业银行 上海分行")
        XCTAssertNil(result.address)
    }

    /// 四字中文职称（"副总经理"）曾被当成姓名候选整行跳过。
    func testFourCharacterChineseJobTitleIsRecognised() {
        let result = parser.parse(blocks([
            ("陈国华", 0.86),
            ("副总经理", 0.72),
            ("远洋贸易集团有限公司", 0.58)
        ]))

        XCTAssertEqual(result.name, "陈国华")
        XCTAssertEqual(result.jobTitle, "副总经理")
        XCTAssertEqual(result.company, "远洋贸易集团有限公司")
    }

    /// "创始人" 原本不在职称词表里。
    func testFounderTitleIsRecognised() {
        let result = parser.parse(blocks([
            ("郑凯", 0.86),
            ("创始人", 0.72),
            ("橙色星球文化传媒", 0.58)
        ]))

        XCTAssertEqual(result.jobTitle, "创始人")
        XCTAssertEqual(result.company, "橙色星球文化传媒")
    }

    /// 海外公司后缀（SRL / GmbH / PLC）和行业词（Software / Media / Analytics）。
    func testForeignCompanySuffixesAreRecognised() {
        let cases: [(String, String)] = [
            ("Milano Trading SRL", "Milano Trading SRL"),
            ("Seoul Analytics", "Seoul Analytics"),
            ("Northwind Software", "Northwind Software"),
            ("BrightWave Media", "BrightWave Media"),
            ("Fischer Advisory", "Fischer Advisory"),
            ("Global Freight Co.", "Global Freight Co."),
        ]
        for (line, expected) in cases {
            let result = parser.parse(blocks([("Alice Wang", 0.86), (line, 0.60)]))
            XCTAssertEqual(result.company, expected, "公司名识别失败：\(line)")
        }
    }

    /// 顶层域 media 曾被截断成 me。
    func testLongTopLevelDomainIsNotTruncated() {
        let result = parser.parse(blocks([
            ("郑凯", 0.86),
            ("Website: orangestar.media", 0.60)
        ]))

        XCTAssertEqual(result.website, "orangestar.media")
    }

    /// 多邮箱名片要全部收进 emails。
    func testMultipleEmailsOnSeparateLines() {
        let result = parser.parse(blocks([
            ("Grace Hopper", 0.86),
            ("Email: grace@navalsystems.com", 0.60),
            ("Email: g.hopper@navy.mil", 0.48)
        ]))

        XCTAssertEqual(Set(result.emails),
                       Set(["grace@navalsystems.com", "g.hopper@navy.mil"]))
    }

    /// 多个办公电话要保持同属 phones，且不能混进 mobile。
    func testTwoOfficePhonesStayAsOfficePhones() {
        let result = parser.parse(blocks([
            ("Michael Brown", 0.86),
            ("Tel: 021-12340001", 0.68),
            ("Tel: 021-12340002", 0.56),
            ("Mobile: 13900139022", 0.44)
        ]))

        XCTAssertEqual(result.phones, ["021-12340001", "021-12340002"])
        XCTAssertEqual(result.mobiles, ["13900139022"])
    }

    /// card_13_dark_bg: OCR 把 Technologies 的 i 误读为 l（Technologles）。
    func testCompanyWithOCRConfusedTechnologiesStemIsRecognised() {
        let result = parser.parse(blocks([
            ("Kevin Zhang", 0.88),
            ("Technical Director", 0.72),
            ("Skyline Technologles", 0.58),
            ("Mobile: 13611112233", 0.42),
            ("Email: kevin.zhang@skyline.com", 0.28)
        ]))

        XCTAssertEqual(result.name, "Kevin Zhang")
        XCTAssertEqual(result.company, "Skyline Technologles")
        XCTAssertEqual(result.jobTitle, "Technical Director")
    }
}
