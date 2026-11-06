# -*- coding: utf-8 -*-
"""生成 30 张合成测试名片 + Ground Truth（无任何真实个人信息）。

覆盖作业《移动应用开发课程作业-v2.docx》
  - 7.3 拍摄场景：正面 / 倾斜 / 轻微旋转 / 深色背景 / 浅色背景 / 带阴影 / 边缘遮挡 / 复杂桌面背景
  - 7.4 名片类型：中文 / 英文 / 中英双语 / 横版 / 竖版 / 不同字体字号版式 /
                  多电话 / 多 Email / 字段缺失 / 复杂背景或 Logo
  - 十四节表格：中文 / 英文 / 双语 / 竖版特殊布局 / 多电话多 Email / 字段缺失 / 拍摄质量较差 / 复杂 Logo 背景

输出：
  sample_data/cards/*.png
  sample_data/ground_truth.json
  App/Resources/SampleCards/sample_card_0{1,2,3}.png（模拟器「模拟拍摄」用）

用法：
  python tools/gen_sample_cards.py

依赖：Pillow。透视变换用纯 Python 求解，不依赖 numpy。
"""
import json
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "sample_data", "cards")
APP_SAMPLE_DIR = os.path.join(ROOT, "App", "Resources", "SampleCards")
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(APP_SAMPLE_DIR, exist_ok=True)

