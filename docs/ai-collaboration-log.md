# AI 协作记录

> 作业要求：记录 AI 辅助开发环境的使用过程；所有 AI 生成代码需经测试与人工验证。
> 说明：本表记录的是实际发生的协作过程——2026-11-03 至 11-07 为作业 1 阶段记录；
> **2026-12-25 至 12-26 为作业 2（Update）SDD v2.0 修订阶段记录**（基于三份匿名同伴审核报告驱动规格更新、源码修复、CI 排障与截图核验）。
> **备注**：若学生本人另在本机使用过 TRAE 客户端并保留独立对话导出文件，可一并放入提交包的 `03-聊天与协作记录/` 目录。

## 一、作业 1 阶段（2026-11-03 ~ 2026-11-07）

| 日期 | 任务 | 提示词要点 | AI 产出 | 人工验证 |
| --- | --- | --- | --- | --- |
| 2026-11-03 | 环境方案 | “没有 Mac、无 iPhone、周日本 DDL，如何完成 iOS 作业” | 方案对比：云 Mac / CI / KXBuild / 机房 | 确定用学校 Mac 机房 + GitHub Actions |
| 2026-11-03 | 仓库初始化 | 建公开仓库、XcodeGen + SwiftPM 结构、CI | 首版骨架（48 文件） | 首次 CI：Core 测试失败（类型检查超时/测试数据歧义） |
| 2026-11-03 | Core 修复 | 拆分复杂表达式、地址强特征匹配、中文职称规则 | FieldParser/Repository 修复 | CI：Core 测试 + OCR 评测通过 |
| 2026-11-03 | App 功能 | 扫描流程（检测确认 + 手动四角 + OCR + 人工校正）、详情/搜索/标签/VCF | SwiftUI App 全流程 | CI：模拟器构建 + App 单元测试通过 |
| 2026-11-06 | 测试集扩充 | “按作业 7.3 的 8 种拍摄场景和 7.4 的 8 种名片类型，把 6 张扩到 30 张，保持 Ground Truth 同步” | `附件/04-脚本/gen_sample_cards.py` 重写：透视四角摆放、阴影、遮挡、木纹桌面、模糊/低分辨率/暗光 | 逐张目检；OCR 评测跑通 30 张 |
| 2026-11-06 | 解析器缺陷修复 | “company 在 13 张上为空，先定位是 OCR 还是规则问题，只改规则不改数据模型” | 7 处修复：标签行首匹配、职称包含匹配、地址强特征、公司后缀、网址 TLD | 新增 10 个回归测试；company 准确率 89.3%，虚构数仍为 0 |
| 2026-11-06 | 验收测试补齐 | “补 T06/T20/T03，能自动化的自动化，不能的写清原因” | `CardDetectionServiceTests` + UI 用例 F/G | App 单元 13、UI 7 全绿（后扩到 16 / 8） |
| 2026-11-06 | UI 缺陷修复 | “修确认页双取消、列表缩略图裁字、详情页看原图、vCard N 字段” | 4 处改动 + 2 个 VCF 测试 | 全量测试绿；截图复核 |
| 2026-11-07 | 接管与复验 | “先读 Log.md、作业要求与现有文档；复验当前工具链；所有操作写进 Log.md” | 在 Xcode 26.0.1 / iOS 18.1 重跑 Core 41、App 16、UI 8 | 65 个自动化测试全绿 |
| 2026-11-07 | UI 误失败定位 | “全量 UI 测试都卡在 OCR 之后，先看录屏和失败时的无障碍树，不要先改代码” | 从 xcresult 的屏幕录像/无障碍层级定位到照片选择器选中系统示例风景照 | 确认是测试基础设施问题，不是 App 回归 |
| 2026-11-07 | 模拟器选择修复 | “统一解析 UDID，所有脚本都传 UDID；不要靠设备名” | 新增 `scripts/resolve_simulator.sh`；改 seed / golden / demo 脚本；修复 bash 3.2 把中文标点并入变量名的问题 | 单用例 17.7s 通过；全量 65 通过 |
| 2026-11-07 | 交付物校正 | “报告里不能再写已删除的模拟拍摄和已删除的演示视频；所有路径按 `附件/` 重写” | 更新 spec / test-plan / 差异分析 / 文档索引 / README / 报告生成脚本 | 交叉检查文档与仓库、附件目录一致 |
| 2026-11-07 | 证据重录 | “截图、Golden、演示视频全部来自当前代码，不复用旧产物” | 重导 UI 截图（最终 20 张，含删除确认框）；Golden 5 张复跑；重录 demo.mp4 | Golden 差异 0.0000；录屏逐段核对 |
| 2026-11-07 | UI 用例稳定性 | “testB 偶发在「备注」输入框上报没有键盘焦点，先看无障碍树，不要删断言” | 定位到多行 TextField 的「水平滚动条」覆盖层吃掉点击；改为点输入框上部，并给表单加 scrollDismissesKeyboard | testB 连续通过；全量 65 再次全绿 |

## 二、作业 2（Update）SDD v2.0 修订阶段（2026-12-25 ~ 2026-12-26）

