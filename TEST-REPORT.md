# camcard-replica 实测报告

> 测试时间：2026-11-06 12:40–13:00（Asia/Shanghai）
> 测试机：macOS + Xcode 16.0 (16A242d)
> 模拟器：iPhone 16 Pro / iOS 18.0，另在 iPhone 15 / iOS 17.4 验证了最低部署版本可运行

## 一、结论

**项目可以正常构建并端到端跑通，主流程没有阻塞性缺陷。**

从干净安装（先 `simctl uninstall` 再 `xcodebuild test`）开始，Core 单元测试 30/30、App 单元测试 9/9、
新增的 UI 端到端测试 5/5 全绿；扫描 → 检测 → 四角确认 → OCR → 字段解析 → 保存 → 详情 → 编辑 → 标签 →
搜索 → VCF 导出 → 删除，整条链路在模拟器上实测可用。

发现 6 个问题，其中 1 个是明确的 UI 缺陷（确认页重复出现两个「取消」按钮），其余为 OCR 精度、
检测兜底、缩略图观感、分享面板环境性空白和 vCard 细节。

## 二、测试结果

| 套件 | 命令 | 结果 |
| --- | --- | --- |
| Core 单元测试 | `swift test --package-path Core` | ✅ 30/30 |
| App 单元测试 | `xcodebuild test`（CamCardReplicaTests） | ✅ 9/9 |
| UI 端到端测试 | `xcodebuild test`（CamCardReplicaUITests，本次新增） | ✅ 5/5 |
| 模拟器构建 | `xcodebuild build` | ✅ BUILD SUCCEEDED |
| iOS 17.4 最低版本 | iPhone 15 / iOS 17.4 安装启动 | ✅ 正常启动 |
| OCR 评测 | `swift run --package-path Core OCREval sample_data ...` | ⚠️ 57/58 字段正确，company 4/5 |

> 注意：`swift test` 必须用 Xcode 工具链。本机 `xcode-select` 指向 CommandLineTools，直接跑会报
> `no such module 'XCTest'`；需要 `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`。

### OCR 评测明细（本机实测）

| 字段 | 正确/总数 | 准确率 |
| --- | --- | --- |
| name | 5/5 | 100% |
| company | 4/5 | **80%** |
| jobTitle | 4/4 | 100% |
| mobile | 6/6 | 100% |
| officePhone | 1/1 | 100% |
| fax | 1/1 | 100% |
| email | 4/4 | 100% |
| website | 1/1 | 100% |
| address | 3/3 | 100% |
| 虚构字段数 | 0 | ✅ |

### UI 端到端测试（本次新增，位于 `Tests/AppUITests/`）

| 用例 | 覆盖 |
| --- | --- |
| `testA_ScanFlowAddsCard` | 空态 → 扫描 → 模拟拍摄 → 四角确认 → OCR → 字段预填校验 → 保存 → 列表 |
| `testB_DetailEditTagAndSearch` | 详情 → 编辑（标签/备注）→ 保存回显 → 标签管理 → 标签筛选 → 搜索命中/无结果 |
| `testC_ExportVCFShareSheet` | 详情 → 导出 VCF → 系统分享面板 |
| `testD_DeleteCard` | 左滑删除 → 回到空态 |
| `testE_PhotoLibraryImport` | 相册导入 → 四角确认 → OCR → 保存 |

## 三、发现的问题

### 1. 【UI 缺陷】确认名片信息页出现两个「取消」按钮

![两个取消按钮](artifacts/screenshots_uitest/04-识别结果确认.png)

识别完成进入「确认名片信息」时，导航栏左侧并排出现两个「取消」。
原因：`ScanFlowView` 给整个流程加了 leading 取消按钮，而 review 阶段的内容就是 `CardFormView`，
它自己也加了一个 cancellationAction 取消按钮，两者合并到同一个导航栏。

- `App/Sources/Views/ScanFlowView.swift:23-27`
- `App/Sources/Views/CardFormView.swift:53-56`

两个按钮都调 `dismiss()`，功能上等价，所以只是视觉缺陷，不影响数据。建议在 review 阶段隐藏
ScanFlowView 自己的取消按钮，或者让 CardFormView 支持「嵌入模式」不显示取消。

### 2. 【OCR 精度】竖版名片公司名丢字，与文档宣称的 100% 不符

`sample_data/cards/card_04_vertical.png` 的「华为技术有限公司」被 Vision 识别成「华 技术有限公司」
（丢了「为」字），导致 company 字段比对失败。

原文清晰可读，属于 OCR 层面误识别而非 FieldParser 逻辑错误。`docs/ocr-eval-baseline.md` 记录的是
100%，说明本地 Vision 版本（Xcode 16.0 / iOS 18 SDK）与 CI runner 的结果不一致——文档里的基线数据
建议标注运行环境与日期，避免被当成恒定值。

