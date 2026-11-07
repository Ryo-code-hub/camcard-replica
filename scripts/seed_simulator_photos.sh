#!/usr/bin/env bash
# 往模拟器相册注入测试名片。
#
# UI 测试走的是「相册导入」路径（模拟器没有摄像头，App 也不再提供模拟拍摄入口），
# 所以跑测试前必须先把测试名片放进相册。CI 与本地脚本都会先调用本脚本。
#
#   ./scripts/seed_simulator_photos.sh [设备名或 UDID] [iOS 版本]
#
# 设备名会先经 resolve_simulator.sh 解析成唯一 UDID：本机可能同时存在
# 多个同名模拟器（如 iPhone 16 Pro / 18.1 与 18.3），直接传名字会让
# simctl 与 xcodebuild 选中不同设备，测试就会去读一个空相册。
set -euo pipefail
cd "$(dirname "$0")/.."

DEVICE="${1:-iPhone 16 Pro}"
WANT_OS="${2:-}"
CARD="${CARD:-sample_data/cards/card_01_en.png}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

[[ -f "$CARD" ]] || { echo "[seed] 缺少测试名片：$CARD"; exit 1; }

if [[ "$DEVICE" =~ ^[0-9A-Fa-f-]{36}$ ]]; then
  UDID="$DEVICE"
else
  UDID="$(bash scripts/resolve_simulator.sh "$DEVICE" "$WANT_OS")"
fi

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null 2>&1 || true
xcrun simctl addmedia "$UDID" "$CARD"
echo "[seed] 已注入 $(basename "$CARD") 到「${UDID}」的相册"
