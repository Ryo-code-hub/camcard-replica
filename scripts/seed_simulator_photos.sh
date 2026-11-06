#!/usr/bin/env bash
# 往模拟器相册注入测试名片。
#
# UI 测试走的是「相册导入」路径（模拟器没有摄像头，App 也不再提供模拟拍摄入口），
# 所以跑测试前必须先把测试名片放进相册。CI 与本地脚本都会先调用本脚本。
#
#   ./scripts/seed_simulator_photos.sh [设备名]
set -euo pipefail
cd "$(dirname "$0")/.."

DEVICE="${1:-iPhone 16 Pro}"
CARD="${CARD:-sample_data/cards/card_01_en.png}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

[[ -f "$CARD" ]] || { echo "[seed] 缺少测试名片：$CARD"; exit 1; }

xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE" -b >/dev/null 2>&1 || true
xcrun simctl addmedia "$DEVICE" "$CARD"
echo "[seed] 已注入 $(basename "$CARD") 到「$DEVICE」的相册"
