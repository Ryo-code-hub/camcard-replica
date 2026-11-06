# -*- coding: utf-8 -*-
"""把 UI 测试导出的截图与基线目录做逐张比对（UI Golden Test）。

用法：
  python tools/ui_snapshot_compare.py <导出的附件目录> <基线目录> [--record] [--threshold=0.005]

比对前会裁掉状态栏（时间/电量每帧都不同），再算平均绝对亮度差。
--record 时把当前截图写成新的基线。
"""
import json
import os
import shutil
import sys

from PIL import Image, ImageChops

STATUS_BAR_PX = 180   # iPhone 16 Pro 3x，状态栏约 54pt
PREFIX = "golden-"


def load_attachment_map(export_dir):
    manifest_path = os.path.join(export_dir, "manifest.json")
    with open(manifest_path, encoding="utf-8") as f:
        manifest = json.load(f)

    mapping = {}
    for test in manifest:
        for attachment in test.get("attachments", []):
            name = attachment.get("suggestedHumanReadableName", "")
            base = name.split("_0_")[0]
            if base.startswith(PREFIX):
                mapping[base] = os.path.join(export_dir, attachment["exportedFileName"])
    return mapping


def normalized(path):
    image = Image.open(path).convert("RGB")
    width, height = image.size
    return image.crop((0, STATUS_BAR_PX, width, height))


def mean_abs_diff(a, b):
    if a.size != b.size:
        return 1.0
    diff = ImageChops.difference(a, b).convert("L")
    histogram = diff.histogram()
    total = sum(index * count for index, count in enumerate(histogram))
    pixels = a.size[0] * a.size[1]
    return total / (pixels * 255)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = [a for a in sys.argv[1:] if a.startswith("--")]
    if len(args) < 2:
        print(__doc__)
        return 2

    export_dir, baseline_dir = args[0], args[1]
    record = "--record" in flags
    # 模拟器渲染是确定性的，实测相同页面差异为 0.0000；
    # 空态与列表态之间是 0.0203，所以 0.005 足够宽松又能抓住真实改动。
    # 换机器/换 Xcode 版本时可用 --threshold=0.015 放宽。
    threshold = 0.005
    for flag in flags:
        if flag.startswith("--threshold"):
            threshold = float(flag.split("=", 1)[1]) if "=" in flag else threshold

    mapping = load_attachment_map(export_dir)
    if not mapping:
        print("没有找到 golden-* 截图，检查 UI 测试是否正常结束")
        return 2

    os.makedirs(baseline_dir, exist_ok=True)

    if record:
        for name, path in sorted(mapping.items()):
            normalized(path).save(os.path.join(baseline_dir, name + ".png"))
        print("已写入 %d 张基线 -> %s" % (len(mapping), baseline_dir))
        return 0

    failures, missing = [], []
    for name, path in sorted(mapping.items()):
        baseline_path = os.path.join(baseline_dir, name + ".png")
        if not os.path.exists(baseline_path):
            missing.append(name)
            continue
        ratio = mean_abs_diff(normalized(path), Image.open(baseline_path).convert("RGB"))
        status = "PASS" if ratio <= threshold else "FAIL"
        if status == "FAIL":
            failures.append((name, ratio))
        print("%-28s %s  差异=%.4f（阈值 %.4f）" % (name, status, ratio, threshold))

    if missing:
        print("\n缺少基线：%s" % ", ".join(missing))

    if failures or missing:
        print("\nUI Golden Test 失败：%d 张不一致，%d 张缺基线" % (len(failures), len(missing)))
        return 1

    print("\nUI Golden Test 通过：%d 张全部一致" % len(mapping))
    return 0


if __name__ == "__main__":
    sys.exit(main())
