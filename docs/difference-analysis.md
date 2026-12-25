# 差异分析（Difference Analysis）

> 本文件逐项记录“复刻实现 vs 参考 App”的可观察差异、原因与处置。
> 状态说明：**已核实** = 有本仓库实测证据；**待参考端** = 需要装了 CamCard 的 iPhone 才能观察确认。

## 平台差异（模拟器 vs 真机）

| 差异 | 原因 | 处置 |
| --- | --- | --- |
| 相机取景/拍摄在模拟器不可用 | iOS 模拟器无摄像头硬件 | 扫描页保留「现场拍摄 / 相册导入」两个入口；无摄像头时「现场拍摄」禁用并置灰，只保留「相册导入」；真机走系统 `UIImagePickerController` |
| 相机权限弹窗只在真机出现 | 模拟器无相机硬件，`AVCaptureDevice.authorizationStatus` 不会进入真实授权流程 | `requestCamera()` 已实现 authorized / notDetermined / denied 三个分支；模拟器侧只能验证“按钮禁用”，真机授权/拒绝分支**待真机验证（T03）** |
| CamCard iOS 无法在模拟器安装 | 模拟器没有 App Store | 参考端黑盒观察需要真机，**目前尚未完成**；因此“与参考 App 逐页对比”“同批名片识别结果对比”均列为待补，不能声称已完成 |

## 实现差异

| 项 | 参考行为（待观察确认） | 当前实现 | 备注 |
| --- | --- | --- | --- |
| 名片边界检测 | CamCard 自动检测并显示框 | Vision `VNDetectRectanglesRequest` + `CropEditorView` 四角手动调整 | 检测失败时回退到内缩四角并提示；带桌面背景的测试图已验证主路径（T06） |
| OCR | CamCard 自带 OCR | Apple Vision（zh-Hans / en-US，accurate） | 概率性：见 `ocr-eval-baseline.md` |
| 字段抽取 | CamCard 结构化 | 规则式 `FieldParser`（不虚构字段） | 30 张评测的字段准确率与虚构字段数见评测基线 |
| 导出 | 联系人/VCF | VCF 文件 + 系统分享 | 未实现写入系统联系人（作业第十三节允许二选一） |
| UI | CamCard 视觉 | 系统风格 SwiftUI | **待逐页对比截图**（需参考端截图） |

## 后续

- 与参考 App 的逐页 UI 对比、同批名片识别结果对比（需真机 + CamCard）
- 真机相机路径与权限拒绝验证（T03 / T04）
- 低分辨率/模糊场景的识别增强（概率性功能的短板）

## 2026-11-06 补记（已修复项）

| 项 | 现象 | 原因 | 处置 |
| --- | --- | --- | --- |
| 相册权限拒绝 | 找不到“相册权限拒绝”这条路径 | 实现用 `PhotosPicker`(PHPicker)，它是**跨进程选择器，不需要相册权限**，用户只授权所选的那几张 | 属于实现选择带来的合理差异，写进本表；若要复刻“相册权限拒绝”，需改用 `UIImagePickerController(.photoLibrary)` 或 `PHPhotoLibrary` 主动申请权限 |
| 系统分享面板空白 | 导出 VCF 后 `UIActivityViewController` 弹出但没有任何分享选项 | 模拟器未配置分享扩展 | 待真机复验；已确认 VCF 文件本身合法（从 App 容器取出核对过） |
| 平铺名片无法自动检测 | 6 张满幅平铺名片全部走“未检测到边界”兜底 | 平铺图没有背景边缘，`VNDetectRectanglesRequest` 无从检测 | 新增 9 张带桌面背景/倾斜/透视的拍摄图（card_11–18、21），自动检测路径已可稳定命中（T06） |
| 详情页看不到原图 | 只显示校正图 | 早期实现用 `processed ?? original` 二选一 | 已加「校正图 / 原图」分段切换，对应第十节“查看原始名片” |
| 确认页两个「取消」 | 导航栏并排两个取消 | `ScanFlowView` 与 `CardFormView` 各加了一个 | review 阶段隐藏前者 |
| 列表缩略图裁字 | “Dr. David Chen”被裁成“r. David Chen” | 64×40 缩略框用 `scaledToFill`，名片宽高比约 1.76 | 改为 `scaledToFit` + 底色 + 描边 |
| 模拟拍摄入口 | 早期扫描页有「模拟拍摄（内置测试名片）」 | 该入口只用于演示，不属于 7.2 的真实拍摄路径，且会让 T04 看起来“已通过” | 已删除该入口与内置示例图资源；UI 测试改走「相册导入」，真机拍摄单独列为待验证 |

