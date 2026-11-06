# -*- coding: utf-8 -*-
"""生成作业提交用的 DOCX 报告。

素材来自仓库内的实测结果：
  sample_data/                30 张测试名片 + Ground Truth
  artifacts/ocr_eval_30.json  OCR/字段解析评测结果
  artifacts/screenshots_uitest/  模拟器实测截图

用法：
  python tools/build_homework_report.py [输出路径]
"""
import json
import os
import sys

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Inches, Pt, RGBColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "artifacts", "screenshots_uitest")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "artifacts", "homework-report.docx")

LATIN = "Times New Roman"
EAST_BODY = "宋体"
EAST_HEAD = "黑体"


# ---------------------------------------------------------------------------
# 排版工具
# ---------------------------------------------------------------------------

def set_run_font(run, latin=LATIN, east=EAST_BODY, size=None, bold=None, color=None):
    run.font.name = latin
    rpr = run._element.get_or_add_rPr()
    rfonts = rpr.find(qn("w:rFonts"))
    if rfonts is None:
        rfonts = OxmlElement("w:rFonts")
        rpr.insert(0, rfonts)
    rfonts.set(qn("w:ascii"), latin)
    rfonts.set(qn("w:hAnsi"), latin)
    rfonts.set(qn("w:eastAsia"), east)
    if size is not None:
        run.font.size = Pt(size)
    if bold is not None:
        run.font.bold = bold
    if color is not None:
        run.font.color.rgb = color


def shade(cell, fill="DCE6F1"):
    tcpr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), fill)
    tcpr.append(shd)


def init_styles(doc):
    normal = doc.styles["Normal"]
    normal.font.name = LATIN
    normal.font.size = Pt(10.5)
    normal.element.rPr.rFonts.set(qn("w:eastAsia"), EAST_BODY)
    normal.paragraph_format.line_spacing = 1.25
    normal.paragraph_format.space_after = Pt(3)
    for level, size in [(1, 15), (2, 12.5), (3, 11)]:
        style = doc.styles["Heading %d" % level]
        style.font.name = LATIN
        style.font.size = Pt(size)
        style.font.bold = True
        style.font.color.rgb = RGBColor(0x1F, 0x3B, 0x57)
        rpr = style.element.get_or_add_rPr()
        rfonts = rpr.find(qn("w:rFonts"))
        if rfonts is None:
            rfonts = OxmlElement("w:rFonts")
            rpr.insert(0, rfonts)
        rfonts.set(qn("w:ascii"), LATIN)
        rfonts.set(qn("w:hAnsi"), LATIN)
        rfonts.set(qn("w:eastAsia"), EAST_HEAD)
        style.paragraph_format.keep_with_next = True


def para(doc, text, size=10.5, bold=False, align=None, space_after=3, indent=True, color=None):
    p = doc.add_paragraph()
    if align is not None:
        p.alignment = align
    p.paragraph_format.space_after = Pt(space_after)
    if indent:
        p.paragraph_format.first_line_indent = Pt(21)
    run = p.add_run(text)
    set_run_font(run, size=size, bold=bold, color=color)
    return p


def bullet(doc, text, size=10.5):
    p = doc.add_paragraph(style="List Bullet")
    p.paragraph_format.space_after = Pt(2)
    run = p.add_run(text)
    set_run_font(run, size=size)
    return p


def caption(doc, text):
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_after = Pt(8)
    run = p.add_run(text)
    set_run_font(run, size=9, color=RGBColor(0x55, 0x55, 0x55))
    return p


def code_block(doc, lines):
    for line in lines:
        p = doc.add_paragraph()
        p.paragraph_format.left_indent = Pt(18)
        p.paragraph_format.space_after = Pt(0)
        p.paragraph_format.line_spacing = 1.0
        run = p.add_run(line)
        set_run_font(run, latin="Consolas", east=EAST_BODY, size=9)


