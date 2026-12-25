import XCTest
import CoreGraphics

/// 端到端 UI 冒烟测试：真实驱动模拟器里的 App（扫描 → 确认 → 保存 → 详情 → 编辑 → 标签 → 搜索 → 导出 → 删除）。
/// 每个用例自带前置状态，互不依赖。
final class CamCardReplicaUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.navigationBars["名片夹"].waitForExistence(timeout: 20), "首屏没有出现")
    }

    override func tearDownWithError() throws {
        app = nil
    }

    // MARK: - 用例

    func testA_ScanFlowAddsCard() throws {
        clearAllCards()
        XCTAssertTrue(app.staticTexts["还没有名片"].waitForExistence(timeout: 5))
        snip("01-空状态")

        app.buttons["扫描名片"].tap()
        XCTAssertTrue(app.navigationBars["扫描名片"].waitForExistence(timeout: 10))
        snip("02-扫描入口")

        importCardFromLibrary()

        let confirm = app.buttons["确认并识别"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 60), "没有进入四角确认页（检测阶段卡住）")
        snip("03-四角确认")

        confirm.tap()

        let nameField = app.textFields["姓名"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 180), "OCR/解析后没有进入确认表单")
        snip("04-识别结果确认")

        XCTAssertEqual(nameField.value as? String, "David Chen", "姓名解析错误")
        XCTAssertEqual(app.textFields["公司"].value as? String, "ABC University", "公司解析错误")
        XCTAssertEqual(app.textFields["职位"].value as? String, "Professor", "职位解析错误")

        app.buttons["保存"].tap()

        XCTAssertTrue(app.staticTexts["David Chen"].waitForExistence(timeout: 20), "保存后列表没有新名片")
        snip("05-列表")
    }

    func testB_DetailEditTagAndSearch() throws {
        ensureCardExists()

        app.staticTexts["David Chen"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["名片详情"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["david@abc.edu"].waitForExistence(timeout: 5), "详情缺少邮箱")
        XCTAssertTrue(app.staticTexts["+86 138 0013 8000"].exists, "详情缺少手机号")
        snip("06-名片详情")

        // 第十节：详情页要能查看原始名片（校正图 / 原图切换）
        XCTAssertTrue(app.buttons["原图"].waitForExistence(timeout: 5), "详情页缺少原图/校正图切换")
        app.buttons["原图"].tap()
        XCTAssertTrue(app.images["原始名片"].waitForExistence(timeout: 5), "切到原图后没有显示原始名片")
        snip("06b-查看原始名片")
        app.buttons["校正图"].tap()
        XCTAssertTrue(app.images["校正后名片"].waitForExistence(timeout: 5), "切回校正图失败")

        XCTAssertTrue(scrollTo(app.buttons["编辑名片"]), "详情页找不到「编辑名片」按钮")
        app.buttons["编辑名片"].tap()
        XCTAssertTrue(app.navigationBars["编辑名片"].waitForExistence(timeout: 10))

        let tagField = app.textFields["标签（逗号分隔）"]
        XCTAssertTrue(tagField.waitForExistence(timeout: 5))
        tagField.tap()
        tagField.typeText("vip,client")

        // 先滚动一下让表单收起键盘：否则「备注」在小屏上会被键盘压住，
        // 点击无法把焦点从标签框转过去，typeText 会报 "keyboard focus"。
        app.swipeUp()
        pause(0.6)

        let notesField = formField("备注")
        XCTAssertTrue(scrollAboveKeyboard(notesField), "编辑表单里找不到「备注」输入框，或它被软键盘遮住")
        // 多行 TextField 在无障碍树里带一条「水平滚动条」覆盖层，点在正中会被它吃掉，
        // 改点输入框上部，确保焦点落到输入框本身。
        notesField.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        pause(0.4)
        notesField.typeText("note from uitest")
        snip("07-编辑名片")

        app.buttons["保存"].tap()
        XCTAssertTrue(app.navigationBars["名片详情"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["vip"].waitForExistence(timeout: 5), "标签没有保存")
        XCTAssertTrue(app.staticTexts["note from uitest"].exists, "备注没有保存")
        snip("08-标签与备注")

        app.navigationBars["名片详情"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["名片夹"].waitForExistence(timeout: 10))

        // 标签筛选
        app.buttons["标签"].tap()
        XCTAssertTrue(app.navigationBars["标签"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["vip"].waitForExistence(timeout: 5), "标签管理页没有该标签")
        snip("09-标签管理")
        app.staticTexts["vip"].tap()

        XCTAssertTrue(app.navigationBars["名片夹"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.cells.count, 1, "标签筛选结果数量不对")
        snip("10-标签筛选")

        // 搜索
        app.searchFields.firstMatch.tap()
        app.searchFields.firstMatch.typeText("David")
        XCTAssertEqual(app.cells.count, 1, "搜索命中数不对")
        snip("11-搜索命中")

        app.searchFields.firstMatch.buttons.firstMatch.tap()   // 清除
        app.searchFields.firstMatch.tap()
        app.searchFields.firstMatch.typeText("zzzz")
        XCTAssertTrue(app.staticTexts["没有匹配的名片"].waitForExistence(timeout: 5), "无结果占位没有出现")
        snip("12-搜索无结果")
        dismissSearchBar()
    }

    func testC_ExportVCFShareSheet() throws {
        ensureCardExists()
        app.staticTexts["David Chen"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["名片详情"].waitForExistence(timeout: 10))

        XCTAssertTrue(scrollTo(app.buttons["导出为 VCF 名片"]), "详情页找不到「导出为 VCF 名片」按钮")
        app.buttons["导出为 VCF 名片"].tap()

        // 1. 导出前先展示逐字段核对页（F1 / T19）
        XCTAssertTrue(app.navigationBars["导出名片"].waitForExistence(timeout: 10), "没有弹出导出核对页")
        XCTAssertTrue(app.staticTexts["David Chen"].waitForExistence(timeout: 5), "导出核对页缺少姓名")
        XCTAssertTrue(app.staticTexts["ABC University"].exists, "导出核对页缺少公司")
        XCTAssertTrue(app.staticTexts["david@abc.edu"].exists, "导出核对页缺少邮箱")
        snip("13a-导出字段核对")

        // 2. 点击「分享 / 存储 VCF 文件」→ 验证系统分享面板出现且包含真实操作项（不再空白）
        let shareButton = app.buttons["export.shareVCF"]
        XCTAssertTrue(shareButton.waitForExistence(timeout: 5))
        shareButton.tap()

        let shareSheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(shareSheet.waitForExistence(timeout: 10), "没有弹出系统分享面板")
        sleep(3)
        let hasAction = app.buttons["拷贝"].exists
            || app.buttons["Copy"].exists
            || app.cells.matching(NSPredicate(format: "label CONTAINS[c] 'Copy' OR label CONTAINS '拷贝' OR label CONTAINS '文件' OR label CONTAINS[c] 'Files' OR label CONTAINS '打印' OR label CONTAINS[c] 'Print'")).count > 0
            || shareSheet.cells.count > 0
        XCTAssertTrue(hasAction, "系统分享面板为空，没有任何可用分享操作")
        snip("13-VCF分享面板")

        if shareSheet.exists { shareSheet.swipeDown() } else { app.swipeDown() }
        sleep(1)

        // 3. 测试复制 vCard 文本反馈
        let copyButton = app.buttons["export.copyVCF"]
        if copyButton.waitForExistence(timeout: 5) && copyButton.isHittable {
            copyButton.tap()
            XCTAssertTrue(app.staticTexts["已复制 vCard 内容"].waitForExistence(timeout: 5))
        }
        if app.buttons["关闭"].exists {
            app.buttons["关闭"].tap()
        }
    }

    func testD_DeleteCard() throws {
        ensureCardExists()

        // 1. 左滑 → 删除：必须先弹确认框，不能直接删
        app.cells.element(boundBy: 0).swipeLeft()
        app.buttons["删除"].tap()
        let dialog = deleteConfirmationAlert()
        XCTAssertTrue(dialog.waitForExistence(timeout: 5), "左滑删除没有弹出确认框")
        snip("14a-删除确认框")

        // 2. 取消：名片应保留
        dialog.buttons["取消"].tap()
        XCTAssertTrue(app.staticTexts["David Chen"].waitForExistence(timeout: 5), "取消删除后名片不应消失")

        // 3. 再左滑 → 删除 → 确认：名片消失并回到空态
        // 取消后行会恢复原状，这里不要再 swipeRight，否则会被识别成点击并进入详情
        sleep(1)
        app.cells.element(boundBy: 0).swipeLeft()
        app.buttons["删除"].tap()
        let confirmDialog = deleteConfirmationAlert()
        XCTAssertTrue(confirmDialog.waitForExistence(timeout: 5), "第二次删除没有弹出确认框")
        confirmDialog.buttons["删除"].tap()
        XCTAssertTrue(app.staticTexts["还没有名片"].waitForExistence(timeout: 10), "确认删除后没有回到空状态")
        snip("14-删除后空状态")
    }

    func testE_PhotoLibraryImport() throws {
        clearAllCards()
        XCTAssertTrue(app.staticTexts["还没有名片"].waitForExistence(timeout: 5))

        app.buttons["扫描名片"].tap()
        XCTAssertTrue(app.navigationBars["扫描名片"].waitForExistence(timeout: 10))
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "相册导入")).firstMatch.tap()

        // PHPicker 是跨进程界面，XCUITest 读不到它的元素，这里按屏幕坐标点第一张照片。
        sleep(4)
        snip("15-照片选择器")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.166, dy: 0.496)).tap()

        let confirm = app.buttons["确认并识别"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 60), "相册导入后没有进入四角确认页")
        confirm.tap()

        let nameField = app.textFields["姓名"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 180), "相册导入后没有进入确认表单")
        snip("16-相册导入识别结果")
        app.buttons["保存"].tap()
        XCTAssertTrue(app.cells.count >= 1, "相册导入保存失败")
    }

    // MARK: - 演示走查 + UI 快照

    /// 完整走查：既作为演示视频的脚本，也产出 UI Golden Test 的 5 张快照基线。
    /// 只截「内容稳定」的页面（空态/拍摄/四角/确认表单/列表），
    /// 详情页有 createdAt 时间戳、编辑页有键盘，不纳入快照比对。
    func testH_DemoWalkthrough() throws {
        clearAllCards()
        XCTAssertTrue(app.navigationBars["名片夹"].waitForExistence(timeout: 20))
        pause(2.0)
        snip("golden-01-empty")

        app.buttons["扫描名片"].tap()
        XCTAssertTrue(app.navigationBars["扫描名片"].waitForExistence(timeout: 10))
        pause(2.0)
        snip("golden-02-scanner")

        importCardFromLibrary()
        XCTAssertTrue(app.buttons["确认并识别"].waitForExistence(timeout: 60))
        pause(2.0)
        snip("golden-03-crop")

        app.buttons["确认并识别"].tap()
        let nameField = app.textFields["姓名"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 180))
        pause(2.5)
        snip("golden-04-review")

        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["David Chen"].waitForExistence(timeout: 20))
        pause(1.5)
        snip("golden-05-list")

        // 以下只为演示视频，不做快照比对
        app.staticTexts["David Chen"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["名片详情"].waitForExistence(timeout: 10))
        pause(1.8)
        if app.buttons["原图"].waitForExistence(timeout: 5) {
            app.buttons["原图"].tap()
            pause(1.5)
            app.buttons["校正图"].tap()
            pause(0.8)
        }
        app.navigationBars["名片详情"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["名片夹"].waitForExistence(timeout: 10))
        pause(0.8)

        // 搜索
        app.searchFields.firstMatch.tap()
        app.searchFields.firstMatch.typeText("David")
        pause(1.5)
        if app.searchFields.firstMatch.buttons.firstMatch.exists {
            app.searchFields.firstMatch.buttons.firstMatch.tap()
        }
        dismissSearchBar()
        pause(0.5)

        // 导出 VCF（经由字段核对页）
        app.staticTexts["David Chen"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["名片详情"].waitForExistence(timeout: 10))
        if scrollTo(app.buttons["导出为 VCF 名片"]) {
            app.buttons["导出为 VCF 名片"].tap()
            pause(1.8)
            if app.buttons["export.shareVCF"].waitForExistence(timeout: 5) {
                app.buttons["export.shareVCF"].tap()
                pause(2.5)
                if app.otherElements["ActivityListView"].exists {
                    app.otherElements["ActivityListView"].swipeDown()
                } else {
                    app.swipeDown()
                }
                pause(0.8)
            }
            if app.buttons["关闭"].exists { app.buttons["关闭"].tap() }
        }
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    // MARK: - T20 异常路径 / T03 权限

    func testF_CancelRetakeAndEmptyNameSave() throws {
        clearAllCards()

        // 1. 扫描页「取消」→ 回到名片夹
        app.buttons["扫描名片"].tap()
        XCTAssertTrue(app.navigationBars["扫描名片"].waitForExistence(timeout: 10))
        app.buttons["取消"].tap()
        XCTAssertTrue(app.navigationBars["名片夹"].waitForExistence(timeout: 10), "取消扫描后没有回到名片夹")

        // 2. 四角确认页「重新拍摄」→ 回到拍摄页
        app.buttons["扫描名片"].tap()
        importCardFromLibrary()
        XCTAssertTrue(app.buttons["重新拍摄"].waitForExistence(timeout: 60))
        app.buttons["重新拍摄"].tap()
        XCTAssertTrue(app.buttons["相册导入"].waitForExistence(timeout: 15),
                      "重新拍摄后没有回到拍摄页")

        // 3. 确认页只应该有一个「取消」
        importCardFromLibrary()
        let confirm = app.buttons["确认并识别"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 60))
        confirm.tap()
        let nameField = app.textFields["姓名"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 180))

        let cancelButtons = app.buttons.matching(NSPredicate(format: "label == %@", "取消"))
        XCTAssertEqual(cancelButtons.count, 1, "确认页出现了重复的「取消」按钮")
        snip("18-确认页单个取消")

        // 4. 清空姓名后保存 → 弹出空姓名确认框；选「去填写」留在表单，选「仍要保存」回退为公司名（F3）
        let currentValue = (nameField.value as? String) ?? ""
        nameField.tap()
        nameField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: currentValue.count))
        app.buttons["保存"].tap()

        let emptyNameAlert = app.alerts["姓名为空"]
        XCTAssertTrue(emptyNameAlert.waitForExistence(timeout: 5), "空姓名保存时未弹出确认框")
        emptyNameAlert.buttons["去填写"].tap()
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "点击去填写后应留在表单")

        app.buttons["保存"].tap()
        XCTAssertTrue(emptyNameAlert.waitForExistence(timeout: 5))
        emptyNameAlert.buttons["仍要保存"].tap()
        XCTAssertTrue(app.staticTexts["ABC University"].waitForExistence(timeout: 20),
                      "空姓名但有公司名时，列表应显示公司名回退而非「未命名名片」")
    }

    func testG_CameraUnavailableDisablesCapture() throws {
        app.buttons["扫描名片"].tap()
        XCTAssertTrue(app.navigationBars["扫描名片"].waitForExistence(timeout: 10))

        let capture = app.buttons["现场拍摄"]
        XCTAssertTrue(capture.exists, "拍摄页缺少「现场拍摄」入口")
        XCTAssertFalse(capture.isEnabled, "模拟器没有摄像头时「现场拍摄」必须禁用")
        XCTAssertTrue(app.buttons["相册导入"].isEnabled, "相册导入必须始终可用")
        // 页面上不再有「模拟器没有摄像头……」的额外提示
        XCTAssertFalse(
            app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "模拟器没有摄像头"))
                .firstMatch.exists,
            "拍摄页不应再有「模拟器没有摄像头」的提示文案"
        )
        snip("19-相机不可用的拍摄页")
        app.buttons["取消"].tap()
    }

    /// 相册导入一张名片。
    ///
    /// 前提：模拟器相册里已经有一张测试名片（见 scripts/seed_simulator_photos.sh，
    /// CI 与本地跑测试前都会先注入）。系统照片选择器是跨进程 UI，XCUITest 读不到元素，
    /// 按屏幕比例多点尝试首行/次行首列，兼容不同 iOS 版本的照片选择器顶栏高度。
    private func importCardFromLibrary() {
        let entry = app.buttons["相册导入"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "拍摄页没有「相册导入」入口")
        entry.tap()
        sleep(3)
        let target = app.buttons["确认并识别"]
        let points: [CGVector] = [
            CGVector(dx: 0.166, dy: 0.46),
            CGVector(dx: 0.166, dy: 0.38),
            CGVector(dx: 0.166, dy: 0.30),
            CGVector(dx: 0.166, dy: 0.50)
        ]
        for pt in points {
            app.coordinate(withNormalizedOffset: pt).tap()
            if target.waitForExistence(timeout: 4) || app.navigationBars["检测名片区域"].exists {
                return
            }
        }
    }

    /// 兼容 iOS 17–26 不同样式搜索栏的退出按钮。
    private func dismissSearchBar() {
        for label in ["取消", "Cancel", "Close", "关闭"] {
            let btn = app.buttons[label].firstMatch
            if btn.exists && btn.isHittable {
                btn.tap()
                return
            }
        }
        let searchField = app.searchFields.firstMatch
        if searchField.exists && searchField.buttons.firstMatch.exists {
            searchField.buttons.firstMatch.tap()
        }
        if app.keyboards.firstMatch.exists {
            let done = app.keyboards.firstMatch.buttons["search"]
            if done.exists { done.tap() }
        }
        if app.navigationBars["名片夹"].exists {
            app.navigationBars["名片夹"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
    }

    // MARK: - 辅助

    /// 走一遍「相册导入 → 确认 → 保存」，让列表里至少有一张 David Chen 的名片。
    private func ensureCardExists() {
        if app.staticTexts["David Chen"].exists { return }
        clearAllCards()

        app.buttons["扫描名片"].tap()
        XCTAssertTrue(app.navigationBars["扫描名片"].waitForExistence(timeout: 10))
        importCardFromLibrary()
        let confirm = app.buttons["确认并识别"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 60), "没有进入四角确认页")
        confirm.tap()
        let nameField = app.textFields["姓名"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 180), "OCR 后没有进入确认表单")
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["David Chen"].waitForExistence(timeout: 20))
    }

    private func clearAllCards() {
        for _ in 0..<10 {
            guard app.cells.count > 0 else { return }
            app.cells.element(boundBy: 0).swipeLeft()
            let deleteButton = app.buttons["删除"].exists ? app.buttons["删除"] : app.buttons["Delete"]
            guard deleteButton.waitForExistence(timeout: 3) else { return }
            deleteButton.tap()

            // 左滑删除现在会先弹确认框，必须再点一次「删除」才真正删除
            let dialog = deleteConfirmationAlert()
            guard dialog.waitForExistence(timeout: 5) else { return }
            dialog.buttons["删除"].tap()
            sleep(1)
        }
    }

    /// 左滑删除的确认弹窗：居中的 Alert，XCUITest 里是 app.alerts。兜底 sheets 只防系统版本差异。
    private func deleteConfirmationAlert() -> XCUIElement {
        let alert = app.alerts.firstMatch
        if alert.waitForExistence(timeout: 5) {
            return alert
        }
        return app.sheets.firstMatch
    }

    /// 表单输入框：多行 TextField（axis: .vertical）在无障碍树里是 textView，单行是 textField。
    private func formField(_ label: String) -> XCUIElement {
        let textView = app.textViews[label]
        if textView.exists { return textView }
        return app.textFields[label]
    }

    /// 向下滚动直到元素可点击（表单较长，操作按钮在折叠线以下）。
    @discardableResult
    private func scrollTo(_ element: XCUIElement, maxSwipes: Int = 8) -> Bool {
        var attempts = 0
        while !(element.exists && element.isHittable) && attempts < maxSwipes {
            app.swipeUp()
            attempts += 1
        }
        return element.exists && element.isHittable
    }

    /// 滚动到元素可点击，并且不被软键盘遮住。
    /// 只用 isHittable 不够：键盘已经弹出时，表单下方的输入框仍可能被判定为 hittable，
    /// 点击会落在键盘上，随后 typeText 报 “Neither element nor any descendant has keyboard focus”。
    @discardableResult
    private func scrollAboveKeyboard(_ element: XCUIElement, maxSwipes: Int = 8) -> Bool {
        for _ in 0..<maxSwipes {
            guard element.exists else { return false }
            let keyboard = app.keyboards.firstMatch
            let keyboardTop = keyboard.exists ? keyboard.frame.minY : CGFloat.greatestFiniteMagnitude
            if element.isHittable && element.frame.maxY <= keyboardTop - 8 {
                return true
            }
            app.swipeUp()
        }
        return element.exists && element.isHittable
    }

    private func snip(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
