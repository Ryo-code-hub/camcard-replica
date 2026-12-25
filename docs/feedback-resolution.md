# 作业2（Update）：同伴审核反馈追踪与修订说明

> 遵循 **SDD（Spec-Driven Development）** 流程：先将三份匿名同伴审核意见转化为规格增量（见 [spec.md](spec.md) v2.0），再修改源码与测试，最后以 GitHub Actions CI + 实跑截图闭环验证。

## 1. 反馈来源

1. `2451316-同伴审核报告.docx`（闻家陆，被审对象 C / `Qbf1P`：C1–C5）
2. `2453201_石钫宇_CamCard同行审核.pdf`（宋博文：01）
3. `2453201项目运行测试与完成情况评价.docx`（匿名评价：#1–#5）

---

## 2. 反馈问题 → 根因 → SDD 规格 → 实现 → 验证映射

| 编号 | 对应原始反馈 | 问题摘要 | 根因定位 | 本轮修订方案 | 验证方式 |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **F1** | C1、01、评价#1、评价#5 | **导出 VCF 后系统分享面板空白，拿不到文件；缺乏导出前逐字段核对与系统通讯录映射核对** | `CardDetailView` 使用 `.sheet(isPresented: $showShareSheet)` 读取独立的 `@State var shareItems: [Any] = []`，SwiftUI 首次构建 sheet 闭包时捕获到空数组，导致 `UIActivityViewController` 收到空内容或失效状态；且导出直接弹面板，无字段预览与 `Contacts` 写入入口。 | 1. 新增 [ExportPreviewSheet.swift](../App/Sources/Views/ExportPreviewSheet.swift)：逐字段预览将要导出的姓名（含 `N:` 姓/名拆分）、公司、职位、多组电话/传真/邮箱、网址、地址、标签、备注与可展开 vCard 3.0 原文。<br>2. 升级 [VCFService.swift](../App/Sources/Support/VCFService.swift)：使用 `VCFExportPayload` + `.sheet(item:)` 消除空闭包竞态；实现 `VCFActivityItemSource`（提供 `UTType.vCard` 与 `LPLinkMetadata` 文件名 `David Chen.vcf`）；新增 `makeCNContact(from:)` 与 `CNContactViewController` 系统通讯录核对/保存，以及一键复制 vCard 文本。 | `VCFServiceTests`（含 `CNContactVCardSerialization` 往返解析与 `VCFActivityItemSource` 校验）+ `testC_ExportVCFShareSheet`（断言非空分享项）+ 实跑截图 `13a-导出字段核对.png` 与 `13-VCF分享面板.png` |
| **F2** | C4 | **图像校正只做透视拉正，不做 90°/180°/270° 自动或手动旋转** | `ImageCorrectionService` 仅调用 `CIPerspectiveCorrection` 与 EXIF 归一化，面对横置或倒置名片不会自动摆正；`CropEditorView` 也没有旋转按钮。 | 1. 在 `ImageCorrectionService` 新增 `rotate(_:quarterTurnsClockwise:)` 与基于 `VNRecognizeTextRequest` 快速得分对比的 `autoOrient(_:)`（0° 可读时零额外开销，否则测试 90°/180°/270° 择优旋转）。<br>2. 在 `CropEditorView` 新增「向左旋转 / 向右旋转」90° 按钮，`ScanFlowModel` 记录 `appliedRotationDegrees`。 | `ImageCorrectionOrientationTests`（90°/180°/270° 旋转测试图自动摆正并正确识别 `David Chen`） |
| **F3** | C5 | **姓名留空被静默保存，列表与 vCard 出现占位名「未命名名片」** | `CardFormView` 点击保存无任何校验；`BusinessCard.displayName` 在姓名为空时直接回退 `"未命名名片"`，忽视了公司/电话/邮箱信息。 | 1. `CardFormView` 阻止保存全空名片；仅姓名为空时弹出确认框（「去填写」/「仍要保存」）。<br>2. `BusinessCard.displayName` 升级为智能回退优先级：`name → company → primaryPhone → primaryEmail → 未命名名片`。 | `ModelTests.testDisplayNameFallbackPriority` + `testF_CancelRetakeAndEmptyNameSave` |
| **F4** | 评价#3、评价共性 | **暗底/强透视/模糊/低分辨率名片（card_13/18/19/20）OCR 或解析出错，且核对页无低置信提示** | 1. `FieldParser` 的 `companyMediumKeywords` 未兼容 `Technologles`（`l`/`i` 混淆）。<br>2. `OCRService` 未对低分辨率/低置信图像做放大、对比度增强与锐化预处理；`OCREval` 也未接透视校正与多通道预处理。<br>3. `CardFormView` 未展示 OCR 低置信字段提示。 | 1. `FieldParser` 增加 `"technolog"` 词干匹配（保持 0 虚构字段）。<br>2. `OCRService` 新增 Core Image 多通道预处理（`CILanczosScaleTransform` 放大 + `CIColorControls` + `CIUnsharpMask`），在低分辨率或首轮低置信时择优输出；`OCREval` 同步接透视检测与预处理。<br>3. `ScanFlowModel` 收集低置信行（`< 0.75`）并在 `CardFormView` 顶部显示橙色重点核对提示条。 | `FieldParserRegressionTests` + `OCREval` 30 张集对比（待本轮 CI 回填实测结果） |
| **F5** | C2、C3、评价#2、评价#4 | **真机相机权限/拍摄缺自动化覆盖；参考端 CamCard 观察口径缺说明** | 无 iPhone 真机导致无法在模拟器实测摄像头；仓库内此前未随源码包含 SDD 文档。 | 1. 将 `spec.md` / `test-plan.md` / `difference-analysis.md` / `ocr-eval-baseline.md` 纳入仓库 `docs/`，与本追踪表一同随源码交付。<br>2. 抽取 `CameraPermissionState` 并在 `ScanFlowFailureTests` 增加 `authorized` / `denied` / `restricted` / `notDetermined` / `unavailable` 全部状态分支单测。<br>3. 在 `difference-analysis.md` 与 `spec.md` 如实对齐已知边界（课程锁定参考版本 iOS 8.65.0，未在真机安装对照与真机拍摄仍标为未实测）。 | `ScanFlowFailureTests` + `docs/` 完整可查 |

