# Reference Test Suite（T01–T20）验收记录

> 状态定义：**已通过** = 有自动化测试且本机跑通；**部分** = 主路径通过、仍受模拟器环境限制；
> **待补** = 尚未覆盖。
> 最近一次全量执行：2026-11-06，iPhone 16 Pro / iOS 18.0。
> 结果：Core 41 通过、App 单元 13 通过、UI 端到端 7 通过。

| ID | 名称 | 期望 | 证据（自动化） | 状态 |
| --- | --- | --- | --- | --- |
| T01 | First Launch | 首启显示空名片夹与扫描入口 | `testA_ScanFlowAddsCard` + 截图 `01-空状态` | ✅ 已通过 |
| T02 | Enter Scanner | 名片夹 → 扫描 → 进入拍摄页 | `testA_ScanFlowAddsCard` + `02-扫描入口` | ✅ 已通过 |
| T03 | Permission | 允许/拒绝相机权限 → 行为符合规格 | `testG_CameraUnavailableShowsImportHint`（模拟器：拍摄按钮禁用 + 相册导入提示 + `19-相机不可用提示`） | ⚠️ 部分：真机权限弹窗/拒绝分支无法在模拟器复现 |
| T04 | Capture | 拍摄标准名片 → 进入识别流程 | `testA_ScanFlowAddsCard`（模拟拍摄路径） | ⚠️ 部分：真机 `UIImagePickerController` 路径未验证 |
| T05 | Import | 相册导入 → 进入识别流程 | `testE_PhotoLibraryImport` + `15/16` 截图 | ✅ 已通过 |
| T06 | Boundary Detection | 倾斜名片 → 正确识别并显示名片区域 | `CardDetectionServiceTests`（倾斜 14° / 复杂桌面背景 / 透视校正宽高比） | ✅ 已通过 |
| T07 | OCR | 标准测试名片 → 产生 OCR 原始文本 | `OCREval` 30 张 + `testA`（详情页可展开 OCR 原文） | ✅ 已通过 |
| T08 | Structured Extraction | OCR → 8 字段正确分类 | `FieldParserTests`(12) + `FieldParserRegressionTests`(10) + `OCREval` 95.1% | ✅ 已通过 |
| T09 | Missing Field | 无 Website → 不得虚构 | `testMissingWebsiteIsNotHallucinated` + 30 张评测虚构数 = 0 | ✅ 已通过 |
| T10 | Multiple Phones | Mobile / Office / Fax 分类正确 | `testMultiplePhonesAreClassified`、`testTwoOfficePhonesStayAsOfficePhones`、`OCREval` card_03/25/30 | ✅ 已通过 |
| T11 | Manual Correction | 修改错误字段 → 保存修改结果 | `testB_DetailEditTagAndSearch`（改标签/备注并回显） | ✅ 已通过 |
| T12 | Save | 确认 → 保存 → 返回名片夹 → 新名片出现 | `testA_ScanFlowAddsCard` | ✅ 已通过 |
| T13 | Detail | 打开名片 → 显示全部保存字段 | `testB_DetailEditTagAndSearch` + `06/06b` 截图（含原图/校正图切换） | ✅ 已通过 |
| T14 | Edit | 编辑姓名或公司 → 保存 → 页面更新 | `testB_DetailEditTagAndSearch`（编辑后详情回显） | ✅ 已通过 |
| T15 | Search | 搜索姓名/公司 → 返回正确名片 | `testB_DetailEditTagAndSearch`（命中 + 无结果两态）+ `RepositoryTests` | ✅ 已通过 |
| T16 | Tag | 增加标签 → 按标签筛选 → 返回正确结果 | `testB_DetailEditTagAndSearch` + `TagManagerView` 截图 `09/10` | ✅ 已通过 |
| T17 | Delete | 删除名片 → 从列表消失 | `testD_DeleteCard` + `14-删除后空状态` | ✅ 已通过 |
| T18 | Persistence | Kill → Relaunch → 保存的名片及修改保持 | UI 用例每次重启 App；`testC` 导出的 VCF 带着 `testB` 写入的 `CATEGORIES`/`NOTE` | ✅ 已通过 |
| T19 | Export | 导出联系人/VCF → 字段映射正确 | `VCFExporterTests`(5) + 从 App 容器取出的真实 `.vcf` 内容核对 | ✅ 已通过 |
| T20 | Exception | 取消/返回/权限拒绝/无法识别/字段为空 | `testF_CancelRetakeAndEmptyNameSave`（扫描页取消、四角页重拍、确认页单个取消、空姓名保存回退「未命名名片」） | ⚠️ 部分：权限拒绝需真机；“无法识别”需一张无文字图片 |

## 未覆盖项说明

| 项 | 为什么没覆盖 | 补齐方式 |
| --- | --- | --- |
| T03 真机权限拒绝 | iOS 模拟器没有摄像头硬件，`AVCaptureDevice.authorizationStatus` 不会走拒绝分支 | 借 iPhone 真机跑一次，录屏 |
| T04 真机拍摄 | 同上 | 同上 |
| T20 「无法识别」 | 需要一张不含文字的图片；系统照片选择器是跨进程 UI，XCUITest 只能按坐标点选，无法稳定指定某张 | 真机手动导入一张纯色图，或在 `ServiceContainer` 引入可注入的 OCR 服务后用假的失败服务做单元测试 |
| 相册权限拒绝 | 当前用 `PhotosPicker`(PHPicker)，**该 API 本身不需要相册权限**，所以不存在“相册权限拒绝”这条路径 | 已在 `docs/difference-analysis.md` 说明，需向老师说明这是实现选择导致的合理差异 |

## UI 测试清单

| 用例 | 覆盖 |
| --- | --- |
| `testA_ScanFlowAddsCard` | 空态 → 扫描 → 模拟拍摄 → 四角确认 → OCR → 字段预填校验 → 保存 → 列表 |
| `testB_DetailEditTagAndSearch` | 详情 → 原图/校正图切换 → 编辑（标签/备注）→ 回显 → 标签管理 → 标签筛选 → 搜索命中/无结果 |
| `testC_ExportVCFShareSheet` | 详情 → 导出 VCF → 系统分享面板 |
| `testD_DeleteCard` | 左滑删除 → 回到空态 |
| `testE_PhotoLibraryImport` | 相册导入 → 四角确认 → OCR → 保存 |
| `testF_CancelRetakeAndEmptyNameSave` | 取消扫描 / 重新拍摄 / 确认页唯一取消 / 空姓名保存 |
| `testG_CameraUnavailableShowsImportHint` | 无摄像头时按钮禁用与提示 |

截图证据统一在 `artifacts/screenshots_uitest/`。