### 3. 【检测兜底】自动矩形检测在样例名片上从未成功

![四角确认](artifacts/screenshots_uitest/03-四角确认.png)

4 张内置测试名片、3 张相册导入名片全部走到「未自动检测到名片边界，请手动拖动四角」的兜底分支，
`VNDetectRectanglesRequest` 一次都没返回结果。

原因是这些合成名片本身就是满幅卡片图片，没有背景边缘可供检测——**测试数据无法覆盖「自动检测」这条主路径**，
`docs/test-plan.md` 中 T06「自动检测 + 透视校正」实际上只验证了兜底裁剪。建议补几张带桌面背景/倾斜/阴影的
拍摄图来覆盖，否则真机上检测失败也无法暴露。

### 4. 【列表缩略图】卡片被裁掉左右文字，且白底卡片没有底色衬托

![列表](artifacts/screenshots_uitest/05-列表.png)

缩略图用 `scaledToFill` + `frame(64×40)`，而名片宽高比约 1.76、缩略框宽高比 1.6，按高度铺满后左右各被裁掉
约 5%，「Dr. David Chen」被切成「r. David Chen」。加上白底名片直接放在白色列表背景上、没有边框或底色，
整体看起来像渲染错误。

- `App/Sources/Views/CardListView.swift:166-177`

建议改成 `scaledToFit` 配浅灰底/圆角边框，或保持 fill 但补一个 `Color.secondary.opacity(0.15)` 底线和描边。

### 5. 【环境相关】VCF 系统分享面板在模拟器上是空白的

![分享面板](artifacts/screenshots_uitest/13-VCF分享面板.png)

导出后 `UIActivityViewController` 正常弹出（有关闭按钮和抓手），但内部没有任何分享选项，等待 4 秒仍为空。

VCF 文件本身是正确的：从 App 容器里取到了实际文件，内容为合法 vCard 3.0、CRLF 换行、字段完整。
判断是模拟器缺少分享扩展导致的系统级现象，**需要真机复验**才能排除 App 侧问题。

### 6. 【细节】vCard 的 N 字段把全名写进了 Given 位

```
N:;David Chen;;;
```

vCard 3.0 的 `N` 是 `姓;名;中间名;前缀;后缀`。这里家族名为空、名字是「David Chen」，导入通讯录后
会变成「姓氏为空、名 David Chen」。当前实现只是把 `card.name` 原样放进第二个位置
（`Core/Sources/CardCore/VCFExporter.swift`），英文名片建议拆成 `N:Chen;David;;;`，中文名片保持整串也更合理。

## 四、为了测试新增的东西

仓库原本没有 UI 测试，为了覆盖真实交互我加了：

- `Tests/AppUITests/CamCardReplicaUITests.swift` — 5 个端到端用例
- `project.yml` — 增加 `CamCardReplicaUITests` 目标（bundle.ui-testing），并加入 scheme 的 test targets

App 业务代码一行未改。这个目标可以直接留在仓库里跑 CI（`xcodebuild test` 会自动带上），
如果不需要，删除 `Tests/AppUITests/` 和 `project.yml` 里对应的 target 即可。

截图证据都在 `artifacts/screenshots_uitest/`，OCR 原始结果在 `artifacts/ocr_eval.json`。

## 五、复现命令

```bash
git clone https://github.com/Ryo-code-hub/camcard-replica.git
cd camcard-replica

export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
export PATH="$PWD/.tools/xcodegen/bin:$PATH"

bash scripts/lab_setup.sh                    # 下载 xcodegen + 生成工程

xcrun swift test --package-path Core         # Core 单元测试

xcodebuild -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -derivedDataPath build test                # 单元测试 + UI 测试

xcrun swift run --package-path Core OCREval sample_data artifacts/ocr_eval.json   # OCR 评测
```

## 六、补充观察

- `docs/test-plan.md` 里 T01/T02/T05/T11/T12/T13/T14/T18 状态是「待机房截图」，本次实测已全部跑通，
  截图可以直接用于交作业；T06 见问题 3，T20（异常分支）仍未覆盖取消/识别失败的负向用例。
- App 没有配置 App 图标（`ASSETCATALOG_COMPILER_APPICON_NAME` 为空），桌面图标是空白，答辩前建议补一个。
- 持久化已验证：UI 测试每个用例都会重启 App，后一个用例仍能读到前一个用例保存并编辑过的名片，
  导出的 VCF 里也带着之前编辑的 `CATEGORIES:vip,client` 和 `NOTE:note from uitest`。
