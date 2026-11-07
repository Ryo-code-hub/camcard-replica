# CamCard Replica（名片全能王功能切片复刻）

![iOS CI](https://github.com/Ryo-code-hub/camcard-replica/actions/workflows/ios.yml/badge.svg)

《移动应用开发》课程作业 1：基于 SDD 的“名片数字化与联系人管理”功能切片复刻。
技术栈：SwiftUI + MVVM + Vision（OCR / 矩形检测）+ Core Image（透视校正），本地 JSON 持久化，VCF/vCard 导出。

## 当前状态（2026-11-07 复验）

| 模块 | 状态 | 证据 |
| --- | --- | --- |
| Core：模型/字段解析/仓库/VCF | ✅ | `swift test` 41 通过 |
| iOS App：列表/扫描/检测确认/OCR/校正/保存/详情/编辑/搜索/标签/VCF | ✅ 可构建 | App 单元测试 16 通过 + UI 端到端 8 通过 |
| OCR + 字段解析准确率 | ✅ | 30 张合成名片 163 字段断言 155 正确（95.1%），虚构 0 |
| 模拟器实测截图 | ✅ | `附件/02-测试产物/screenshots_uitest/`（20 张，含删除确认框） |
| UI Golden Test | ✅ | `附件/03-UI基线/` 5 张基线；2026-11-07 复跑差异 0.0000 |
| 演示视频 | ✅ | `附件/02-测试产物/demo.mp4`（`附件/04-脚本/record_demo.sh` 可重录） |

> 复验环境：macOS 26.0.1 / Xcode 26.0.1 (17A400) / iPhone 16 Pro · iOS 18.1 模拟器。
> 合计 **65 个自动化测试**（Core 41 + App 单元 16 + UI 8）全绿。

## 仓库结构

| 目录 | 说明 |
| --- | --- |
| App/ | iOS App 源码（SwiftUI 视图、服务、ViewModel、资源） |
| Core/ | 纯 Foundation 的 Swift Package：模型、字段解析、存储、VCF + 单元测试 + OCR 评测 CLI |
| Tests/ | App 单元测试与 UI 端到端测试 |
| sample_data/ | 30 张合成测试名片 + Ground Truth（App 测试与 OCR 评测的依赖数据） |
| scripts/ | 工程生成、机房验收、模拟器安装脚本 |
| project.yml | XcodeGen 工程描述（CI 与 Mac 机房都用它生成 Xcode 工程） |
| .github/ | GitHub Actions：Core 测试 / 模拟器构建 / App 测试 / OCR 评测 |

> 规格文档、评测产物、UI 基线与「生成文档/视频/提交包」的脚本不在本仓库内，
> 统一放在工作区的 `附件/` 下：`01-文档`、`02-测试产物`、`03-UI基线`、`04-脚本`。

## 本地（Windows）开发

Windows 上做编码、文档与纯逻辑测试；iOS 编译/运行交给 GitHub Actions 或 Mac 机房。

    # 纯逻辑单元测试（需 Swift for Windows，可选）
    swift test --package-path Core

## Mac 机房快速开始

    git clone https://github.com/Ryo-code-hub/camcard-replica.git
    cd camcard-replica
    bash scripts/lab_setup.sh        # 下载 xcodegen（如未安装）+ 生成 Xcode 工程
    open CamCardReplica.xcodeproj    # 选 iPhone 16 模拟器，Run

更完整的机房流程见 `附件/01-文档/lab-workflow.md`（含模拟器注入测试名片、截图、录屏命令）。

## CI（GitHub Actions，公开仓库免费 macOS 分钟）

- core-tests：swift test（CardCore）
- simulator-build：XcodeGen + xcodebuild 构建 iOS 模拟器 App
- app-tests：xcodebuild test（CardDraft / AppStore 单元测试）
- ocr-eval：Vision OCR + FieldParser 对合成名片集评测，输出字段准确率与虚构字段数

## 模拟器说明

扫描页提供两个入口：**现场拍摄**（系统相机）与**相册导入**（系统照片选择器）。

iOS 模拟器没有摄像头，「现场拍摄」会禁用并置灰，只保留「相册导入」。
模拟器上验证识别效果的做法是把测试名片放进「照片」再导入：

    # 同名模拟器可能有多个版本，先解析 UDID，避免「注入到 18.3、测试跑在 18.1」
    UDID="$(bash scripts/resolve_simulator.sh 'iPhone 16 Pro' 18.1)"
    xcrun simctl addmedia "$UDID" sample_data/cards/card_01_en.png

UI 测试同样走相册导入路径，跑测试前先执行 `bash scripts/seed_simulator_photos.sh "$UDID"`（CI 已内置该步骤）。

## 测试映射（Reference Test Suite T01–T20）

见 `附件/01-文档/test-plan.md`；确定性用例尽量以 XCTest 落地在 Core/Tests、Tests/AppTests。