| 日期 | 任务 | 提示词要点 | AI 产出 | 人工/CI 验证 |
| --- | --- | --- | --- | --- |
| 2026-12-25 | 同伴反馈解析与规格增量 | “我在 Homework1/Feedback 中放了三个同学的匿名反馈，根据这三份反馈优化作业一” | 解析 3 份匿名同伴审核报告（报告 1/2/3），整理为 F1–F5 闭环矩阵，先更新 `docs/spec.md` v2.0 与 `docs/feedback-resolution.md`，再将 SDD 文档纳入仓库 `docs/` | 逐条核对原始反馈与规格映射无遗漏 |
| 2026-12-25 | F1 导出分享面板空白根因修复 | 针对三份反馈均指出的核心阻断缺陷（导出 VCF 分享面板空白、缺乏字段核对与通讯录写入） | 定位根因为 SwiftUI `.sheet(isPresented:)` 闭包捕获空 `shareItems = []`。改用 `.sheet(item:)` + `VCFExportPayload` + `VCFActivityItemSource`（提供 `UTType.vCard` 与 `LPLinkMetadata` 文件名 `David Chen.vcf`）；新增 `ExportPreviewSheet.swift` 逐字段预览、vCard 3.0 原文展示、一键复制及 `CNContactViewController` 系统通讯录核对保存（`2950a20`） | `VCFServiceTests` 3/3 + `testC_ExportVCFShareSheet` 非空断言 + 实跑截图 `13a-导出字段核对.png`、`13-VCF分享面板.png` 确认不再空白 |
| 2026-12-25 | F2 方向校正与 F3 空姓名防护 | 补齐 90°/180°/270° 自动/手动旋转；阻止静默保存空白或占位名片 | `ImageCorrectionService` 新增 `rotate(_:quarterTurnsClockwise:)` 与基于 Vision 得分的 `autoOrient(_:)`，`CropEditorView` 新增「向左旋转 / 向右旋转」90° 按钮；`CardFormView` 阻止全空保存并加空姓名二次确认；`BusinessCard.displayName` 升级为 `name → company → primaryPhone → primaryEmail → 未命名名片` | `ImageCorrectionOrientationTests`（90°/180°/270°）、`ModelTests.testDisplayNameFallbackPriority`、`testF_CancelRetakeAndEmptyNameSave` 全通过；目检 `03-四角确认.png` 旋转按钮清晰 |
| 2026-12-25 | F4 OCR 多通道增强与 F5 权限/规范入库 | 改善暗底/强透视/低清名片识别并提示低置信行；补齐无真机权限分支单测 | `OCRService` 新增 Core Image 多通道预处理（触发阈值 `minSide < 400 \|\| blocks < 4 \|\| meanConf < 0.78`，内部短边 `< 1000` 时 `CILanczosScaleTransform` 放大至目标 1200 px + `CIColorControls` + `CIUnsharpMask`）；`FieldParser` 增加 `"technolog"` 词干容错；`CardFormView` 顶置低置信（`< 0.75`）橙色核对条；新增 `CameraPermissionState` 5 分支单测 | `OCREval` 提升至 **156/163（95.7%），虚构 0**（`card_13_dark_bg` 4/5→5/5，`card_18_perspective` 5/6→6/6）；`ScanFlowFailureTests` 覆盖全部 5 分支 |
| 2026-12-25 ~ 12-26 | CI 排障与全量回归 | “这是 GitHub Actions 的截图，看看还有没完成的吗，如果有则继续” | 1) Run `51807109773` 4 并发 macOS 任务队列饥饿 → 合并为单作业顺序执行（`d5bfe22`），同时收紧锐化触发阈值；<br>2) Run `51809100232` OCREval 达 156/163，定位 iOS 26 Liquid Glass 搜索取消按钮与 PhotosPicker 横幅偏移及 `.txt` 附件上传异常 → 新增 `dismissSearchBar()`、多点 `importCardFromLibrary()` 与 `.png` 过滤（`b24cd11`）；<br>3) Run `51817515444` `macos-15-intel` 超时（Homebrew 停供 x86_64 瓶包）→ 切回 `macos-latest` 并设 `timeout-minutes: 40`（`53935ec`） | Run **`51821724103`** 全绿通过（18m53s）：`CardCore` **42/42**、`CamCardReplicaTests` **21/21**、`CamCardReplicaUITests` **8/8**，合计 **71/71 全绿** |
| 2026-12-26 | 证据下载与提交包封装 | “做这个”（组装作业 2：更新提交包） | 从绿灯运行 `51821724103` 下载 26 张高清 PNG 截图并人工目检关键页；同步 `ocr_eval_30.json`/`.md`；整理本协作记录、导出 PDF 修订报告与 UTF-8 单一 `.zip` | 26 张截图完整可读；PDF 逐页视觉核验；ZIP `testzip()` 校验通过 |

## 三、关键提示词片段（可复用）

- “现有 FieldParser 已能解析 OCR 文本。请只修改字段分类规则，不改变 BusinessCard 数据模型和 OCRService 接口；无法确认的字段返回 nil，不允许生成原图不存在的信息。完成后运行全部测试。”
- “全量 UI 测试都卡在同一处。请先看失败时的屏幕录像与无障碍层级，判断是 App 回归还是测试环境问题；不要为了让它通过而放宽断言。”
- “对照三份匿名同伴审核反馈，严格按 SDD 流程先更新 `docs/spec.md` 与 `docs/feedback-resolution.md`（反馈编号 → 根因 → 规格增量 → 实现 → 验证），再修改源码并补充能自动化的回归测试，不要删改或放宽已有断言。”