## 2026-11-07 复验补记

| 项 | 现象 | 原因 | 处置 |
| --- | --- | --- | --- |
| UI 测试误报「没有识别到文字」 | 全量 UI 测试在 18.1 模拟器上全部卡在 OCR 之后 | 本机同时有 iPhone 16 Pro / 18.1 与 / 18.3；测试名片被注入 18.3，测试却跑在 18.1，照片选择器点到了系统示例风景照 | 新增 `scripts/resolve_simulator.sh` 统一解析 UDID；`seed_simulator_photos.sh`、`ui_golden_test.sh`、`record_demo.sh` 全部改用 UDID；复跑后 UI 用例恢复通过 |
| 工具链变化 | 项目最初记录为 Xcode 16.0 / iOS 18.0 | 复验机器已升级到 Xcode 26.0.1 / iOS 18.1 | 全量测试在 26.0.1 / 18.1 上重跑；文档与报告统一写“开发期 + 复验期”两套环境 |

## 2026-12-25 作业 2（Update）修订补记

针对三份匿名同伴审核反馈（`2451316-同伴审核报告.docx`、`2453201_石钫宇_CamCard同行审核.pdf`、`2453201项目运行测试与完成情况评价.docx`），详见 [feedback-resolution.md](feedback-resolution.md)：

| 编号 | 原差异 | 处置与最新状态 |
| :---: | :--- | :--- |
| **F1** | 导出 VCF 分享面板空白、缺少字段核对与系统通讯录映射 | 已定位 SwiftUI `.sheet(isPresented:)` 捕获空 `shareItems` 竞态，改为 `.sheet(item:)` + `VCFActivityItemSource`（含 `UTType.vCard` 与 `LPLinkMetadata`）+ 新增 `ExportPreviewSheet` 逐字段核对页 + `CNContactViewController` 系统通讯录预览/保存。`VCFServiceTests`（3/3）与 `testC_ExportVCFShareSheet`（断言非空操作项）均在 CI run `51809100232` 通过。 |
| **F2** | 校正只做透视拉正，不做 90°/180°/270° 自动/手动旋转 | 已在 `ImageCorrectionService` 新增 `rotate` 与 `autoOrient`，在 `CropEditorView` 新增左右 90° 旋转按钮。`ImageCorrectionOrientationTests` 实测 90°/180°/270° 旋转图自动摆正并恢复 `David Chen`。 |
| **F3** | 空姓名静默保存并回退占位名「未命名名片」 | `CardFormView` 已阻止全空保存并在仅姓名为空时弹二次确认；`BusinessCard.displayName` 改为 `name → company → primaryPhone → primaryEmail → 未命名名片`。 |
| **F4** | 暗底/强透视/模糊/低分辨率 OCR 误差及缺低置信提示 | `OCRService` / `OCREval` 新增透视拉正与 Core Image 多通道预处理，`FieldParser` 补齐 `technolog` 词干，`CardFormView` 增加低置信行（`< 0.75`）提示条。`OCREval` 提升至 **156/163（95.7%，0 虚构）**，`card_13_dark_bg` 与 `card_18_perspective` 均为满分。 |
| **F5** | 无真机相机权限/参考端对照未完成 | 补齐 `CameraPermissionState` 全分支单测与仓库内 `docs/` 规格文档；参考端 CamCard（锁定 iOS 8.65.0）实机逐页对照与真机拍摄仍如实登记为未验证边界。 |
