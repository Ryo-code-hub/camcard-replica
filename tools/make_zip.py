# -*- coding: utf-8 -*-
"""把目录打成 ZIP，并保证中文文件名带 UTF-8 标记。

macOS 自带 zip 命令写中文名时不会设置 UTF-8 通用标志位，
在 Windows 资源管理器里解压会变成乱码；Python 的 zipfile 会自动置位。

用法：
  python tools/make_zip.py <源目录> <输出 zip>
"""
import os
import sys
import zipfile


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    source, output = sys.argv[1], sys.argv[2]
    base = os.path.dirname(os.path.abspath(source))

    if os.path.exists(output):
        os.remove(output)

    count = 0
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for root, _, files in os.walk(source):
            for name in sorted(files):
                full = os.path.join(root, name)
                if os.path.basename(full) == ".DS_Store":
                    continue
                arcname = os.path.relpath(full, base)
                archive.write(full, arcname)
                count += 1

    size = os.path.getsize(output)
    print("打包完成：%s（%d 个文件，%.1f MB）" % (output, count, size / 1024 / 1024))
    return 0


if __name__ == "__main__":
    sys.exit(main())
