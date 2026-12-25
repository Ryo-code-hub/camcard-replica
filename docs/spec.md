# Spec：名片数字化与联系人管理（功能切片）

> 状态：v2.0（依据课程作业 2 三份同伴审核反馈按 SDD 修订，追踪表见 [feedback-resolution.md](feedback-resolution.md)）。课程作业 1/2，CamCard 黑盒复刻。

## 1. 范围

功能闭环：名片夹首页 → 拍摄/导入 → 名片区域检测 → 透视/方向校正 → OCR → 字段结构化 → 人工校正 → 保存 → 详情 → 搜索/标签 → 持久化 → 导出。

不在范围：登录/会员/云同步/CRM/数字名片等（见作业第十五节）。

## 2. 参考环境

### 2.1 复刻端（本仓库，已实测）

| 项 | 值 |
| --- | --- |
| 开发期环境 | Xcode 16.0 (16A242d) / iPhone 16 Pro / iOS 18.0 |
| 交付前复验环境 | macOS 26.0.1、Xcode 26.0.1 (17A400)、iPhone 16 Pro / iOS 18.1 模拟器 |
| 部署目标 | iOS 17.0（编译期最低版本；本轮没有保留 iOS 17 运行时，未做运行时复验） |
| App 语言 | 简体中文 |
| 登录状态 | 无账号体系（不在作业范围内） |
| 构建方式 | XcodeGen 生成工程 + `xcodebuild test` |
| 设备选择 | `scripts/resolve_simulator.sh` 解析唯一 UDID，避免同名模拟器串台 |

### 2.2 参考端（CamCard，需在真机上观察）

| 项 | 值 |
| --- | --- |
| 参考 App | 名片全能王（CamCard）iOS |
| 参考版本 | **待补**：iPhone 上 App Store 页面显示的版本号 |
| iOS 版本 | **待补**：观察用 iPhone 的系统版本 |
| 机型 | **待补** |
| 登录/未登录 | **待补** |
| 观察方式 | 借 iPhone 截图/录屏 + 流程记录（截图存 `附件/02-测试产物/reference/`；安装步骤见 `device-test-guide.md`） |
| 当前状态 | **尚未完成**：没有装有 CamCard 的 iPhone，参考端截图、逐页对比、同批名片识别结果对比均未开始 |

> 第六节要求“整个 6 周作业以锁定版本为准”。上表三项「待补」必须在 Week 1 结束前补齐，
> 否则无法证明“同一版本下逐页对比”。补齐后本节即为锁定依据，后续 CamCard 升级不跟随。
> 在此之前，报告只对复刻端的可观察行为给出证据，不声称已完成与参考 App 的等价对比。


## 3. 数据模型（BusinessCard）

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| id | UUID | 主键 |
| name / company / jobTitle | String | 允许空串 |
| mobiles / phones / faxes | [String] | 多值电话，分类保存 |
| emails | [String] | 多值邮箱 |
| website / address | String | 可为空 |
| tags | [String] | 标签 |
| notes | String | 备注 |
| originalImageFileName / processedImageFileName | String? | Documents 下图片名 |
| rawOCRText | String | OCR 原始文本（证据链） |
| createdAt / updatedAt | Date | 时间戳 |

## 4. 状态机（扫描流程）

    capture → processing(detect → correct → ocr → parse) → review → save → list
                ↘ error（可重试/重拍/取消）

## 5. 页面清单

| 页面 | 关键行为 | 对应测试 |
| --- | --- | --- |
| 名片夹首页 | 列表/空态/搜索/标签筛选/扫描入口/删除 | T01 T02 T15 T16 T17 |
| 扫描页（相机/导入） | 现场拍摄/相册导入/取消/重拍；相机权限状态机（`CameraPermissionState`）完整覆盖；无摄像头时拍摄禁用 | T02 T03 T04 T05 |
| 检测/校正页 | 显示检测区域/自动裁剪/透视校正/**手动左右 90° 旋转 + 自动 90°/180°/270° 方向摆正**/确认/重拍 | T06 |
| 识别中 | 进度、**Core Image 低分辨率放大/锐化多通道预处理**与失败重试 | T07 |
| 字段确认页 | 8 字段可编辑/多值电话/多邮箱/标签/备注/**低置信行核对提示条**/全空阻止保存 & 空姓名二次确认 | T08–T12 |
| 详情页 | 查看原图/校正图（可切换）/字段/编辑/删除/拨号/邮件/网址/**导出前逐字段核对 + vCard 原文预览 + 系统通讯录核对保存 + `.sheet(item:)` 非空分享** | T13 T14 T19 |

## 6. 判定规则（字段解析）

- 只允许从 OCR 文本中抽取，不得虚构原图不存在的信息（T09）。
- 电话分类：Mobile/手机/Cell 或中国手机号段 → mobiles；Tel/Office/座机 → phones；Fax/传真 → faxes（T10）。
- 姓名：优先顶部行，排除公司/职位/地址关键词，去掉 Dr./Mr./教授等称谓（Dr. David Chen → David Chen）。
  字段标签只在**行首**成立（`Tel: ...`），不能在整行里做包含匹配——
  否则 `Maya Patel` 会因为 `Patel` 含 `tel` 被当成电话行丢掉。
- 公司：命中公司/学校/机构关键词的行；多个时优先“大学/公司/Inc”等强后缀。
  中文职称行即使只有 2–4 个字（`副总经理`、`项目经理`）也必须按职位处理，不能因为形似姓名被跳过。
- 地址：命中**强地址特征**（省/市/区/县/镇/村/路/街/巷/号/大厦/广场/园区/开发区/街道）的行，相邻行合并。
  单字「室/楼/层/栋/座」和城市名不单独构成地址——
  `比目鱼设计工作室`、`中国国际商业银行 上海分行` 都是公司名。
- 网址：顶层域按长到短匹配（`orangestar.media` 不能被截成 `orangestar.me`）。
- 方向与预处理（v2.0）：`ImageCorrectionService.autoOrient` 在 0° 文本可读性不足时自动评估 90°/180°/270° 择优旋转；`CropEditorView` 提供手动左右旋转 90° 按钮。`OCRService` 在低分辨率（短边 < 1000 px）或首轮低置信/少行时启用 Core Image 放大、对比度增强与锐化二轮识别并择优返回；`CardFormView` 对置信度 < 0.75 的识别行提示重点核对。
- 空姓名与导出（v2.0）：全空名片禁止保存；仅姓名为空时弹确认框（「去填写」/「仍要保存」）；`BusinessCard.displayName` 回退顺序为 `name → company → primaryPhone → primaryEmail → 未命名名片`。导出统一先进入 `ExportPreviewSheet` 核对映射字段与 vCard 3.0 原文，支持 `.sheet(item:)` + `VCFActivityItemSource`（含 `UTType.vCard` 与 `LPLinkMetadata`）分享文件、通过 `CNContactViewController` 在系统通讯录中核对/保存，以及一键复制 vCard 文本。
- 相机权限状态机（v2.0）：由纯值类型 `CameraPermissionState` 统一映射 `cameraAvailable` + `AVAuthorizationStatus` 到可拍摄/请求授权/提示改用相册三类行为，支持无真机环境单元测试验证全部状态分支。

## 7. 验收

见 `test-plan.md`（T01–T20）。
