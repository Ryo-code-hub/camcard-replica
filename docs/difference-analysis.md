# 差异分析（Difference Analysis）

> 本文件逐项记录“复刻实现 vs 参考 App”的可观察差异、原因与处置。

## 平台差异（模拟器 vs 真机）

| 差异 | 原因 | 处置 |
| --- | --- | --- |
| 相机取景/拍摄在模拟器不可用 | iOS 模拟器无摄像头 | 模拟器用 MockCamera（内置测试名片模拟拍摄）；真机走系统 UIImagePickerController |
| 相机权限弹窗只在真机出现 | 模拟器无相机硬件 | requestCamera 用 AVCaptureDevice.authorizationStatus 分支；模拟器提示改用相册导入 |
| CamCard iOS 无法在模拟器安装 | 模拟器无 App Store | Week1 用借来的 iPhone 做黑盒观察，截图留档 |

## 实现差异（待机房实测补充）

| 项 | 参考行为（待观察确认） | 当前实现 | 备注 |
| --- | --- | --- | --- |
| 名片边界检测 | CamCard 自动检测并显示框 | Vision VNDetectRectanglesRequest + CropEditorView 四角手动调整 | 失败时兜底内缩裁剪并提示 |
| OCR | CamCard 自带 OCR | Apple Vision（中英） | 概率性：见 docs/ocr-eval-baseline.md |
| 字段抽取 | CamCard 结构化 | 规则式 FieldParser（不虚构字段） | 准确率见 CI ocr-eval |
| 导出 | 联系人/VCF | VCF 文件 + 系统分享 | 未实现写系统联系人（作业允许二选一） |
| UI | CamCard 视觉 | 系统风格 SwiftUI 简化版 | 待逐页对比截图 |

## 后续

- 30–50 张测试名片的字段级准确率与错误分析（当前 30 张 95.1%，见 docs/ocr-eval-baseline.md）
- UI 截图逐页对比（机房模拟器）
- 真机相机路径补充验证（若能借到 iPhone）

## 本轮（2026-11-06）补记

| 项 | 现象 | 原因 | 处置 |
| --- | --- | --- | --- |
| 相册权限拒绝 | 找不到“相册权限拒绝”这条路径 | 实现用 `PhotosPicker`(PHPicker)，它是**跨进程选择器，不需要相册权限**，用户只授权所选的那几张 | 属于实现选择带来的合理差异，写进本表；若要复刻“相册权限拒绝”，需改用 `UIImagePickerController(.photoLibrary)` 或 `PHPhotoLibrary` 主动申请权限 |
| 系统分享面板空白 | 导出 VCF 后 `UIActivityViewController` 弹出但没有任何分享选项 | 模拟器未配置分享扩展 | 待真机复验；已确认 VCF 文件本身合法（从 App 容器取出核对过） |
| 平铺名片无法自动检测 | 6 张满幅平铺名片全部走“未检测到边界”兜底 | 平铺图没有背景边缘，`VNDetectRectanglesRequest` 无从检测 | 新增 9 张带桌面背景/倾斜/透视的拍摄图（card_11–18、21），自动检测路径已可稳定命中（T06） |
| 详情页看不到原图 | 只显示校正图 | 早期实现用 `processed ?? original` 二选一 | 已加「校正图 / 原图」分段切换，对应第十节“查看原始名片” |
| 确认页两个「取消」 | 导航栏并排两个取消 | `ScanFlowView` 与 `CardFormView` 各加了一个 | review 阶段隐藏前者 |
| 列表缩略图裁字 | “Dr. David Chen”被裁成“r. David Chen” | 64×40 缩略框用 `scaledToFill`，名片宽高比约 1.76 | 改为 `scaledToFit` + 底色 + 描边 |

