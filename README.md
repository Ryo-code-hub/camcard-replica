# CamCard Replica（名片全能王功能切片复刻）

![iOS CI](https://github.com/Ryo-code-hub/camcard-replica/actions/workflows/ios.yml/badge.svg)

《移动应用开发》课程作业 1 / 作业 2（Update）：基于 SDD v2.0 的“名片数字化与联系人管理”功能切片复刻与同伴审核反馈修订。
技术栈：SwiftUI + MVVM + Vision（OCR / 矩形检测 / 方向评估）+ Core Image（透视校正 / 预处理），本地 JSON 持久化，VCF/vCard 导出与 `Contacts` 系统通讯录集成。

## 当前状态（2026-12-25，作业 2 修订）

| 模块 | 状态 | 证据 |
| --- | --- | --- |
| Core：模型 / 字段解析 / 仓库 / VCF | ✅ 通过 | `swift test` **42 / 42** 通过（run `51809100232`） |
| App 单元测试（含自动旋转、VCF/CNContact、相机权限状态机） | ✅ 通过 | `CamCardReplicaTests` **21 / 21** 通过（run `51809100232`） |
| OCR + 字段解析准确率（含透视检测与多通道预处理） | ✅ 通过 | 30 张合成名片 **156 / 163（95.7%）**，虚构 **0**（`card_13`/`card_18` 满分） |
| 导出 VCF 与系统通讯录（F1 / T19） | ✅ 已修复 | 新增 `ExportPreviewSheet` + `.sheet(item:)` + `VCFActivityItemSource` + `CNContactViewController`；`VCFServiceTests`(3/3) 与 `testC_ExportVCFShareSheet` 实测通过 |
| UI 端到端测试 | ⚠️ 复跑排队中 | `51809100232` 通过 5/8（含 `testC` 分享面板非空断言）；`b24cd11` 已修复 iOS 26 定位与 PNG 上传过滤，等待 macOS runner 队列 |
| iPhone 真机安装与页面采集（作业 1 基线） | 通过 | iPhone XR / iOS 18.7.9；9 张截图、约 54 秒录屏 |
| UI Golden Test（作业 1 基线） | 通过（模拟器） | 5 张基线；2026-11-07 复跑差异 0.0000 |

> 作业 2 核心验证环境：GitHub Actions `macos-latest`、`Xcode 26.6` / `Apple Swift 6.3.3` / Simulator `8060E8D6-ADAF-40E7-B4A5-AB3667C76B6F`（run `51809100232`）。
> 反馈追踪总表见 [docs/feedback-resolution.md](docs/feedback-resolution.md)。

## 仓库结构

| 目录 | 说明 |
| --- | --- |
| `App/` | iOS App 源码（SwiftUI 视图、服务、ViewModel、资源） |
| `Core/` | 纯 Foundation 的 Swift Package：模型、字段解析、存储、VCF、单元测试与 OCR 评测 CLI |
| `Tests/` | App 单元测试与 UI 端到端测试 |
| `sample_data/` | 30 张合成测试名片与 Ground Truth |
| `scripts/` | 工程生成、机房验收、模拟器 UDID 解析、测试名片注入 |
| `project.yml` | XcodeGen 工程描述 |
| `.github/` | GitHub Actions：Core 测试、OCR 评测、模拟器构建、App 单元与 UI 测试及截图导出 |
| `docs/` | SDD v2.0 规格文档（`spec.md`、`feedback-resolution.md`、`test-plan.md`、`difference-analysis.md`、`ocr-eval-baseline.md`） |

> 评测产物、UI 基线与演示视频同步保存在工作区 `附件/` 目录。

## Mac 机房快速开始

```bash
git clone https://github.com/Ryo-code-hub/camcard-replica.git
cd camcard-replica
bash scripts/lab_setup.sh        # 安装 xcodegen（如未安装）并生成 Xcode 工程
open CamCardReplica.xcodeproj    # 选择 iPhone 16 模拟器运行
```

## 模拟器说明

扫描页提供“现场拍摄”与“相册导入”两个入口。iOS 模拟器没有摄像头，“现场拍摄”会禁用并置灰，只保留“相册导入”。
验证识别效果时，先将测试名片加入模拟器照片库：

```bash
UDID="$(bash scripts/resolve_simulator.sh 'iPhone 16 Pro' 18.1)"
xcrun simctl addmedia "$UDID" sample_data/cards/card_01_en.png
```

UI 测试同样走相册导入路径，执行前先运行 `bash scripts/seed_simulator_photos.sh "$UDID"`。

## 测试映射

Reference Test Suite T01–T20 与作业 2 同伴审核反馈追踪见 [docs/test-plan.md](docs/test-plan.md) 和 [docs/feedback-resolution.md](docs/feedback-resolution.md)。
确定性用例以 XCTest 落地在 `Core/Tests` 与 `Tests/AppTests`；UI 端到端用例位于 `Tests/AppUITests`。

## 已知限制

- 参考端 CamCard（课程锁定 iOS 8.65.0）未在真机安装观察，逐页 UI 对比与同批名片双端识别结果对比尚未完成。
- 相机权限允许/拒绝已补齐纯逻辑状态机单测（`CameraPermissionState`），真机系统弹窗与真实拍摄（T03/T04）仍未纳入采集。
- `card_19_blurry`（模糊）与 `card_20_lowres`（低分辨率）属成像质量物理边界；核对页已通过低置信提示条引导用户人工核对。
