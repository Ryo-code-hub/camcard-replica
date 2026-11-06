# -*- coding: utf-8 -*-
"""生成 App 图标（1024×1024）并写入 Assets.xcassets。

用法：python tools/gen_app_icon.py
"""
import json
import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Resources", "Assets.xcassets")
ICON_SET = os.path.join(ASSETS, "AppIcon.appiconset")

SIZE = 1024
TOP = (31, 78, 121)      # 深蓝
BOTTOM = (46, 120, 181)  # 浅蓝


def rounded_rect(draw, box, radius, fill):
    draw.rounded_rectangle(box, radius=radius, fill=fill)


def build_icon():
    icon = Image.new("RGB", (SIZE, SIZE), TOP)
    draw = ImageDraw.Draw(icon)

    # 垂直渐变背景
    for y in range(SIZE):
        t = y / (SIZE - 1)
        color = tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3))
        draw.line([(0, y), (SIZE, y)], fill=color)

    # 名片主体
    card = (196, 322, 828, 702)
    draw.rounded_rectangle(
        (card[0] + 8, card[1] + 14, card[2] + 8, card[3] + 14),
        radius=44, fill=(16, 42, 66),
    )
    rounded_rect(draw, card, 44, (255, 255, 255))

    # 顶部强调条
    draw.rounded_rectangle((196, 322, 828, 372), radius=44, fill=(31, 78, 121))
    draw.rectangle((196, 348, 828, 372), fill=(31, 78, 121))

    # 姓名占位（粗横条）
    draw.rounded_rectangle((258, 424, 612, 470), radius=23, fill=(24, 40, 58))
    # 职位 / 公司 / 联系方式
    draw.rounded_rectangle((258, 506, 512, 538), radius=16, fill=(140, 152, 168))
    draw.rounded_rectangle((258, 566, 700, 598), radius=16, fill=(190, 199, 212))
    draw.rounded_rectangle((258, 626, 560, 658), radius=16, fill=(190, 199, 212))

    # 右下角取景框角标
    corner = (664, 600, 756, 692)
    width = 12
    draw.rounded_rectangle(
        (corner[0], corner[1], corner[0] + 44, corner[1] + width), radius=6, fill=(46, 120, 181))
    draw.rounded_rectangle(
        (corner[0], corner[1], corner[0] + width, corner[1] + 44), radius=6, fill=(46, 120, 181))
    draw.rounded_rectangle(
        (corner[2] - 44, corner[3] - width, corner[2], corner[3]), radius=6, fill=(46, 120, 181))
    draw.rounded_rectangle(
        (corner[2] - width, corner[3] - 44, corner[2], corner[3]), radius=6, fill=(46, 120, 181))
    return icon


def write_assets(icon):
    os.makedirs(ICON_SET, exist_ok=True)
    icon.save(os.path.join(ICON_SET, "AppIcon-1024.png"), "PNG")

    with open(os.path.join(ASSETS, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)

    # iOS 17+ 单尺寸图标
    contents = {
        "images": [{
            "filename": "AppIcon-1024.png",
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        }],
        "info": {"author": "xcode", "version": 1},
    }
    with open(os.path.join(ICON_SET, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(contents, f, indent=2)
    print("wrote", ICON_SET)


if __name__ == "__main__":
    write_assets(build_icon())
