# 文档索引（SDD 归档）

> 本目录是作业 1 的规格与证据归档。代码在仓库根目录（`App/`、`Core/`），
> 结论与数据都落在下面的文档里，每份都能追溯到一个作业章节。

## 材料清单

| 文件 | 内容 | 对应要求 | 最近更新 |
| --- | --- | --- | --- |
| `spec.md` | 功能范围、参考环境、BusinessCard Schema、扫描状态机、页面清单、字段判定规则 | Week 1「spec.md / 页面清单 / 状态清单 / Schema」 | 2026-11-06 |
| `test-plan.md` | Reference Test Suite T01–T20 的逐条验收证据与未覆盖项说明 | §十七、Week 1 / Week 6 | 2026-11-06 |
| `ocr-eval-baseline.md` | 30 张合成名片的字段级准确率、分场景准确率、错误分析 | §五、§十四、Week 6「OCR 错误分析」 | 2026-11-06 |
| `difference-analysis.md` | 复刻实现与参考 App 的可观察差异、原因与处置 | §一（Difference Analysis 环节） | 2026-11-06 |
| `ai-collaboration-log.md` | AI 协作过程记录（提示词要点 / AI 产出 / 人工验证） | §十六、Week 6「AI 协作记录」 | 2026-11-06 |
| `lab-workflow.md` | Mac 机房与模拟器操作清单 | 工程实施支持材料 | 2026-11-03 |

## 证据位置

| 类型 | 位置 |
| --- | --- |
| 单元测试 | `Core/Tests/`（41 个）、`Tests/AppTests/`（16 个） |
| UI 端到端测试 | `Tests/AppUITests/`（8 个，含演示走查） |
| UI 快照基线 | `golden/`（UI Golden Test 的 5 张基线） |
| 实测截图 | `artifacts/screenshots_uitest/`（19 张） |
| 评测结果 | `artifacts/ocr_eval_30.json` / `.md` |
| 演示视频 | `artifacts/demo.mp4` |

## 版本记录

| 日期 | 变更 |
| --- | --- |
| 2026-11-03 | 初版：模型 / 字段解析 / 仓库 / VCF + SwiftUI 骨架 + CI；6 张测试名片 |
| 2026-11-06 | 测试集扩到 30 张（覆盖 7.3 八种拍摄场景）；解析器修复 7 处规则缺陷；补 T06/T20/T03 验收；修复 4 个 UI/导出缺陷；补齐 spec / test-plan / 评测基线 / 差异分析 |

## 复现入口

```bash
# 单元测试
swift test --package-path Core
xcodebuild -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16 Pro' test

# OCR / 字段解析评测
swift run --package-path Core OCREval sample_data artifacts/ocr_eval.json

# UI Golden Test（截图回归）
./scripts/ui_golden_test.sh            # 比对
./scripts/ui_golden_test.sh --record   # 界面有意变更后重新记录基线

# 演示视频
./scripts/record_demo.sh
```

> 注意：本机 `xcode-select` 若指向 CommandLineTools，`swift test` 会报
> `no such module 'XCTest'`，需要 `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`。
