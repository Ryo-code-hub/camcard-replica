#!/usr/bin/env bash
# 按「设备名 + 可选 iOS 版本」解析出唯一的模拟器 UDID。
#
# 本机可能同时装有 iPhone 16 Pro / iOS 18.1 与 iPhone 16 Pro / iOS 18.3，
# 只写名字时 simctl 与 xcodebuild 可能选中不同设备，导致「测试名片注入到 A、测试跑在 B」。
# 所有脚本统一走这里拿 UDID，再把它传给 simctl 和 xcodebuild。
#
#   ./scripts/resolve_simulator.sh "iPhone 16 Pro"        # 第一个可用版本
#   ./scripts/resolve_simulator.sh "iPhone 16 Pro" 18.1   # 指定版本
set -euo pipefail

NAME="${1:-iPhone 16 Pro}"
WANT_OS="${2:-}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

UDID="$(xcrun simctl list devices available | WANT_NAME="$NAME" WANT_OS="$WANT_OS" python3 -c '
import os, re, sys

want_name = os.environ["WANT_NAME"]
want_os = os.environ["WANT_OS"]
current_os = ""
for line in sys.stdin:
    m = re.match(r"-- (iOS [0-9.]+) --", line.strip())
    if m:
        current_os = m.group(1).split()[1]
        continue
    m = re.match(r"\s+(.+?) \(([0-9A-Fa-f-]{36})\)", line)
    if not m:
        continue
    if m.group(1).strip() != want_name:
        continue
    if want_os and not current_os.startswith(want_os):
        continue
    print(m.group(2))
    sys.exit(0)
sys.exit(1)
')" || true

if [[ -z "$UDID" ]]; then
  echo "[sim] 找不到模拟器：$NAME ${WANT_OS:+iOS $WANT_OS}" >&2
  echo "[sim] 可用设备：" >&2
  xcrun simctl list devices available >&2
  exit 2
fi

echo "$UDID"
