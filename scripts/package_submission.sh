#!/usr/bin/env bash
# 打作业提交包：报告 + 评测结果 + 截图 + 数据集 + 演示视频 + 源码快照。
#
#   ./scripts/package_submission.sh [输出目录]
#
# 默认输出到工作区的上一级（与作业要求文档放在一起），文件名 作业1-提交包.zip。
set -euo pipefail
cd "$(dirname "$0")/.."

REPO_DIR="$(pwd)"
REPO_NAME="$(basename "$REPO_DIR")"
OUT_DIR="${1:-$(dirname "$REPO_DIR")}"
OUT="$OUT_DIR/作业1-提交包.zip"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/camcard-submit.XXXXXXXX")"
PKG="$STAGE/作业1-提交包"

cleanup() { rm -rf "$STAGE"; }
trap cleanup EXIT

echo "[package] 准备目录"
mkdir -p "$PKG/01-附件" "$PKG/02-演示视频" "$PKG/03-源码"

REPORT="$OUT_DIR/作业1-名片全能王复刻报告.docx"
if [[ ! -f "$REPORT" ]]; then
  echo "[package] 缺少报告：$REPORT"
  echo "[package] 先运行：python tools/build_homework_report.py '<输出路径>'"
  exit 1
fi
cp "$REPORT" "$PKG/"

echo "[package] 附件：评测结果 / 截图 / 基线 / 数据集"
cp artifacts/ocr_eval_30.json artifacts/ocr_eval_30.md "$PKG/01-附件/"
cp -R artifacts/screenshots_uitest "$PKG/01-附件/screenshots"
[[ -d golden ]] && cp -R golden "$PKG/01-附件/golden"
mkdir -p "$PKG/01-附件/sample_data"
cp -R sample_data/cards "$PKG/01-附件/sample_data/cards"
cp sample_data/ground_truth.json "$PKG/01-附件/sample_data/"

echo "[package] 演示视频"
if [[ -f artifacts/demo.mp4 ]]; then
  cp artifacts/demo.mp4 "$PKG/02-演示视频/"
else
  echo "[package] 警告：没有 artifacts/demo.mp4，视频缺省（用 scripts/record_demo.sh 生成）"
fi

echo "[package] 源码快照（排除 build/.tools/.git）"
mkdir -p "$PKG/03-源码/$REPO_NAME"
rsync -a \
  --exclude 'build/' \
  --exclude '.tools/' \
  --exclude '.git/' \
  --exclude '.build/' \
  --exclude '*.xcodeproj/' \
  --exclude '*.xcresult' \
  --exclude 'artifacts/' \
  --exclude '.DS_Store' \
  "$REPO_DIR"/ "$PKG/03-源码/$REPO_NAME"/

echo "[package] 压缩（用 Python 写 zip，保证中文文件名带 UTF-8 标记）"
"${PYTHON:-python3}" tools/make_zip.py "$PKG" "$OUT"

echo "[package] 完成：$OUT"
