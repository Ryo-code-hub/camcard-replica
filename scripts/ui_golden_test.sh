#!/usr/bin/env bash
# UI Golden Test：跑演示走查用例，导出截图，与 golden/ 基线逐张比对。
#
#   ./scripts/ui_golden_test.sh            # 比对
#   ./scripts/ui_golden_test.sh --record   # 重新记录基线（界面有意变更后使用）
#
# 环境变量：DEVICE（默认 iPhone 16 Pro）、PYTHON（默认 python3，需 Pillow）
set -euo pipefail
cd "$(dirname "$0")/.."

DEVICE="${DEVICE:-iPhone 16 Pro}"
PYTHON="${PYTHON:-python3}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

if ! "$PYTHON" -c "import PIL" >/dev/null 2>&1; then
  echo "[golden] 当前 PYTHON（$PYTHON）没有 Pillow，请用 PYTHON=/path/to/python3 指定带 Pillow 的解释器"
  exit 2
fi

RECORD=0
[[ "${1:-}" == "--record" ]] && RECORD=1

RESULT="build/golden.xcresult"
rm -rf "$RESULT"
mkdir -p build

echo "[golden] 运行演示走查用例并采集截图（$DEVICE）"
if ! xcodebuild test \
    -project CamCardReplica.xcodeproj -scheme CamCardReplica \
    -sdk iphonesimulator -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath build \
    -resultBundlePath "$RESULT" \
    -only-testing:CamCardReplicaUITests/CamCardReplicaUITests/testH_DemoWalkthrough \
    > build/golden.log 2>&1; then
  tail -40 build/golden.log
  echo "[golden] UI 用例执行失败"
  exit 1
fi

ATTACH_DIR="build/golden-attachments"
rm -rf "$ATTACH_DIR"
xcrun xcresulttool export attachments --path "$RESULT" --output-path "$ATTACH_DIR" >/dev/null

if [[ $RECORD == 1 ]]; then
  "$PYTHON" tools/ui_snapshot_compare.py "$ATTACH_DIR" golden --record
else
  "$PYTHON" tools/ui_snapshot_compare.py "$ATTACH_DIR" golden
fi
