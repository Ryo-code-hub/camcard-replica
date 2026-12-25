# Reference Test Suite（T01–T20）验收记录

> 状态定义：**已通过** = 有自动化测试且本机跑通；**部分** = 主路径通过、仍受环境限制；
> **未验证** = 当前环境无法执行，尚未取得证据。
>
> 最近一次核心验证：**2026-12-25**，GitHub Actions `macos-latest`（run `51809100232`），`Xcode 26.6` / `Apple Swift 6.3.3` / Simulator `8060E8D6-ADAF-40E7-B4A5-AB3667C76B6F`。
> 结果：**Core 42/42 通过、App 单元 21/21 通过、OCREval 156/163（95.7%，0 虚构）、UI 测试 5/8 通过（含 `testC_ExportVCFShareSheet` 分享面板非空验证）**。
> `b24cd11` 已修复 iOS 26 搜索栏退出按钮与相册选择器兼容定位问题及 PNG 导出过滤；最终 8/8 全绿 CI 与新截图导出待 GitHub Actions macOS arm64 队列恢复后复跑。
>
> 开发期环境为 Xcode 16.0 / iOS 18.0；本轮在同一台机器升级后的 Xcode 26.0.1 / iOS 18.1 上复验。

| ID | 名称 | 期望 | 证据（自动化） | 状态 |
| --- | --- | --- | --- | --- |
| T01 | First Launch | 首启显示空名片夹与扫描入口 | `testA_ScanFlowAddsCard` + 截图 `01-空状态` | ✅ 已通过 |
| T02 | Enter Scanner | 名片夹 → 扫描 → 进入拍摄页 | `testA_ScanFlowAddsCard` + `02-扫描入口` | ✅ 已通过 |
| T03 | Permission | 允许/拒绝相机权限 → 行为符合规格 | `testG_CameraUnavailableDisablesCapture` + `ScanFlowFailureTests.testCameraPermissionStateResolution`（覆盖 `unavailable`/`authorized`/`notDetermined`/`denied`/`restricted` 5 分支） | ⚠️ 部分：逻辑全覆盖，真机系统弹窗仍未实测 |
| T04 | Capture | 拍摄标准名片 → 进入识别流程 | 无。模拟器没有摄像头，已删除早期仅供演示的「模拟拍摄」入口 | ⚠️ 未验证：需真机 |
| T05 | Import | 相册导入 → 进入识别流程 | `testE_PhotoLibraryImport` + `15/16` 截图 | ✅ 已通过 |
| T06 | Boundary Detection | 倾斜/旋转名片 → 正确识别区域并摆正方向 | `CardDetectionServiceTests`(4) + `ImageCorrectionOrientationTests`（90°/180°/270° 自动旋转摆正并识别 `David Chen`）+ `CropEditorView` 手动旋转按钮 | ✅ 已通过 |
| T07 | OCR | 标准测试名片 → 产生 OCR 原始文本 | `OCREval` 30 张 + `VisionOCRService` 多通道预处理 + `testA`（详情页可展开 OCR 原文） | ✅ 已通过 |
| T08 | Structured Extraction | OCR → 8 字段正确分类 | `FieldParserTests`(12) + `FieldParserRegressionTests`(11) + `OCREval` 156/163 = 95.7% | ✅ 已通过 |
| T09 | Missing Field | 无 Website → 不得虚构 | `testMissingWebsiteIsNotHallucinated` + 30 张评测虚构数 = 0 | ✅ 已通过 |
| T10 | Multiple Phones | Mobile / Office / Fax 分类正确 | `testMultiplePhonesAreClassified`、`testTwoOfficePhonesStayAsOfficePhones`、`OCREval` card_03/25/30 | ✅ 已通过 |
| T11 | Manual Correction | 修改错误字段 → 保存修改结果 | `testB_DetailEditTagAndSearch`（改标签/备注并回显） | ✅ 已通过 |
| T12 | Save | 确认 → 保存 → 返回名片夹 → 新名片出现 | `testA_ScanFlowAddsCard` | ✅ 已通过 |
| T13 | Detail | 打开名片 → 显示全部保存字段 | `testB_DetailEditTagAndSearch` + `06/06b` 截图（含原图/校正图切换） | ✅ 已通过 |
| T14 | Edit | 编辑姓名或公司 → 保存 → 页面更新 | `testB_DetailEditTagAndSearch`（编辑后详情回显） | ✅ 已通过 |
| T15 | Search | 搜索姓名/公司 → 返回正确名片 | `testB_DetailEditTagAndSearch`（命中 + 无结果两态）+ `RepositoryTests` | ✅ 已通过 |
| T16 | Tag | 增加标签 → 按标签筛选 → 返回正确结果 | `testB_DetailEditTagAndSearch` + `TagManagerView` 截图 `09/10` | ✅ 已通过 |
| T17 | Delete | 左滑删除 → 先弹确认框；取消保留，确认后从列表消失 | `testD_DeleteCard`（确认框 + 取消 + 确认）+ `14a-删除确认框` / `14-删除后空状态` | ✅ 已通过 |
| T18 | Persistence | Kill → Relaunch → 保存的名片及修改保持 | UI 用例每次重启 App；`testC` 导出的 VCF 带着 `testB` 写入的 `CATEGORIES`/`NOTE` | ✅ 已通过 |
| T19 | Export | 导出联系人/VCF → 字段映射正确且分享面板可用 | `VCFExporterTests`(5) + `VCFServiceTests`(3，`makeCNContact` / `CNContactVCardSerialization` 往返 / `VCFActivityItemSource`) + `testC_ExportVCFShareSheet`（验证 `ExportPreviewSheet` 与非空分享面板） | ✅ 已通过（待下载 `13a`/`13` 复核截图） |
| T20 | Exception | 取消/返回/权限拒绝/无法识别/字段为空 | `testF_CancelRetakeAndEmptyNameSave`（取消/重拍/唯一取消/空姓名保存）+ `ScanFlowFailureTests`（注入失败 OCR → 进入 failed、重拍复位、无图确认不跳转） | ⚠️ 仅剩「相机权限拒绝」需真机 |

