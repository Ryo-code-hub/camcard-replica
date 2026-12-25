# CamCard Replica（名片全能王功能切片复刻）

![iOS CI](https://github.com/Ryo-code-hub/camcard-replica/actions/workflows/ios.yml/badge.svg)

《移动应用开发》课程作业 1：基于 SDD 的“名片数字化与联系人管理”功能切片复刻。
技术栈：SwiftUI + MVVM + Vision（OCR / 矩形检测）+ Core Image（透视校正），本地 JSON 持久化，VCF/vCard 导出。

## 当前状态（2026-11-07）

| 模块 | 状态 | 证据 |
| --- | --- | --- |
| Core：模型 / 字段解析 / 仓库 / VCF | 通过 | `swift test` 41 通过 |
| iOS App：列表 / 扫描 / 检测确认 / OCR / 校正 / 保存 / 详情 / 编辑 / 搜索 / 标签 / VCF | 通过 | App 单元测试 16 通过 + UI 端到端 8 通过 |
| OCR + 字段解析准确率 | 通过 | 30 张合成名片、163 个字段断言，155 正确（95.1%），虚构 0 |
| iPhone 真机安装与页面采集 | 通过 | iPhone XR / iOS 18.7.9；9 张截图、约 54 秒录屏（见提交包 `02-测试产物/`） |
| UI Golden Test | 通过（模拟器） | 5 张基线；2026-11-07 复跑差异 0.0000 |
| 导出 VCF 后的系统分享 | 部分通过 | VCF 内容正确；iPhone XR / iOS 18.7.9 系统分享面板空白 |

> 自动回归环境：macOS 26.0.1 / Xcode 26.0.1 (17A400) / iPhone 16 Pro · iOS 18.1 模拟器；
> 合计 **65 个自动化测试**（Core 41 + App 单元 16 + UI 8）通过。
> 真机环境：iPhone XR（iPhone11,8）/ iOS 18.7.9；App 0.1.0。

## 仓库结构

| 目录 | 说明 |
| --- | --- |
| `App/` | iOS App 源码（SwiftUI 视图、服务、ViewModel、资源） |
| `Core/` | 纯 Foundation 的 Swift Package：模型、字段解析、存储、VCF、单元测试与 OCR 评测 CLI |
| `Tests/` | App 单元测试与 UI 端到端测试 |
| `sample_data/` | 30 张合成测试名片与 Ground Truth |
| `scripts/` | 工程生成、机房验收、模拟器 UDID 解析、测试名片注入 |
| `project.yml` | XcodeGen 工程描述 |
| `.github/` | GitHub Actions：Core 测试、模拟器构建、App 测试、OCR 评测 |

> 作业规格、评测产物、UI 基线与演示视频随提交包提供，不在本仓库内。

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

Reference Test Suite T01–T20 的逐条证据、未覆盖项与真机采集记录见提交包 `01-文档/test-plan.md`。
确定性用例以 XCTest 落地在 `Core/Tests` 与 `Tests/AppTests`；UI 端到端用例位于 `Tests/AppUITests`。

## 已知限制

- 参考端 CamCard 未安装、未观察，逐页 UI 对比与同批名片识别结果对比未完成。
- 相机权限允许/拒绝与真实拍摄（T03/T04）未纳入本次真机采集，不能记为通过。
- 导出 VCF 后，iPhone XR / iOS 18.7.9 的系统分享面板仅显示标题栏，未加载分享项（T19 部分通过）。
