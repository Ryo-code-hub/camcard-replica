#!/usr/bin/env bash
# 录制演示视频：用演示走查用例驱动 App，同时录下模拟器画面。
#
#   ./scripts/record_demo.sh            # 输出 artifacts/demo.mp4
#
# 环境变量：DEVICE（默认 iPhone 16 Pro）
set -euo pipefail
cd "$(dirname "$0")/.."

DEVICE="${DEVICE:-iPhone 16 Pro}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
OUT="artifacts/demo.mp4"

mkdir -p artifacts build
rm -f "$OUT"

echo "[demo] 准备模拟器：$DEVICE"
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE" -b >/dev/null 2>&1 || true

echo "[demo] 先构建并安装，避免视频里出现安装过程"
xcodebuild build \
  -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -sdk iphonesimulator -destination "platform=iOS Simulator,name=$DEVICE" \
  -derivedDataPath build > build/demo-build.log 2>&1 || { tail -30 build/demo-build.log; exit 1; }
xcrun simctl install "$DEVICE" "build/Build/Products/Debug-iphonesimulator/CamCardReplica.app"

echo "[demo] 开始录屏"
xcrun simctl io "$DEVICE" recordVideo --codec=h264 --force "$OUT" &
REC_PID=$!
sleep 2

echo "[demo] 运行演示走查用例"
xcodebuild test \
  -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -sdk iphonesimulator -destination "platform=iOS Simulator,name=$DEVICE" \
  -derivedDataPath build \
  -only-testing:CamCardReplicaUITests/CamCardReplicaUITests/testH_DemoWalkthrough \
  > build/demo.log 2>&1 || { tail -30 build/demo.log; }

sleep 2
echo "[demo] 结束录屏"
kill -INT "$REC_PID" 2>/dev/null || true
wait "$REC_PID" 2>/dev/null || true

if [[ -f "$OUT" ]]; then
  echo "[demo] 已生成 $OUT ($(du -h "$OUT" | cut -f1))"
else
  echo "[demo] 录制失败，详见 build/demo.log"
  exit 1
fi
