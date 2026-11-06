#!/usr/bin/env bash
# 生成作业提交物。
#
#   ./scripts/package_submission.sh          # 只生成 Submission/ 文件夹（检查用）
#   ./scripts/package_submission.sh --zip    # 检查无误后，额外打成 zip
#
# 默认输出到工作区根目录的 Submission/（与作业要求文档放在一起）。
set -euo pipefail
cd "$(dirname "$0")/.."

REPO_DIR="$(pwd)"
REPO_NAME="$(basename "$REPO_DIR")"
WORKSPACE="$(dirname "$REPO_DIR")"
SUBMISSION_DIR="$WORKSPACE/Submission"
ZIP_PATH="$WORKSPACE/作业1-提交包.zip"

MAKE_ZIP=0
[[ "${1:-}" == "--zip" ]] && MAKE_ZIP=1

# 删除前先确认路径是绝对路径且不是根目录或工作区本身
case "$SUBMISSION_DIR" in
  /*/Submission) ;;
  *) echo "[submit] 提交目录路径异常：$SUBMISSION_DIR"; exit 1 ;;
esac
[[ "$SUBMISSION_DIR" == "/" || "$SUBMISSION_DIR" == "$WORKSPACE" ]] && {
  echo "[submit] 拒绝删除 $SUBMISSION_DIR"; exit 1; }

REPORT="$WORKSPACE/作业1-名片全能王复刻报告.docx"
if [[ ! -f "$REPORT" ]]; then
  echo "[submit] 缺少报告：$REPORT"
  echo "[submit] 先运行：python tools/build_homework_report.py '<输出路径>'"
  exit 1
fi

echo "[submit] 重建目录：$SUBMISSION_DIR"
rm -rf "$SUBMISSION_DIR"
mkdir -p "$SUBMISSION_DIR/01-附件" "$SUBMISSION_DIR/02-演示视频" "$SUBMISSION_DIR/03-源码"

echo "[submit] 报告"
cp "$REPORT" "$SUBMISSION_DIR/"

echo "[submit] 附件：评测结果 / 截图 / 基线 / 数据集"
cp artifacts/ocr_eval_30.json artifacts/ocr_eval_30.md "$SUBMISSION_DIR/01-附件/"
cp -R artifacts/screenshots_uitest "$SUBMISSION_DIR/01-附件/screenshots"
[[ -d golden ]] && cp -R golden "$SUBMISSION_DIR/01-附件/golden"
mkdir -p "$SUBMISSION_DIR/01-附件/sample_data"
cp -R sample_data/cards "$SUBMISSION_DIR/01-附件/sample_data/cards"
cp sample_data/ground_truth.json "$SUBMISSION_DIR/01-附件/sample_data/"

echo "[submit] 演示视频"
if [[ -f artifacts/demo.mp4 ]]; then
  cp artifacts/demo.mp4 "$SUBMISSION_DIR/02-演示视频/"
else
  echo "[submit] 警告：没有 artifacts/demo.mp4，视频缺省（用 scripts/record_demo.sh 生成）"
fi

echo "[submit] 源码快照（排除 build/.tools/.git/artifacts）"
mkdir -p "$SUBMISSION_DIR/03-源码/$REPO_NAME"
rsync -a \
  --exclude 'build/' \
  --exclude '.tools/' \
  --exclude '.git/' \
  --exclude '.build/' \
  --exclude '*.xcodeproj/' \
  --exclude '*.xcresult' \
  --exclude 'artifacts/' \
  --exclude '.DS_Store' \
  "$REPO_DIR"/ "$SUBMISSION_DIR/03-源码/$REPO_NAME"/

echo "[submit] 目录已生成：$SUBMISSION_DIR"
du -sh "$SUBMISSION_DIR"

if [[ $MAKE_ZIP == 1 ]]; then
  echo "[submit] 打包 zip（用 Python 写，保证中文文件名带 UTF-8 标记）"
  "${PYTHON:-python3}" tools/make_zip.py "$SUBMISSION_DIR" "$ZIP_PATH"
else
  echo "[submit] 未打包。检查无误后运行：./scripts/package_submission.sh --zip"
fi