---

## 3. 本轮验证结果（100% 全绿通过）

- **最终全绿 CI Run ID**：**`51821724103`**（`53935ec`，`macos-latest`，总耗时 18m53s，**全步骤绿色通过**；[运行链接](https://github.com/Ryo-code-hub/camcard-replica/actions/runs/51821724103)）
- **Core 测试（`CardCore`）**：**42 / 42 通过**（0 failures，新增 `Technologles` 词干回归与 `displayName` 回退优先级断言）
- **App 单元测试（`CamCardReplicaTests`）**：**21 / 21 通过**（0 failures，32.111s；较修改前 16 项新增：
  - `VCFServiceTests` 3/3：`makeCNContact` 字段映射、`CNContactVCardSerialization` 往返解析、`VCFActivityItemSource` 非空 URL / `UTType.vCard` / `LPLinkMetadata`
  - `ImageCorrectionOrientationTests` 1/1：90°/180°/270° 旋转测试图自动摆正并成功识别 `David Chen`
  - `ScanFlowFailureTests.testCameraPermissionStateResolution`：覆盖 `unavailable` / `authorized` / `notDetermined` / `denied` / `restricted` 全部 5 分支）
- **App UI 测试（`CamCardReplicaUITests`）**：**8 / 8 全部通过**（0 failures，394.204s；含 `testC_ExportVCFShareSheet` 非空分享断言、`testF` 空姓名确认与公司名回退、及 `testA`/`testB`/`testD`/`testE`/`testG`/`testH`）
- **OCREval（30 张合成名片）**：**156 / 163（95.7%），虚构字段 `0`**（修改前 `155 / 163 = 95.1%`；run `51809100232`）
  - ✅ **`card_13_dark_bg`：4/5 → 5/5**（`Skyline Technologies` 完整精确识别）
  - ✅ **`card_18_perspective`：5/6 → 6/6**（`金诚律师事务所` 完整精确识别）
  - ⚠️ 诚实记录边界：`card_25_multi_phone` 邮箱在 macOS 26 Vision 下少 1 个 `l`（`michae.brown` → 6/7）；`card_19_blurry`（4/5，email）与 `card_20_lowres`（0/5）仍属成像质量物理边界，核对页低置信提示条已提醒用户人工复核。
- **截图视觉复核（已从 `51821724103` 下载 26 张高清 PNG 同步至 `附件/02-测试产物/screenshots_uitest/`）**：
  - `13a-导出字段核对.png`：清晰列出 `FN`、`N`（姓/名拆分）、`ORG`、`TITLE`、`CELL`、`EMAIL`、`URL`、`CATEGORIES`、`NOTE` 及操作入口。
  - `13-VCF分享面板.png`：**不再空白**，顶部正确显示文件名 `David Chen.vcf`，操作区正常显示 **`Contacts`**、**`More`**、**`拷贝`**、**`Save to Files`**。
  - `03-四角确认.png`：已新增 **`向左旋转`** / **`向右旋转`** 手动旋转按钮。