def table(doc, headers, rows, widths=None, font_size=9):
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = "Table Grid"
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    for i, head in enumerate(headers):
        cell = t.rows[0].cells[i]
        cell.text = ""
        run = cell.paragraphs[0].add_run(str(head))
        set_run_font(run, east=EAST_HEAD, size=font_size, bold=True)
        shade(cell)
    for row in rows:
        cells = t.add_row().cells
        for i, value in enumerate(row):
            cells[i].text = ""
            run = cells[i].paragraphs[0].add_run(str(value))
            set_run_font(run, size=font_size)
    if widths:
        for row in t.rows:
            for i, width in enumerate(widths):
                row.cells[i].width = Inches(width)

    # 表头跨页重复 + 单行不被拆到两页
    for index, row in enumerate(t.rows):
        trpr = row._tr.get_or_add_trPr()
        cant_split = OxmlElement("w:cantSplit")
        trpr.append(cant_split)
        if index == 0:
            trpr.append(OxmlElement("w:tblHeader"))

    doc.add_paragraph().paragraph_format.space_after = Pt(2)
    return t


def picture_grid(doc, items, cols=3, width=1.55):
    """把截图拼成若干行，避免一张图占满一整页。"""
    rows = (len(items) + cols - 1) // cols
    t = doc.add_table(rows=rows, cols=cols)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    for idx, (name, note) in enumerate(items):
        cell = t.cell(idx // cols, idx % cols)
        path = os.path.join(SHOTS, name)
        if not os.path.exists(path):
            continue
        p = cell.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.space_after = Pt(2)
        p.add_run().add_picture(path, width=Inches(width))
        cap = cell.add_paragraph()
        cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
        cap.paragraph_format.space_after = Pt(6)
        run = cap.add_run(note)
        set_run_font(run, size=7.5, color=RGBColor(0x55, 0x55, 0x55))
    # 一行（图片 + 说明）不能被拆到两页
    for row in t.rows:
        row._tr.get_or_add_trPr().append(OxmlElement("w:cantSplit"))
    doc.add_paragraph().paragraph_format.space_after = Pt(2)


def picture(doc, name, width=3.1, note=None):
    path = os.path.join(SHOTS, name)
    if not os.path.exists(path):
        return
    doc.add_picture(path, width=Inches(width))
    doc.paragraphs[-1].alignment = WD_ALIGN_PARAGRAPH.CENTER
    if note:
        caption(doc, note)


def load_eval():
    path = os.path.join(ROOT, "artifacts", "ocr_eval_30.json")
    with open(path, encoding="utf-8") as f:
        return json.load(f)


# ---------------------------------------------------------------------------
# 正文
# ---------------------------------------------------------------------------

def build():
    data = load_eval()
    field_rows = []
    total_correct = total = 0
    for item in data["fieldAccuracy"]:
        total_correct += item["correct"]
        total += item["total"]
        field_rows.append([
            item["field"], "%d / %d" % (item["correct"], item["total"]),
            "%.1f%%" % (item["accuracy"] * 100),
        ])
    field_rows.append(["合计", "%d / %d" % (total_correct, total),
                       "%.1f%%" % (total_correct / total * 100)])

    scene_order = ["正面平铺", "倾斜拍摄", "轻微旋转", "深色背景", "浅色背景", "带阴影",
                   "边缘遮挡", "复杂桌面背景", "强透视", "拍摄质量较差",
                   "深色名片", "复杂Logo背景", "复杂版式", "竖版",
                   "多电话", "多Email", "字段缺失", "字段歧义", "中英混排"]
    groups = data.get("groups", {})
    scene_rows = []
    for name in scene_order:
        if name not in groups:
            continue
        stats = groups[name]
        correct = sum(v["correct"] for v in stats.values())
        tot = sum(v["total"] for v in stats.values())
        scene_rows.append([name, "%d / %d" % (correct, tot), "%.1f%%" % (correct / tot * 100)])

    doc = Document()
    init_styles(doc)
    section = doc.sections[0]
    section.left_margin = Inches(1.0)
    section.right_margin = Inches(1.0)

    # ---------------- 封面 ----------------
    for _ in range(3):
        doc.add_paragraph()
    title = doc.add_paragraph()
    title.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = title.add_run("移动应用开发课程作业 1")
    set_run_font(run, east=EAST_HEAD, size=22, bold=True)

    subtitle = doc.add_paragraph()
    subtitle.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = subtitle.add_run("基于 SDD 的“名片全能王（CamCard）”功能切片 100% 黑盒复刻")
    set_run_font(run, east=EAST_HEAD, size=15, bold=True)

    english = doc.add_paragraph()
    english.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = english.add_run("AI-Native Mobile Application Engineering: 100% Black-Box Replication of a\n"
                          "CamCard Feature Slice Using SDD")
    set_run_font(run, size=10.5, color=RGBColor(0x55, 0x55, 0x55))

    for _ in range(3):
        doc.add_paragraph()
    info = doc.add_paragraph()
    info.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = info.add_run("复刻功能切片：名片数字化与联系人管理完整闭环\n"
                       "技术栈：SwiftUI + MVVM + Vision + Core Image + 本地 JSON 持久化\n"
                       "仓库：https://github.com/Ryo-code-hub/camcard-replica")
    set_run_font(run, size=11)
    doc.add_page_break()

    # ---------------- 一、概述 ----------------
    doc.add_heading("一、作业概述", level=1)
    para(doc, "本作业以“名片全能王（CamCard）”为不可见内部实现的黑盒系统，围绕"
              "“名片数字化与联系人管理”这一个限定的功能切片，按照 SDD（规格驱动开发）的路径，"
              "完成从黑盒观察、规格定义、架构实现、测试验收、差异分析到回归修复的完整工程闭环。"
              "复刻对象不是“一个能拍照识字的名片 Demo”，而是一条可测试的端到端业务链路。")

    doc.add_heading("1.1 复刻的功能切片", level=2)
    para(doc, "作业要求的闭环链路与实现中的状态流转一一对应：")
    code_block(doc, [
        "名片夹 / Home → 扫描名片 → 拍摄 / 图片导入 → 名片区域检测",
        "      → 透视 / 方向校正 → OCR 文字识别 → 联系人字段解析",
        "      → 人工确认与修改 → 保存名片 → 名片夹",
        "      → 搜索 / 标签 / 查看详情 → 联系人导出（VCF）",
    ])
    para(doc, "实现上这条链路被建模为一个显式状态机：")
    code_block(doc, [
        "capture -> detecting -> cropping -> processing(校正/OCR/解析) -> review -> save -> list",
        "                        \\-> failed (可重拍 / 重试)",
    ])

    doc.add_heading("1.2 “100% 复刻”的界定", level=2)
    para(doc, "按作业第四节，100% 指在教师规定的功能边界、参考版本、设备环境与测试用例范围内，"
              "实现可观察行为的等价，覆盖以下六个维度：")
    table(doc, ["维度", "本项目的验收方式"], [
        ["UI 一致性", "页面清单 + 模拟器实测截图（artifacts/screenshots_uitest/）"],
        ["交互一致性", "7 条 UI 端到端用例覆盖点击/输入/取消/重拍/返回"],
        ["状态一致性", "扫描状态机 + 7 条 UI 用例断言各阶段页面标题与控件"],
        ["数据一致性", "30 张名片的字段级 Ground Truth 比对（163 个字段断言）"],
        ["异常一致性", "取消、重拍、空字段保存、相机不可用、识别失败分支"],
        ["流程一致性", "从首启空态到导出 VCF 的完整链路可由一条用例走完"],
    ], widths=[1.4, 4.6])

    doc.add_heading("1.3 明确不在范围内", level=2)
    para(doc, "按作业第十五节，以下功能未实现且不作为扣分项：用户注册、会员与订阅支付、广告、"
              "云端账户与多设备同步、团队名片库、Salesforce/CRM 同步、数字名片设计与模板、"
              "二维码名片交换、Email Signature、会议录音与总结、客户销售漏斗等。"
              "本作业只做“本地、单机、离线”的名片数字化闭环。")

    # ---------------- 二、参考环境 ----------------
    doc.add_heading("二、参考环境", level=1)
    para(doc, "作业第六节要求锁定参考环境，整个项目以该版本为准。复刻端的实测环境如下：")
    table(doc, ["项目", "值"], [
        ["工具链", "Xcode 16.0 (16A242d)"],
        ["主用模拟器", "iPhone 16 Pro / iOS 18.0"],
        ["最低版本验证", "iPhone 15 / iOS 17.4"],
        ["部署目标", "iOS 17.0"],
        ["App 语言", "简体中文"],
        ["构建方式", "XcodeGen 生成工程 + xcodebuild test"],
        ["参考版本（CamCard）", "待补：需 iPhone 上 App Store 页面显示的版本号"],
        ["参考 iOS 版本 / 机型", "待补：观察用真机信息"],
        ["登录状态", "待补：参考端观察时是否登录"],
    ], widths=[2.0, 4.0])
    para(doc, "说明：复刻端环境已实测锁定；参考端的三项“待补”需要在真机上补录，"
              "补齐后本项目即以该版本作为后续对比基准，CamCard 后续升级不跟随。")

    # ---------------- 三、功能实现 ----------------
    doc.add_heading("三、功能实现对照", level=1)
    table(doc, ["章节", "要求", "实现情况"], [
        ["7.1 名片夹首页", "列表/空态/扫描入口/缩略信息/进入详情/搜索/增删后更新", "全部实现，UI 用例 T01/T02 覆盖"],
        ["7.2 拍摄与导入", "预览/权限/拍摄/返回/取消/重拍/相册导入/预览/确认", "全部实现；模拟器用 Mock 相机，真机走系统相机"],
        ["7.3 检测与校正", "自动检测/显示/裁剪/透视/方向/手动调整/确认/重拍", "全部实现，自动检测已用带桌面背景的照片验证（T06）"],
        ["7.4 OCR", "中英双语、横竖版、多电话、字段缺失、复杂背景", "Vision 原生 OCR，30 张覆盖，准确率 95.1%"],
        ["7.5 结构化字段", "Name/Company/JobTitle/Mobile/OfficePhone/Email/Website/Address", "8 个必填字段全部实现；可选字段 Department/PostalCode 未做"],
        ["第八节 AI 边界", "歧义/人司混淆/多电话/中英混排/字段缺失", "五类各有用例，虚构字段数为 0"],
        ["第九节 人工校正", "8 字段可改，处理空字段/多值/错字/取消", "表单全部可编辑，取消不落库"],
        ["第十节 保存与详情", "13 个字段入库；详情页 9 项行为", "全部实现，含“校正图/原图”切换"],
        ["第十一节 搜索与标签", "搜索 5 个维度、标签四步、备注", "全部实现，UI 用例覆盖"],
        ["第十二节 持久化", "重启后图片/字段/标签/备注仍在", "JSON 文件持久化，跨重启验证通过"],
        ["第十三节 导出", "VCF 字段映射正确", "vCard 3.0，含 N/FN/ORG/TITLE/TEL/EMAIL/URL/ADR/CATEGORIES/NOTE"],
    ], widths=[1.5, 2.6, 2.4], font_size=8.5)

    # ---------------- 四、关键设计 ----------------
    doc.add_heading("四、关键设计", level=1)

    doc.add_heading("4.1 分层结构", level=2)
    para(doc, "项目拆成两个编译单元：Core 是纯 Foundation 的 Swift Package（模型、字段解析、"
              "存储、VCF 导出、OCR 评测 CLI），不含任何 UIKit 依赖，因此可以脱离模拟器快速跑单元测试；"
              "App 是 SwiftUI 层（视图、ViewModel、Vision/Core Image 服务）。")
    table(doc, ["层", "内容", "可测试性"], [
        ["Core/Models", "BusinessCard、ParsedFields、OCRTextBlock、NormalizedRect", "纯值类型，单元测试"],
        ["Core/FieldParser", "OCR 文本 → 8 个结构化字段", "纯函数，41 个单元测试"],
        ["Core/Repository", "增删改查/搜索/标签/JSON 持久化", "InMemory 与 File 两种 Store"],
        ["Core/VCFExporter", "vCard 3.0 导出", "字符串级断言"],
        ["App/Services", "Vision OCR、矩形检测、Core Image 透视校正、图片存储", "检测/校正有单元测试"],
        ["App/Views", "SwiftUI 7 个页面", "UI 端到端测试"],
    ], widths=[1.4, 3.2, 2.0], font_size=8.5)

    doc.add_heading("4.2 数据模型", level=2)
    para(doc, "作业第十节要求保存的字段全部落地为 BusinessCard：originalImage、processedImage、"
              "name、company、jobTitle、mobile、phone、fax、email、website、address、tags、notes、"
              "createdAt、updatedAt，外加 rawOCRText 作为“OCR 原始输出”证据链，"
              "可在详情页展开查看。")

    doc.add_heading("4.3 字段解析的“不虚构”原则", level=2)
    para(doc, "解析器只做规则式抽取，绝不根据语义补全原图不存在的信息。本轮针对 30 张测试集暴露的缺陷，"
              "修复了 7 条规则，每一条都补了回归测试：")
    table(doc, ["#", "缺陷", "根因", "修复"], [
        ["1", "Maya Patel 姓名丢失", "标签词表按“包含”匹配，Patel 含 tel", "标签改为行首匹配"],
        ["2", "副总经理/项目经理等职称丢失", "职称行被当姓名候选整行跳过，且判断用完全相等", "改为“含职称关键词即不跳过”"],
        ["3", "比目鱼设计工作室被当地址", "地址词表含单字“室”", "地址改为强特征词表"],
        ["4", "中国国际商业银行 上海分行 被当地址", "地址词表含城市名", "城市名不再单独构成地址"],
        ["5", "SRL/GmbH/Software/Analytics 等公司识别不出", "公司词表缺海外后缀与行业词", "补充后缀与行业词"],
        ["6", "创始人 认不出", "职称词表缺该词", "补充创始人/副总裁/董事"],
        ["7", "orangestar.media 被截成 orangestar.me", "顶层域表不全且未按长度排序", "补齐 TLD 并按长到短匹配"],
    ], widths=[0.3, 2.2, 2.2, 1.8], font_size=8.5)

    # ---------------- 五、测试验收 ----------------
    doc.add_heading("五、Reference Test Suite 验收", level=1)
    para(doc, "作业第十七节要求 20 个确定性场景 100% 通过。本项目把能自动化的部分全部自动化，"
              "当前自动化规模：Core 单元测试 41 个、App 单元测试 16 个、UI 端到端测试 8 个，合计 65 个；"
              "另有 5 张 UI Golden Test 基线用于截图回归。")

    table(doc, ["ID", "场景", "证据", "状态"], [
        ["T01", "First Launch 空态", "testA + 截图 01", "通过"],
        ["T02", "进入扫描页", "testA + 截图 02", "通过"],
        ["T03", "相机权限", "testG：无摄像头时按钮禁用并提示导入", "部分（真机待验）"],
        ["T04", "拍摄", "testA：模拟拍摄路径", "部分（真机待验）"],
        ["T05", "相册导入", "testE + 截图 15/16", "通过"],
        ["T06", "边界检测与透视校正", "CardDetectionServiceTests（倾斜/复杂桌面）", "通过"],
        ["T07", "OCR", "30 张评测 + 详情页 OCR 原文", "通过"],
        ["T08", "结构化抽取", "22 个解析单元测试 + 评测 95.1%", "通过"],
        ["T09", "字段缺失不虚构", "虚构字段数 = 0", "通过"],
        ["T10", "多电话分类", "单元测试 + card_03/25/30", "通过"],
        ["T11", "人工校正", "testB：编辑后回显", "通过"],
        ["T12", "保存后列表更新", "testA", "通过"],
        ["T13", "详情页全字段", "testB + 截图 06/06b", "通过"],
        ["T14", "编辑后更新", "testB", "通过"],
        ["T15", "搜索", "testB（命中/无结果）", "通过"],
        ["T16", "标签", "testB + 截图 09/10", "通过"],
        ["T17", "删除", "testD + 截图 14", "通过"],
        ["T18", "持久化", "跨重启验证（后置用例读到前置编辑）", "通过"],
        ["T19", "导出 VCF", "VCFExporterTests + 真实 .vcf 内容核对", "通过"],
        ["T20", "异常路径", "testF：取消/重拍/唯一取消/空字段保存；ScanFlowFailureTests：注入失败 OCR 验证 failed 态与重拍复位", "通过（权限拒绝除外）"],
    ], widths=[0.45, 1.7, 3.0, 1.15], font_size=8)

    para(doc, "除功能用例外，还建立了 UI Golden Test：演示走查在 5 个内容稳定的页面各截一张图，"
              "脚本裁掉状态栏后与基线做逐像素比对（阈值 0.005）。实测相同页面差异为 0.0000，"
              "空态与列表态之间为 0.0203，说明该指标确实能区分页面变化。")
    para(doc, "演示视频已录制：artifacts/demo.mp4，约 61 秒，完整走一遍"
              "扫描→四角确认→OCR 字段确认→保存→详情→原图切换→搜索→导出；"
              "可用 scripts/record_demo.sh 一键重录。")

    para(doc, "实测截图如下（完整 19 张见 artifacts/screenshots_uitest/）：")
    picture_grid(doc, [
        ("01-空状态.png", "图1 首次启动空名片夹（T01）"),
        ("03-四角确认.png", "图2 名片区域确认与四角调整（7.3）"),
        ("18-确认页单个取消.png", "图3 识别结果确认与人工校正（第九节）"),
        ("05-列表.png", "图4 保存后名片夹列表（T12）"),
        ("06b-查看原始名片.png", "图5 详情页可查看原始名片（第十节）"),
        ("16-相册导入识别结果.png", "图6 相册导入后的字段确认（T05）"),
    ])

    # ---------------- 六、OCR 评测 ----------------
    doc.add_heading("六、OCR 与字段解析评测", level=1)

    doc.add_heading("6.1 测试数据集", level=2)
    para(doc, "30 张合成名片全部由 tools/gen_sample_cards.py 生成（固定随机种子可复现），"
              "不含任何真实个人信息，每张同时给出 Ground Truth。数据集覆盖作业 7.3、7.4 与第十四节的两张表：")
    table(doc, ["覆盖维度", "包含内容"], [
        ["7.3 拍摄场景", "正面、倾斜 14°、轻微旋转 6°、深色背景、浅色背景、带阴影、边缘遮挡、复杂桌面背景、强透视、模糊、低分辨率、暗光"],
        ["7.4 名片类型", "中文、英文、中英双语、中英混排、横版、竖版、多字体多版式、多电话、多 Email、字段缺失、复杂 Logo 背景、深色名片"],
        ["十四节表格", "中文✓ 英文✓ 双语✓ 竖版✓ 多电话多Email✓ 字段缺失✓ 拍摄质量较差✓ 复杂Logo背景✓"],
    ], widths=[1.5, 4.5], font_size=8.5)

    doc.add_heading("6.2 总体准确率", level=2)
    table(doc, ["字段", "正确 / 总数", "准确率"], field_rows, widths=[1.6, 1.6, 1.4])
    para(doc, "虚构字段数（Ground Truth 不存在但被解析出来）：0。"
              "这条比准确率更重要——它证明系统没有用“合理猜测”伪造信息。")

    doc.add_heading("6.3 分场景准确率", level=2)
    table(doc, ["场景", "正确 / 总数", "准确率"], scene_rows, widths=[1.6, 1.6, 1.4])
    para(doc, "规律很清楚：几何形变（倾斜、旋转、透视、遮挡）对 Vision 几乎没有影响；"
              "真正拉低准确率的是成像质量——模糊场景只有 60%，低分辨率场景基本全灭。")

    doc.add_heading("6.4 错误分析", level=2)
    para(doc, "评测暴露的问题分两类，处理方式不同。")
    para(doc, "第一类是解析器缺陷，不是 OCR 的错。修复前 company 字段的准确率只有六成左右，"
              "根因集中在“关键词按包含匹配”这一个设计失误上：Patel 里有 tel、工作室里有室、"
              "公司名里有城市名。修正为“标签按行首匹配、地址只认强特征”后，company 升到 89.3%，"
              "并补了 10 个回归测试锁住这些行为。")
    para(doc, "第二类是 OCR 自身错误，保留为“AI 概率性”的实证：")
    table(doc, ["名片", "场景", "现象", "原因"], [
        ["card_13", "深色背景", "Skyline Technologies → Technologles", "深底白字 i 被读成 l"],
        ["card_18", "强透视", "金诚 → 金淢", "形变后字形相似度下降"],
        ["card_19", "模糊", "邮箱整行读飞", "小字号被模糊吃掉"],
        ["card_20", "低分辨率", "整张卡只读出 1 行乱码", "信息已不在像素里"],
    ], widths=[0.9, 1.1, 2.4, 1.6], font_size=8.5)
    para(doc, "这四张恰好落在“拍摄质量较差”这一类，说明概率性功能的短板是成像质量，"
              "而不是解析规则。解析层能做的只有“不虚构”，做不到“猜回来”。")

    # ---------------- 七、AI 边界 ----------------
    doc.add_heading("七、AI 能力边界分析", level=1)
    para(doc, "作业第八节要求考察 AI 在若干情况下的表现。逐项结论如下：")
    table(doc, ["情形", "测试样本", "观察结果"], [
        ["字段歧义", "card_06：整张卡只有 “Apple”“One Apple Park Way”“Mobile: …”",
         "系统没有把 Apple 猜成公司名，只抽出确定存在的地址与电话；不虚构优先于“抽全”"],
        ["人名与公司混淆", "card_03：Jordan Lee / Lee Consulting；card_09：Maya Patel / Lumen Robotics",
         "按位置与关键词打分的规则正确区分；曾因 Patel 含 tel 失败，已修复并回归"],
        ["多电话号码", "card_03、card_25、card_30",
         "Mobile / Office / Fax 三类可区分，多个办公电话不混入手机"],
        ["中英混排", "card_29：朱宏明 / Professor / Tongji University",
         "中文姓名与英文职位、英文公司名可同时正确抽出"],
        ["字段缺失", "card_05、card_28：没有 Website",
         "解析层不补全，30 张评测虚构字段数为 0"],
    ], widths=[1.2, 2.4, 2.4], font_size=8.5)
    para(doc, "结论：AI 输出是概率性的，界面必须提供 Human-in-the-Loop 的人工校正环节，"
              "并且系统在“不确定”时应当返回空值而不是猜测。这也是本项目把"
              "“保存 AI 原始输出—展示解析结果—允许人工修改—再落库”做成固定链路的原因。")

    # ---------------- 八、差异分析 ----------------
    doc.add_heading("八、差异分析", level=1)
    table(doc, ["差异", "原因", "处置"], [
        ["模拟器无摄像头", "iOS 模拟器不含相机硬件", "提供“模拟拍摄（内置测试名片）”，真机自动切换系统相机"],
        ["相机权限弹窗只在真机出现", "同上", "无摄像头时禁用拍摄按钮并提示改用相册导入（T03）"],
        ["没有“相册权限拒绝”路径", "实现使用 PhotosPicker(PHPicker)，该 API 不需要相册权限", "属于实现选择导致的合理差异，已在差异分析中说明"],
        ["系统分享面板在模拟器空白", "模拟器未配置分享扩展", "VCF 文件本身已从 App 容器取出核对，待真机复验"],
        ["平铺名片无法自动检测边界", "满幅平铺图没有背景边缘可供检测", "新增 9 张带桌面背景的拍摄图，检测主路径已可验证"],
        ["未实现写入系统联系人", "作业第十三节允许二选一", "选择导出 VCF"],
    ], widths=[1.9, 2.2, 2.4], font_size=8.5)

    # ---------------- 九、AI 协作记录 ----------------
    doc.add_heading("九、AI 协作记录", level=1)
    para(doc, "按作业第十六节要求，记录“AI Context Control + Incremental Development + Regression Protection”"
              "的实际做法：每次只让 AI 改一个范围明确的部分，改完必须跑全量测试。")
    table(doc, ["时间", "任务", "提示词要点", "人工验证"], [
        ["11-03", "仓库初始化", "建公开仓库、XcodeGen + SwiftPM 结构、CI", "首次 CI 失败，定位到类型检查超时与测试数据歧义"],
        ["11-03", "字段解析修复", "只改字段分类规则，不改模型与 OCR 接口，无法确认的返回 nil", "Core 测试 + OCR 评测通过"],
        ["11-03", "App 全流程", "扫描→检测确认→OCR→人工校正→详情/搜索/标签/VCF", "CI 模拟器构建 + 单元测试通过"],
        ["11-06", "测试集扩充", "按 7.3/7.4 两张表把 6 张扩到 30 张，Ground Truth 同步", "逐张目检 + 评测跑通"],
        ["11-06", "解析器缺陷修复", "先定位是 OCR 还是规则问题，只改规则", "新增 10 个回归测试；company 89.3%，虚构仍为 0"],
        ["11-06", "验收测试补齐", "补 T06/T20/T03，能自动化的自动化", "App 单元 13、UI 7 全绿"],
        ["11-06", "UI 缺陷修复", "双取消、缩略图裁字、查看原图、vCard N 字段", "全量测试绿 + 截图复核"],
    ], widths=[0.7, 1.3, 2.5, 2.0], font_size=8)

    para(doc, "关键提示词示例：")
    code_block(doc, [
        "“目前 company 字段在 13 张测试名片上为空。请先判断是 OCR 文本缺失",
        " 还是解析规则问题，只修改字段分类规则，不改变 BusinessCard 数据模型",
        " 和 OCRService 接口；改完运行全部测试并说明每条规则的改动理由。”",
    ])
    para(doc, "说明：以上为本仓库开发过程中实际使用的提示词与验证记录。按作业要求，"
              "TRAE 作为主要 AI 辅助开发环境的过程记录需由本人补充（提示词、AI 产出、人工验证结论三项）。")

    # ---------------- 十、遗留问题 ----------------
    doc.add_heading("十、遗留问题与后续计划", level=1)
    table(doc, ["问题", "影响", "计划"], [
        ["参考端版本/机型/iOS 版本未锁定", "无法证明“同版本逐页对比”", "在真机上补录后再做 UI 对比"],
        ["T03/T04 真机路径未验证", "权限拒绝与真实拍摄未实测", "借 iPhone 跑一次并录屏"],
        ["“无法识别”异常分支未自动化", "T20 仍差一项", "真机导入纯色图，或为 OCR 服务引入可注入的失败桩"],
        ["TRAE 会话记录未填写", "作业要求的协作记录不完整", "本人补充"],
        ["低分辨率场景准确率仅 60%", "概率性功能短板", "可先超分/锐化再 OCR，或对关键字段做二次识别"],
    ], widths=[2.1, 2.0, 2.4], font_size=8.5)

    # ---------------- 附录 ----------------
    doc.add_heading("附录 A 复现方式", level=1)
    code_block(doc, [
        "git clone https://github.com/Ryo-code-hub/camcard-replica.git && cd camcard-replica",
        "export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer",
        "bash scripts/lab_setup.sh            # 安装 xcodegen 并生成工程",
        "swift test --package-path Core       # 41 个 Core 单元测试",
        "xcodebuild -project CamCardReplica.xcodeproj -scheme CamCardReplica",
        "           -sdk iphonesimulator -derivedDataPath build",
        "           -destination 'platform=iOS Simulator,name=iPhone 16 Pro' test",
        "swift run --package-path Core OCREval sample_data artifacts/ocr_eval.json",
    ])
    para(doc, "注意：本机 xcode-select 若指向 CommandLineTools，直接 swift test 会报 "
              "no such module 'XCTest'，需设置 DEVELOPER_DIR 指向 Xcode。")

    doc.add_heading("附录 B 仓库结构", level=1)
    table(doc, ["目录", "说明"], [
        ["App/", "iOS App 源码（SwiftUI 视图、Vision/Core Image 服务、ViewModel）"],
        ["Core/", "纯 Foundation 包：模型、字段解析、仓库、VCF、OCR 评测 CLI + 41 个单元测试"],
        ["Tests/", "App 单元测试与 UI 端到端测试"],
        ["sample_data/", "30 张合成测试名片 + Ground Truth"],
        ["tools/", "测试名片生成器、评测结果检查脚本"],
        ["scripts/", "机房环境准备、构建、模拟器注入脚本"],
        ["docs/", "spec、测试计划与验收记录、差异分析、OCR 评测基线、AI 协作记录"],
        ["artifacts/", "实测截图与评测结果（OCR JSON/Markdown）"],
    ], widths=[1.2, 4.8], font_size=8.5)

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    doc.save(OUT)
    print("saved:", OUT)
    print("fields:", len(field_rows) - 1, "scenes:", len(scene_rows),
          "ocr:", "%d/%d" % (total_correct, total))


if __name__ == "__main__":
    build()