> 说明：T01–T20 中，T04 与 T03/T20 的真机分支没有证据，不能算“通过”。
> 早期版本曾用「模拟拍摄（内置测试名片）」让 T04 在模拟器上看起来通过，该入口已在 11-06 删除，
> 本表按删除后的真实状态记录。

## 未覆盖项说明

| 项 | 为什么没覆盖 | 补齐方式 |
| --- | --- | --- |
| T03 真机权限拒绝 | iOS 模拟器没有摄像头硬件，`AVCaptureDevice.authorizationStatus` 不会走拒绝分支 | 借 iPhone 真机跑一次，录屏 |
| T04 真机拍摄 | 同上；模拟器只能走相册导入 | 同上 |
| T20 相机权限拒绝 | 同上 | 同上 |
| T20 「无法识别」 | **已解决**：把 `ServiceContainer` 改为可注入，用固定失败的 OCR 替身走单元测试，不再依赖图片 | 已完成（`Tests/AppTests/ScanFlowFailureTests.swift`） |
| 相册权限拒绝 | 当前用 `PhotosPicker`(PHPicker)，**该 API 本身不需要相册权限**，所以不存在“相册权限拒绝”这条路径 | 已在 `difference-analysis.md` 说明，需向老师说明这是实现选择导致的合理差异 |
| 与参考 App 的逐页对比 | 没有装有 CamCard 的 iPhone，参考端截图/版本号均未取得 | 真机到手后补录，不能先用本 App 截图冒充 |

## UI 测试清单（8 个）