FONT_CANDIDATES = {
    "cjk": [
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\simhei.ttf",
        "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    ],
    "sans": [
        "/System/Library/Fonts/Supplemental/Arial.ttf",
        r"C:\Windows\Fonts\arial.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ],
    "sansbold": [
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ],
    "serif": [
        "/System/Library/Fonts/Supplemental/Georgia.ttf",
        "/System/Library/Fonts/Supplemental/Times New Roman.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf",
    ],
    "mono": [
        "/System/Library/Fonts/Supplemental/Courier New.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
    ],
}

_FONT_CACHE = {}


def pick_font(size, family="cjk"):
    """按 family 找第一个可用字体；全部缺失时退到默认字体。"""
    key = (family, size)
    if key in _FONT_CACHE:
        return _FONT_CACHE[key]
    for path in FONT_CANDIDATES.get(family, []):
        if os.path.exists(path):
            try:
                font = ImageFont.truetype(path, size)
                _FONT_CACHE[key] = font
                return font
            except Exception:
                continue
    font = ImageFont.load_default()
    _FONT_CACHE[key] = font
    return font


def hex_color(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


# ---------------------------------------------------------------------------
# 名片画面（平铺）
# ---------------------------------------------------------------------------

def draw_card(spec):
    """把一张名片的「正面平铺图」画出来。"""
    width, height = spec["width"], spec["height"]
    image = Image.new("RGB", (width, height), hex_color(spec.get("bg", "#fdfdfd")))
    draw = ImageDraw.Draw(image)

    bar = spec.get("accent_bar", 0.045)
    if bar:
        draw.rectangle(
            [0, 0, width, int(height * bar)],
            fill=hex_color(spec.get("accent", "#1f4e79")),
        )
    if spec.get("side_bar"):
        draw.rectangle(
            [0, 0, int(width * 0.018), height],
            fill=hex_color(spec.get("accent", "#1f4e79")),
        )

    # 装饰性 Logo / 图形（复杂背景类名片）
    for logo in spec.get("logos", []):
        kind = logo.get("kind", "circle")
        cx, cy, r = logo["x"] * width, logo["y"] * height, logo["r"] * width
        color = hex_color(logo["color"])
        if kind == "circle":
            draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color)
        elif kind == "ring":
            draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=color, width=max(2, int(r * 0.22)))
        elif kind == "square":
            draw.rectangle([cx - r, cy - r, cx + r, cy + r], fill=color)
        elif kind == "triangle":
            draw.polygon([(cx, cy - r), (cx + r, cy + r), (cx - r, cy + r)], fill=color)
        elif kind == "bar":
            draw.rectangle([cx - r * 2, cy - r * 0.35, cx + r * 2, cy + r * 0.35], fill=color)

    x0, y = spec.get("x0", 0.08) * width, spec.get("y0", 0.16) * height
    for line in spec["lines"]:
        text, size, color, gap = line[0], line[1], line[2], line[3]
        opts = line[4] if len(line) > 4 else {}
        font = pick_font(size, opts.get("font", "cjk"))
        px = opts.get("x", x0 / width) * width
        py = opts.get("y", y / height) * height
        draw.text((int(px), int(py)), text, font=font, fill=hex_color(color))
        if opts.get("y") is None:
            y += gap

    if spec.get("frame"):
        draw.rectangle([0, 0, width - 1, height - 1], outline=hex_color(spec["frame"]), width=4)
    return image


# ---------------------------------------------------------------------------
# 背景（拍摄场景）
# ---------------------------------------------------------------------------

def make_background(size, kind, rng):
    width, height = size
    if kind == "white":
        base = Image.new("RGB", size, (252, 252, 250))
        return _vertical_gradient(size, (255, 255, 255), (236, 236, 233))
    if kind == "beige":
        return _vertical_gradient(size, (238, 230, 212), (214, 202, 180))
    if kind == "dark":
        img = _vertical_gradient(size, (48, 48, 52), (22, 22, 26))
        return _add_grain(img, rng, amount=6)
    if kind == "wood":
        img = Image.new("RGB", size, (150, 110, 74))
        draw = ImageDraw.Draw(img)
        for _ in range(140):
            y = rng.randint(0, height)
            shade = rng.randint(-26, 18)
            color = tuple(max(0, min(255, c + shade)) for c in (150, 110, 74))
            draw.line([(0, y), (width, y + rng.randint(-6, 6))], fill=color, width=rng.randint(1, 3))
        return _add_grain(img, rng, amount=5)
    if kind == "complex":
        img = make_background(size, "wood", rng)
        draw = ImageDraw.Draw(img)
        # 桌面杂物：便利贴、笔、杯垫、回形针
        for _ in range(6):
            cx, cy = rng.randint(0, width), rng.randint(0, height)
            rw, rh = rng.randint(60, 190), rng.randint(50, 150)
            color = rng.choice([(230, 196, 92), (120, 160, 200), (200, 120, 120), (240, 240, 235)])
            draw.rectangle([cx, cy, cx + rw, cy + rh], fill=color)
        for _ in range(3):
            cx, cy = rng.randint(0, width), rng.randint(0, height)
            radius = rng.randint(40, 90)
            draw.ellipse([cx - radius, cy - radius, cx + radius, cy + radius],
                         fill=rng.choice([(90, 60, 40), (210, 205, 195)]))
        return _add_grain(img, rng, amount=4)
    return Image.new("RGB", size, (250, 250, 250))


def _vertical_gradient(size, top, bottom):
    width, height = size
    img = Image.new("RGB", size)
    draw = ImageDraw.Draw(img)
    for y in range(height):
        t = y / max(1, height - 1)
        color = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        draw.line([(0, y), (width, y)], fill=color)
    return img


def _add_grain(img, rng, amount=5):
    noise = Image.effect_noise(img.size, amount).convert("L")
    noise = noise.convert("RGB")
    return Image.blend(img, noise, 0.05)


# ---------------------------------------------------------------------------
# 透视摆放
# ---------------------------------------------------------------------------

def _solve(matrix, values):
    """高斯消元解 8x8 线性方程组（避免引入 numpy 依赖）。"""
    n = len(matrix)
    a = [row[:] + [values[i]] for i, row in enumerate(matrix)]
    for col in range(n):
        pivot = max(range(col, n), key=lambda r: abs(a[r][col]))
        if abs(a[pivot][col]) < 1e-12:
            raise ValueError("singular matrix")
        a[col], a[pivot] = a[pivot], a[col]
        div = a[col][col]
        for j in range(col, n + 1):
            a[col][j] /= div
        for r in range(n):
            if r == col:
                continue
            factor = a[r][col]
            if factor == 0:
                continue
            for j in range(col, n + 1):
                a[r][j] -= factor * a[col][j]
    return [a[i][n] for i in range(n)]


def find_coeffs(dst_quad, src_quad):
    """求 PIL PERSPECTIVE 的 8 个系数（输出坐标 → 输入坐标的映射）。"""
    matrix, values = [], []
    for (dx, dy), (sx, sy) in zip(dst_quad, src_quad):
        matrix.append([dx, dy, 1, 0, 0, 0, -sx * dx, -sx * dy])
        values.append(sx)
        matrix.append([0, 0, 0, dx, dy, 1, -sy * dx, -sy * dy])
        values.append(sy)
    return _solve(matrix, values)


def quad_from_rotation(size, center, scale, angle_deg, perspective=0.0):
    """生成一个中心在 center、按 angle 旋转、带轻微透视的四角（TL,TR,BR,BL）。"""
    width, height = size
    half_w, half_h = width * scale / 2, height * scale / 2
    pts = [(-half_w, -half_h), (half_w, -half_h), (half_w, half_h), (-half_w, half_h)]
    angle = math.radians(angle_deg)
    cos_a, sin_a = math.cos(angle), math.sin(angle)
    result = []
    for x, y in pts:
        factor = 1 + perspective * (y / half_h)
        x2 = x * factor
        result.append((center[0] + x2 * cos_a - y * sin_a,
                       center[1] + x2 * sin_a + y * cos_a))
    return result


def paste_quad(canvas, card, quad, shadow=True, shadow_offset=(22, 30), shadow_blur=22, shadow_alpha=0.42):
    """把名片按四角透视贴到画布上（可带投影）。"""
    width, height = card.size
    src_quad = [(0, 0), (width, 0), (width, height), (0, height)]
    coeffs = find_coeffs(quad, src_quad)
    warped = card.convert("RGBA").transform(
        canvas.size, Image.PERSPECTIVE, coeffs, Image.BICUBIC
    )

    if shadow:
        mask = Image.new("L", canvas.size, 0)
        ImageDraw.Draw(mask).polygon(quad, fill=255)
        mask = mask.filter(ImageFilter.GaussianBlur(shadow_blur))
        mask = ImageChops.offset(mask, shadow_offset[0], shadow_offset[1])
        mask = mask.point(lambda v: int(v * shadow_alpha))
        shadow_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        shadow_layer.putalpha(mask)
        canvas = Image.alpha_composite(canvas.convert("RGBA"), shadow_layer)

    return Image.alpha_composite(canvas.convert("RGBA"), warped)


def compose_scene(card, scene, rng):
    """把平铺名片变成「拍摄出来的照片」。"""
    kind = scene["kind"]
    canvas_size = scene.get("canvas", (1600, 1200))

    if kind == "flat":
        return card.convert("RGB")

    background = make_background(canvas_size, scene.get("bg", "white"), rng)
    center = (canvas_size[0] / 2 + scene.get("dx", 0), canvas_size[1] / 2 + scene.get("dy", 0))

    # 竖版名片自动缩小，避免超出画布
    scale = scene.get("scale")
    if scale is None:
        max_w = canvas_size[0] * 0.72
        max_h = canvas_size[1] * 0.76
        scale = min(max_w / card.width, max_h / card.height)

    quad = quad_from_rotation(
        card.size,
        center,
        scale,
        scene.get("angle", 0),
        scene.get("perspective", 0.0),
    )
    canvas = paste_quad(
        background,
        card,
        quad,
        shadow=scene.get("shadow", True),
        shadow_blur=scene.get("shadow_blur", 22),
        shadow_alpha=scene.get("shadow_alpha", 0.42),
    )

    if kind == "occluded":
        canvas = _add_occlusion(canvas, quad, scene.get("occlude_at", "bl"), rng)

    if scene.get("blur"):
        canvas = canvas.filter(ImageFilter.GaussianBlur(scene["blur"]))
    if scene.get("brightness"):
        canvas = ImageEnhance.Brightness(canvas.convert("RGB")).enhance(scene["brightness"]).convert("RGBA")
    if scene.get("lowres"):
        divisor = scene["lowres"]
        small = canvas.resize((canvas.width // divisor, canvas.height // divisor), Image.BILINEAR)
        canvas = small.resize(canvas.size, Image.BICUBIC)
    if scene.get("noise"):
        canvas = _add_grain(canvas.convert("RGB"), rng, scene["noise"]).convert("RGBA")

    return canvas.convert("RGB")


def _add_occlusion(canvas, quad, where, rng):
    """模拟手指/手机边缘遮住名片的一角（7.3「边缘部分遮挡」）。"""
    draw = ImageDraw.Draw(canvas, "RGBA")
    top_left, top_right, bottom_right, bottom_left = quad
    anchor = {
        "bl": bottom_left,
        "br": bottom_right,
        "tl": top_left,
        "tr": top_right,
    }.get(where, bottom_left)
    width, height = canvas.size
    size = min(width, height) * 0.42
    cx, cy = anchor[0] + size * 0.12, anchor[1] + size * 0.10
    skin = (232, 194, 168, 255)
    draw.rounded_rectangle(
        [cx - size * 0.5, cy - size * 0.42, cx + size * 0.62, cy + size * 0.5],
        radius=int(size * 0.28),
        fill=skin,
    )
    draw.rounded_rectangle(
        [cx - size * 0.42, cy - size * 0.34, cx + size * 0.54, cy + size * 0.42],
        radius=int(size * 0.24),
        fill=(214, 173, 146, 255),
    )
    return canvas


# ---------------------------------------------------------------------------
# 30 张名片定义
# ---------------------------------------------------------------------------

CARDS = [
    # ---------- A 组：正面平铺（10 张，覆盖 7.4 的类型要求）----------
    {
        "id": "card_01_en",
        "width": 1200, "height": 680,
        "lines": [
            ("Dr. David Chen", 62, "#111111", 80, {"font": "serif"}),
            ("Professor", 34, "#444444", 55),
            ("School of Computer Science", 28, "#666666", 48),
            ("ABC University", 30, "#1f4e79", 70),
            ("Mobile: +86 138 0013 8000", 26, "#222222", 44),
            ("Email: david@abc.edu", 26, "#222222", 44),
            ("Website: www.abc.edu", 26, "#222222", 44),
        ],
        "ground_truth": {
            "name": "David Chen", "company": "ABC University", "jobTitle": "Professor",
            "mobile": "+86 138 0013 8000", "email": "david@abc.edu", "website": "www.abc.edu",
        },
        "tags": ["英文", "正面"],
    },
    {
        "id": "card_02_zh",
        "width": 1200, "height": 680,
        "lines": [
            ("朱宏明", 66, "#111111", 84),
            ("教授", 36, "#444444", 58),
            ("同济大学", 32, "#1f4e79", 76),
            ("手机：13800138000", 26, "#222222", 44),
            ("邮箱：zhu@tongji.edu.cn", 26, "#222222", 44),
            ("地址：上海市杨浦区四平路1239号", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "朱宏明", "company": "同济大学", "jobTitle": "教授",
            "mobile": "13800138000", "email": "zhu@tongji.edu.cn",
            "address": "上海市杨浦区四平路1239号",
        },
        "tags": ["中文", "正面"],
    },
    {
        "id": "card_03_bi",
        "width": 1200, "height": 680,
        "lines": [
            ("Jordan Lee", 60, "#111111", 78, {"font": "sansbold"}),
            ("Director", 32, "#444444", 52),
            ("Lee Consulting", 30, "#1f4e79", 66),
            ("Tel: 021-12345678", 25, "#222222", 42),
            ("Mobile: 13900139000", 25, "#222222", 42),
            ("Fax: 021-87654321", 25, "#222222", 42),
            ("Email: jordan@leeconsulting.com", 25, "#222222", 42),
        ],
        "ground_truth": {
            "name": "Jordan Lee", "company": "Lee Consulting", "jobTitle": "Director",
            "officePhone": "021-12345678", "mobile": "13900139000",
            "fax": "021-87654321", "email": "jordan@leeconsulting.com",
        },
        "tags": ["双语", "多电话", "正面"],
    },
    {
        "id": "card_04_vertical",
        "width": 900, "height": 1500,
        "lines": [
            ("李伟", 84, "#111111", 108),
            ("首席工程师", 46, "#444444", 76),
            ("华为技术有限公司", 44, "#1f4e79", 96),
            ("Mobile: 13700137000", 34, "#222222", 56),
            ("Email: LiWei@example.com", 34, "#222222", 56),
            ("地址：深圳市龙岗区坂田街道1号", 30, "#222222", 50),
        ],
        "ground_truth": {
            "name": "李伟", "company": "华为技术有限公司", "jobTitle": "首席工程师",
            "mobile": "13700137000", "email": "LiWei@example.com",
            "address": "深圳市龙岗区坂田街道1号",
        },
        "tags": ["中文", "竖版", "正面"],
    },
    {
        "id": "card_05_missing",
        "width": 1200, "height": 680,
        "lines": [
            ("Alice Wang", 60, "#111111", 80),
            ("XYZ Technologies", 30, "#1f4e79", 70),
            ("Mobile: 13900139001", 26, "#222222", 44),
        ],
        "ground_truth": {
            "name": "Alice Wang", "company": "XYZ Technologies", "mobile": "13900139001",
        },
        "tags": ["英文", "字段缺失", "正面"],
    },
    {
        "id": "card_06_ambiguous",
        "width": 1200, "height": 680,
        "lines": [
            ("Apple", 58, "#111111", 78),
            ("One Apple Park Way", 26, "#444444", 46),
            ("Mobile: 13800138002", 26, "#222222", 44),
        ],
        "ground_truth": {"mobile": "13800138002", "address": "One Apple Park Way"},
        "tags": ["英文", "字段歧义", "正面"],
    },
    {
        "id": "card_07_multi_email",
        "width": 1200, "height": 680,
        "bg": "#f7f9fc",
        "accent": "#0f7b6c",
        "lines": [
            ("Grace Hopper", 58, "#10233a", 76, {"font": "serif"}),
            ("Principal Engineer", 30, "#444444", 52),
            ("Naval Systems Inc.", 30, "#0f7b6c", 66),
            ("Tel: 010-88886666", 24, "#222222", 40),
            ("Mobile: 13611112222", 24, "#222222", 40),
            ("Email: grace@navalsystems.com", 24, "#222222", 40),
            ("Email: g.hopper@navy.mil", 24, "#222222", 40),
            ("Website: www.navalsystems.com", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "Grace Hopper", "company": "Naval Systems Inc.", "jobTitle": "Principal Engineer",
            "officePhone": "010-88886666", "mobile": "13611112222",
            "email": ["grace@navalsystems.com", "g.hopper@navy.mil"],
            "website": "www.navalsystems.com",
        },
        "tags": ["英文", "多Email", "正面"],
    },
    {
        "id": "card_08_zh_exec",
        "width": 1200, "height": 680,
        "bg": "#fffdf8",
        "accent": "#8c1c13",
        "lines": [
            ("陈国华", 62, "#1a1a1a", 82),
            ("副总经理", 34, "#444444", 56),
            ("市场营销部", 28, "#777777", 50),
            ("远洋贸易集团有限公司", 30, "#8c1c13", 68),
            ("座机：021-65432100", 24, "#222222", 40),
            ("手机：13700137001", 24, "#222222", 40),
            ("邮箱：chenguohua@yuanyang.com", 24, "#222222", 40),
            ("地址：上海市浦东新区世纪大道100号", 22, "#222222", 38),
        ],
        "ground_truth": {
            "name": "陈国华", "company": "远洋贸易集团有限公司", "jobTitle": "副总经理",
            "officePhone": "021-65432100", "mobile": "13700137001",
            "email": "chenguohua@yuanyang.com",
            "address": "上海市浦东新区世纪大道100号",
        },
        "tags": ["中文", "正面"],
    },
    {
        "id": "card_09_en_startup",
        "width": 1200, "height": 680,
        "bg": "#101418",
        "accent": "#3ddc97",
        "accent_bar": 0.012,
        "lines": [
            ("Maya Patel", 58, "#ffffff", 76, {"font": "sansbold"}),
            ("Co-Founder & CTO", 30, "#9fb3c8", 52, {"font": "sans"}),
            ("Lumen Robotics", 30, "#3ddc97", 66, {"font": "sans"}),
            ("Mobile: 13500135001", 24, "#e0e6ed", 40, {"font": "sans"}),
            ("Email: maya@lumenrobotics.io", 24, "#e0e6ed", 40, {"font": "sans"}),
            ("Website: lumenrobotics.io", 24, "#e0e6ed", 40, {"font": "sans"}),
        ],
        "ground_truth": {
            "name": "Maya Patel", "company": "Lumen Robotics", "jobTitle": "Co-Founder & CTO",
            "mobile": "13500135001", "email": "maya@lumenrobotics.io",
            "website": "lumenrobotics.io",
        },
        "tags": ["英文", "深色名片", "正面"],
    },
    {
        "id": "card_10_bi_bank",
        "width": 1200, "height": 680,
        "bg": "#ffffff",
        "accent": "#004b87",
        "logos": [{"x": 0.86, "y": 0.16, "r": 0.05, "color": "#004b87", "kind": "ring"}],
        "lines": [
            ("王思远", 58, "#111111", 78),
            ("Wang Siyuan", 26, "#666666", 46, {"font": "sans"}),
            ("高级客户经理", 30, "#444444", 52),
            ("中国国际商业银行 上海分行", 26, "#004b87", 62),
            ("Tel: 021-58889999", 23, "#222222", 38),
            ("Mobile: 13800138010", 23, "#222222", 38),
            ("Email: wangsiyuan@cib-bank.cn", 23, "#222222", 38),
        ],
        "ground_truth": {
            "name": "王思远", "company": "中国国际商业银行 上海分行", "jobTitle": "高级客户经理",
            "officePhone": "021-58889999", "mobile": "13800138010",
            "email": "wangsiyuan@cib-bank.cn",
        },
        "tags": ["双语", "正面"],
    },

    # ---------- B 组：7.3 拍摄场景（8 张）----------
    {
        "id": "card_11_tilted",
        "width": 1200, "height": 680,
        "lines": [
            ("Thomas Muller", 58, "#111111", 76, {"font": "serif"}),
            ("Head of Research", 30, "#444444", 52),
            ("Bavaria Institute", 30, "#1f4e79", 66),
            ("Mobile: 13400134001", 24, "#222222", 40),
            ("Email: t.muller@bavaria-inst.de", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "Thomas Muller", "company": "Bavaria Institute",
            "jobTitle": "Head of Research", "mobile": "13400134001",
            "email": "t.muller@bavaria-inst.de",
        },
        "tags": ["英文", "倾斜拍摄"],
        "scene": {"kind": "photo", "bg": "light", "angle": 14, "perspective": 0.10, "scale": 0.62},
    },
    {
        "id": "card_12_rotated",
        "width": 1200, "height": 680,
        "lines": [
            ("赵敏", 60, "#111111", 80),
            ("设计总监", 32, "#444444", 54),
            ("比目鱼设计工作室", 30, "#1f4e79", 66),
            ("Mobile: 13700137002", 24, "#222222", 40),
            ("Email: zhaomin@bimuyu.design", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "赵敏", "company": "比目鱼设计工作室", "jobTitle": "设计总监",
            "mobile": "13700137002", "email": "zhaomin@bimuyu.design",
        },
        "tags": ["中文", "轻微旋转"],
        "scene": {"kind": "photo", "bg": "white", "angle": 6, "scale": 0.6},
    },
    {
        "id": "card_13_dark_bg",
        "width": 1200, "height": 680,
        "lines": [
            ("Kevin Zhang", 58, "#111111", 76),
            ("Technical Director", 30, "#444444", 52),
            ("Skyline Technologies", 30, "#1f4e79", 66),
            ("Mobile: 13611112233", 24, "#222222", 40),
            ("Email: kevin.zhang@skyline.com", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "Kevin Zhang", "company": "Skyline Technologies",
            "jobTitle": "Technical Director", "mobile": "13611112233",
            "email": "kevin.zhang@skyline.com",
        },
        "tags": ["英文", "深色背景"],
        "scene": {"kind": "photo", "bg": "dark", "angle": 3, "scale": 0.6},
    },
    {
        "id": "card_14_light_bg",
        "width": 1200, "height": 680,
        "lines": [
            ("林晓", 60, "#111111", 80),
            ("人力资源经理", 32, "#444444", 54),
            ("和风教育科技", 30, "#1f4e79", 66),
            ("Mobile: 13900139010", 24, "#222222", 40),
            ("Email: linxiao@hefeng-edu.cn", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "林晓", "company": "和风教育科技", "jobTitle": "人力资源经理",
            "mobile": "13900139010", "email": "linxiao@hefeng-edu.cn",
        },
        "tags": ["中文", "浅色背景"],
        "scene": {"kind": "photo", "bg": "beige", "angle": 2, "scale": 0.58},
    },
    {
        "id": "card_15_shadow",
        "width": 1200, "height": 680,
        "lines": [
            ("Sofia Rossi", 58, "#111111", 76, {"font": "serif"}),
            ("Sales Manager", 30, "#444444", 52),
            ("Milano Trading SRL", 30, "#1f4e79", 66),
            ("Tel: 021-60001234", 24, "#222222", 40),
            ("Mobile: 13300133001", 24, "#222222", 40),
            ("Email: sofia@milanotrading.it", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "Sofia Rossi", "company": "Milano Trading SRL", "jobTitle": "Sales Manager",
            "officePhone": "021-60001234", "mobile": "13300133001",
            "email": "sofia@milanotrading.it",
        },
        "tags": ["英文", "带阴影"],
        "scene": {"kind": "photo", "bg": "white", "angle": 4, "scale": 0.58,
                  "shadow_blur": 42, "shadow_alpha": 0.62, "shadow_offset": (34, 46)},
    },
    {
        "id": "card_16_occluded",
        "width": 1200, "height": 680,
        "lines": [
            ("刘振宇", 58, "#111111", 78),
            ("项目经理", 32, "#444444", 54),
            ("恒通物流股份有限公司", 30, "#1f4e79", 66),
            ("Mobile: 13500135010", 24, "#222222", 40),
            ("Email: liuzhenyu@hengtong-logistics.com", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "刘振宇", "company": "恒通物流股份有限公司", "jobTitle": "项目经理",
            "mobile": "13500135010", "email": "liuzhenyu@hengtong-logistics.com",
        },
        "tags": ["中文", "边缘遮挡"],
        "scene": {"kind": "occluded", "bg": "beige", "angle": 2, "scale": 0.58,
                  "occlude_at": "bl"},
    },
    {
        "id": "card_17_complex_desk",
        "width": 1200, "height": 680,
        "lines": [
            ("Emily Carter", 56, "#111111", 74, {"font": "sansbold"}),
            ("Marketing Lead", 30, "#444444", 52),
            ("BrightWave Media", 30, "#1f4e79", 64),
            ("Mobile: 13800138011", 24, "#222222", 40),
            ("Email: emily.carter@brightwave.com", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "Emily Carter", "company": "BrightWave Media", "jobTitle": "Marketing Lead",
            "mobile": "13800138011", "email": "emily.carter@brightwave.com",
        },
        "tags": ["英文", "复杂桌面背景"],
        "scene": {"kind": "photo", "bg": "complex", "angle": 8, "perspective": 0.08, "scale": 0.55},
    },
    {
        "id": "card_18_perspective",
        "width": 1200, "height": 680,
        "lines": [
            ("周天宇", 58, "#111111", 78),
            ("法务顾问", 32, "#444444", 54),
            ("金诚律师事务所", 30, "#1f4e79", 66),
            ("Tel: 010-55556666", 24, "#222222", 40),
            ("Mobile: 13900139011", 24, "#222222", 40),
            ("Email: zhoutianyu@jincheng-law.cn", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "周天宇", "company": "金诚律师事务所", "jobTitle": "法务顾问",
            "officePhone": "010-55556666", "mobile": "13900139011",
            "email": "zhoutianyu@jincheng-law.cn",
        },
        "tags": ["中文", "强透视"],
        "scene": {"kind": "photo", "bg": "light", "angle": -6, "perspective": 0.22, "scale": 0.56},
    },

    # ---------- C 组：拍摄质量较差 / 复杂背景（6 张）----------
    {
        "id": "card_19_blurry",
        "width": 1200, "height": 680,
        "lines": [
            ("Daniel Kim", 58, "#111111", 76),
            ("Data Scientist", 30, "#444444", 52),
            ("Seoul Analytics", 30, "#1f4e79", 66),
            ("Mobile: 13611112244", 24, "#222222", 40),
            ("Email: daniel.kim@seoulanalytics.kr", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "Daniel Kim", "company": "Seoul Analytics", "jobTitle": "Data Scientist",
            "mobile": "13611112244", "email": "daniel.kim@seoulanalytics.kr",
        },
        "tags": ["英文", "拍摄质量较差"],
        "scene": {"kind": "photo", "bg": "white", "angle": 3, "scale": 0.55, "blur": 1.6},
    },
    {
        "id": "card_20_lowres",
        "width": 1200, "height": 680,
        "lines": [
            ("孙雅", 60, "#111111", 80),
            ("会计主管", 32, "#444444", 54),
            ("东方会计师事务所", 30, "#1f4e79", 66),
            ("Mobile: 13300133010", 24, "#222222", 40),
            ("Email: sunya@eastcpa.cn", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "孙雅", "company": "东方会计师事务所", "jobTitle": "会计主管",
            "mobile": "13300133010", "email": "sunya@eastcpa.cn",
        },
        "tags": ["中文", "拍摄质量较差"],
        "scene": {"kind": "photo", "bg": "light", "angle": 1, "scale": 0.5, "lowres": 3},
    },
    {
        "id": "card_21_lowlight",
        "width": 1200, "height": 680,
        "lines": [
            ("Peter Novak", 58, "#111111", 76),
            ("Operations Lead", 30, "#444444", 52),
            ("Praha Logistics", 30, "#1f4e79", 66),
            ("Mobile: 13700137010", 24, "#222222", 40),
            ("Email: peter.novak@praha-log.cz", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "Peter Novak", "company": "Praha Logistics", "jobTitle": "Operations Lead",
            "mobile": "13700137010", "email": "peter.novak@praha-log.cz",
        },
        "tags": ["英文", "拍摄质量较差"],
        "scene": {"kind": "photo", "bg": "dark", "angle": 5, "scale": 0.55,
                  "brightness": 0.62, "noise": 10},
    },
    {
        "id": "card_22_logo",
        "width": 1200, "height": 680,
        "bg": "#fff8f0",
        "accent": "#d9480f",
        "logos": [
            {"x": 0.88, "y": 0.18, "r": 0.075, "color": "#d9480f", "kind": "circle"},
            {"x": 0.88, "y": 0.18, "r": 0.045, "color": "#fff8f0", "kind": "circle"},
            {"x": 0.06, "y": 0.9, "r": 0.05, "color": "#f2b705", "kind": "triangle"},
            {"x": 0.14, "y": 0.9, "r": 0.04, "color": "#2b8a3e", "kind": "square"},
            {"x": 0.78, "y": 0.88, "r": 0.06, "color": "#1c7ed6", "kind": "bar"},
        ],
        "lines": [
            ("郑凯", 58, "#111111", 78),
            ("创始人", 32, "#444444", 54),
            ("橙色星球文化传媒", 30, "#d9480f", 66),
            ("Mobile: 13500135020", 24, "#222222", 40),
            ("Email: zhengkai@orangestar.media", 24, "#222222", 40),
            ("Website: orangestar.media", 24, "#222222", 40),
        ],
        "ground_truth": {
            "name": "郑凯", "company": "橙色星球文化传媒", "jobTitle": "创始人",
            "mobile": "13500135020", "email": "zhengkai@orangestar.media",
            "website": "orangestar.media",
        },
        "tags": ["中文", "复杂Logo背景"],
    },
    {
        "id": "card_23_complex_layout",
        "width": 1200, "height": 680,
        "bg": "#ffffff",
        "accent": "#2f3640",
        "accent_bar": 0.02,
        "side_bar": True,
        "lines": [
            ("Nora Fischer", 54, "#111111", 0, {"x": 0.10, "y": 0.28, "font": "serif"}),
            ("Senior Consultant", 26, "#555555", 0, {"x": 0.10, "y": 0.42}),
            ("Fischer Advisory", 28, "#2f3640", 0, {"x": 0.10, "y": 0.50}),
            ("Mobile", 16, "#999999", 0, {"x": 0.62, "y": 0.26}),
            ("13611112255", 24, "#222222", 0, {"x": 0.62, "y": 0.31}),
            ("Email", 16, "#999999", 0, {"x": 0.62, "y": 0.40}),
            ("nora@fischeradvisory.de", 22, "#222222", 0, {"x": 0.62, "y": 0.45}),
            ("Office", 16, "#999999", 0, {"x": 0.62, "y": 0.54}),
            ("021-70001234", 22, "#222222", 0, {"x": 0.62, "y": 0.59}),
        ],
        "ground_truth": {
            "name": "Nora Fischer", "company": "Fischer Advisory",
            "jobTitle": "Senior Consultant", "mobile": "13611112255",
            "officePhone": "021-70001234", "email": "nora@fischeradvisory.de",
        },
        "tags": ["英文", "复杂版式"],
    },
    {
        "id": "card_24_darkcard",
        "width": 1200, "height": 680,
        "bg": "#1b2430",
        "accent": "#f5b301",
        "accent_bar": 0.01,
        "lines": [
            ("吴凡", 58, "#ffffff", 78),
            ("高级研发经理", 30, "#c9d1d9", 52),
            ("极光智能科技有限公司", 28, "#f5b301", 64),
            ("Mobile: 13800138022", 24, "#e6edf3", 40),
            ("Email: wufan@aurora-ai.com", 24, "#e6edf3", 40),
        ],
        "ground_truth": {
            "name": "吴凡", "company": "极光智能科技有限公司", "jobTitle": "高级研发经理",
            "mobile": "13800138022", "email": "wufan@aurora-ai.com",
        },
        "tags": ["中文", "深色名片"],
    },

    # ---------- D 组：字段组合（6 张）----------
    {
        "id": "card_25_multi_phone",
        "width": 1200, "height": 680,
        "lines": [
            ("Michael Brown", 56, "#111111", 74, {"font": "sansbold"}),
            ("Regional Manager", 30, "#444444", 52),
            ("Global Freight Co.", 30, "#1f4e79", 64),
            ("Tel: 021-12340001", 24, "#222222", 38),
            ("Tel: 021-12340002", 24, "#222222", 38),
            ("Mobile: 13900139022", 24, "#222222", 38),
            ("Fax: 021-12340003", 24, "#222222", 38),
            ("Email: michael.brown@globalfreight.com", 24, "#222222", 38),
        ],
        "ground_truth": {
            "name": "Michael Brown", "company": "Global Freight Co.",
            "jobTitle": "Regional Manager",
            "mobile": "13900139022", "fax": "021-12340003",
            "officePhone": ["021-12340001", "021-12340002"],
            "email": "michael.brown@globalfreight.com",
        },
        "tags": ["英文", "多电话"],
    },
    {
        "id": "card_26_zh_address",
        "width": 1200, "height": 680,
        "lines": [
            ("黄丽", 60, "#111111", 80),
            ("行政主管", 32, "#444444", 54),
            ("华鑫实业有限公司", 30, "#1f4e79", 66),
            ("手机：13611112266", 24, "#222222", 40),
            ("邮箱：huangli@huaxin.com.cn", 24, "#222222", 40),
            ("地址：广东省广州市天河区珠江新城华夏路8号", 22, "#222222", 36),
        ],
        "ground_truth": {
            "name": "黄丽", "company": "华鑫实业有限公司", "jobTitle": "行政主管",
            "mobile": "13611112266", "email": "huangli@huaxin.com.cn",
            "address": "广东省广州市天河区珠江新城华夏路8号",
        },
        "tags": ["中文", "长地址"],
    },
    {
        "id": "card_27_en_address",
        "width": 1200, "height": 680,
        "lines": [
            ("Sarah Johnson", 56, "#111111", 74, {"font": "serif"}),
            ("Product Manager", 30, "#444444", 52),
            ("Northwind Software", 30, "#1f4e79", 64),
            ("Mobile: 13700137022", 24, "#222222", 38),
            ("Email: sarah.johnson@northwind.com", 24, "#222222", 38),
            ("Address: 1200 Market Street, Suite 400", 22, "#222222", 36),
        ],
        "ground_truth": {
            "name": "Sarah Johnson", "company": "Northwind Software",
            "jobTitle": "Product Manager", "mobile": "13700137022",
            "email": "sarah.johnson@northwind.com",
            "address": "1200 Market Street, Suite 400",
        },
        "tags": ["英文", "英文地址"],
    },
    {
        "id": "card_28_only_name",
        "width": 1200, "height": 680,
        "lines": [
            ("何静", 62, "#111111", 82),
            ("Mobile: 13500135030", 26, "#222222", 44),
        ],
        "ground_truth": {"name": "何静", "mobile": "13500135030"},
        "tags": ["中文", "字段缺失"],
    },
    {
        "id": "card_29_mixed",
        "width": 1200, "height": 680,
        "lines": [
            ("朱宏明", 58, "#111111", 78),
            ("Professor", 32, "#444444", 54, {"font": "sans"}),
            ("Tongji University", 30, "#1f4e79", 64, {"font": "sans"}),
            ("Mobile: 13800138000", 24, "#222222", 40, {"font": "sans"}),
            ("Email: zhu@tongji.edu.cn", 24, "#222222", 40, {"font": "sans"}),
        ],
        "ground_truth": {
            "name": "朱宏明", "company": "Tongji University", "jobTitle": "Professor",
            "mobile": "13800138000", "email": "zhu@tongji.edu.cn",
        },
        "tags": ["中英混排"],
    },
    {
        "id": "card_30_fax",
        "width": 1200, "height": 680,
        "lines": [
            ("许文强", 58, "#111111", 78),
            ("销售总监", 32, "#444444", 54),
            ("长江机械制造有限公司", 30, "#1f4e79", 64),
            ("总机：021-88880000", 24, "#222222", 38),
            ("手机：13900139033", 24, "#222222", 38),
            ("传真：021-88880001", 24, "#222222", 38),
            ("Email: xuwenqiang@cj-machine.com", 24, "#222222", 38),
        ],
        "ground_truth": {
            "name": "许文强", "company": "长江机械制造有限公司", "jobTitle": "销售总监",
            "mobile": "13900139033", "fax": "021-88880001",
            "officePhone": "021-88880000",
            "email": "xuwenqiang@cj-machine.com",
        },
        "tags": ["中文", "传真"],
    },
]

# 老 6 张保持「平铺原图」，其余按各自 scene 合成；这里补齐缺省值
for card in CARDS:
    card.setdefault("file", card["id"] + ".png")
    card.setdefault("scene", {"kind": "flat"})


def main():
    rng = random.Random(20261106)
    manifest = []
    for index, card in enumerate(CARDS, start=1):
        art = draw_card(card)
        image = compose_scene(art, card["scene"], rng)
        out_path = os.path.join(OUT_DIR, card["file"])
        image.save(out_path, "PNG")
        manifest.append({
            "id": card["id"],
            "image": card["file"],
            "tags": card.get("tags", []),
            "ground_truth": card["ground_truth"],
        })
        print("[%02d/30] %s  %s" % (index, card["file"], image.size))

    with open(os.path.join(ROOT, "sample_data", "ground_truth.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)

    # 模拟器「模拟拍摄」用的 3 张
    for src_name, dst_name in [("card_01_en.png", "sample_card_01.png"),
                               ("card_02_zh.png", "sample_card_02.png"),
                               ("card_03_bi.png", "sample_card_03.png")]:
        with open(os.path.join(OUT_DIR, src_name), "rb") as src:
            with open(os.path.join(APP_SAMPLE_DIR, dst_name), "wb") as dst:
                dst.write(src.read())
    print("done: %d cards" % len(manifest))


if __name__ == "__main__":
    main()
