#!/usr/bin/env bash
# =========================================================
#  把生成好的影片拿出來（ComfyUI 跑著也可以執行）
#
#  用法：
#    bash pack_output.sh          傳回 Google Drive 的 ComfyUI_Output（只傳新的）
#    bash pack_output.sh --zip    打包成 zip，用 Jupyter 下載到電腦
# =========================================================
set -euo pipefail
source "$(dirname "$0")/config.sh"

say() { echo -e "\n\033[1;36m==> $*\033[0m"; }
warn() { echo -e "\033[1;33m[注意] $*\033[0m"; }

OUT_DIR="$COMFY_DIR/output"
ZIP_DIR="$WORKSPACE/downloads"

if [ ! -d "$OUT_DIR" ] || [ -z "$(ls -A "$OUT_DIR" 2>/dev/null)" ]; then
  warn "輸出資料夾是空的，還沒有生成的檔案"
  exit 0
fi

case "${1:-}" in
  --zip)
    mkdir -p "$ZIP_DIR"
    name="output_$(date +%Y%m%d_%H%M).zip"
    say "打包中：$name"
    python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1], 'zip', sys.argv[2])" \
      "$ZIP_DIR/${name%.zip}" "$OUT_DIR"
    say "打包完成"
    echo "位置：$ZIP_DIR/$name（$(du -h "$ZIP_DIR/$name" | cut -f1)）"
    echo "下載方式：RunPod 網頁 → Connect → Jupyter → 左邊進入 downloads 資料夾 → 在檔案上按右鍵 → Download"
    ;;
  "")
    if ! command -v rclone >/dev/null 2>&1 || [ ! -f "$RCLONE_CONF" ]; then
      warn "還沒設定 Drive 鑰匙。先執行 bash drive_sync.sh --setup，或改用 bash pack_output.sh --zip"
      exit 1
    fi
    say "上傳到 Drive 的 $DRIVE_OUTPUT_DIR（已經傳過的會跳過）"
    rclone copy "$OUT_DIR" "$REMOTE:$DRIVE_OUTPUT_DIR" --transfers 4 -P
    say "上傳完成，打開 Google Drive 的 $DRIVE_OUTPUT_DIR 就看得到"
    ;;
  *)
    echo "用法：bash pack_output.sh [--zip]"
    exit 1
    ;;
esac