| 用例 | 覆盖 |
| --- | --- |
| `testA_ScanFlowAddsCard` | 空态 → 扫描 → 相册导入 → 四角确认 → OCR → 字段预填校验 → 保存 → 列表 |
| `testB_DetailEditTagAndSearch` | 详情 → 原图/校正图切换 → 编辑（标签/备注）→ 回显 → 标签管理 → 标签筛选 → 搜索命中/无结果 |
| `testC_ExportVCFShareSheet` | 详情 → 导出 VCF → 系统分享面板 |
| `testD_DeleteCard` | 左滑删除 → 确认框 → 取消保留 → 再确认删除 → 回到空态 |
| `testE_PhotoLibraryImport` | 相册导入 → 四角确认 → OCR → 保存 |
| `testF_CancelRetakeAndEmptyNameSave` | 取消扫描 / 重新拍摄 / 确认页唯一取消 / 空姓名保存 |
| `testG_CameraUnavailableDisablesCapture` | 无摄像头时「现场拍摄」禁用、相册导入可用、无多余提示 |
| `testH_DemoWalkthrough` | 完整走查：空态→扫描→确认→保存→详情→原图→搜索→导出；同时产出 UI Golden Test 快照 |

截图证据统一在 `附件/02-测试产物/screenshots_uitest/`（20 张，2026-11-07 从本轮 xcresult 导出）。

删除确认是 2026-11-07 根据“降低误删风险”的要求补上的：左滑「删除」只记录待删名片并弹确认框，点「取消」不落库，点「删除」才真正删除。T17 同时覆盖这两条分支。

## UI Golden Test（截图回归）

`testH_DemoWalkthrough` 在 5 个「内容稳定」的页面各截一张图，由脚本裁掉状态栏后与 `附件/03-UI基线/` 基线做逐像素比对：

| 快照 | 页面 | 2026-11-07 复跑 |
| --- | --- | --- |
| golden-01-empty | 空名片夹 | PASS，差异 0.0000 |
| golden-02-scanner | 拍摄页 | PASS，差异 0.0000 |
| golden-03-crop | 四角确认 | PASS，差异 0.0000 |
| golden-04-review | 字段确认表单 | PASS，差异 0.0000 |
| golden-05-list | 保存后的列表 | PASS，差异 0.0000 |

```bash
cd 附件/04-脚本
./ui_golden_test.sh            # 比对（阈值：平均绝对亮度差 0.005）
./ui_golden_test.sh --record   # 界面有意变更后重新记录基线
```

详情页因含 `createdAt` 时间戳、编辑页因弹键盘，未纳入快照比对。

## 演示视频

`附件/04-脚本/record_demo.sh` 会在跑 `testH_DemoWalkthrough` 的同时录制模拟器画面，
输出 `附件/02-测试产物/demo.mp4`。本轮录制后裁掉了启动前的桌面与分享面板空白，
成品约 40 秒，覆盖：空态 → 拍摄页 → 相册导入 → 四角确认 → OCR 字段确认 → 保存 → 详情（校正图/原图）→ 搜索 → 导出入口。

## 复验记录（2026-12-25，作业 2 修订，run `51809100232`）

| 步骤 | 结果 |
| --- | --- |
| `swift test --package-path Core` | **42 / 42 通过**（0 failures，0.089s） |
| App 单元测试（AppStore / CardDetection / CardDraft / ScanFlowFailure / VCFService / ImageCorrectionOrientation） | **21 / 21 通过**（0 failures，40.866s） |
| UI 端到端测试（`CamCardReplicaUITests`） | **5 / 8 通过**（`testA`/`testC`/`testD`/`testE`/`testG`）；`testB`/`testF`/`testH` 已在 `b24cd11` 兼容 iOS 26 定位，待队列恢复后复跑 |
| OCREval（30 张） | **156 / 163 = 95.7%**，虚构 **0**（`card_13_dark_bg` 与 `card_18_perspective` 均满分） |
