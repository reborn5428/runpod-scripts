#!/usr/bin/env bash
# =========================================================
#  把生成好的影片拿出來（ComfyUI 跑著也可以執行）
#
#  用法：
#    bash pack_output.sh          傳回 Google Drive 的 ComfyUI_Output（只傳新的）
#    bash pack_output.sh --zip    把整個 output 打包成 zip，用 Jupyter 下載到電腦
#    bash pack_output.sh --video  只打包 output/video 資料夾
#    bash pack_output.sh --clean  清空 output 和 downloads 裡的 zip（下載確認後再用）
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

make_zip() {
  local src="$1" prefix="$2"
  if [ ! -d "$src" ] || [ -z "$(ls -A "$src" 2>/dev/null)" ]; then
    warn "$src 是空的，沒有東西可以打包"
    exit 0
  fi
  mkdir -p "$ZIP_DIR"
  local name="${prefix}_$(date +%Y%m%d_%H%M).zip"
  say "打包中：$name"
  python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1], 'zip', sys.argv[2])" \
    "$ZIP_DIR/${name%.zip}" "$src"
  say "打包完成"
  echo "位置：$ZIP_DIR/$name（$(du -h "$ZIP_DIR/$name" | cut -f1)）"
  echo "下載方式：Jupyter 左邊回到 workspace → 進入 downloads → 在檔案上按右鍵 → Download"
  echo "下載並確認打得開之後，清空：bash pack_output.sh --clean"
}

case "${1:-}" in
  --zip)
    make_zip "$OUT_DIR" output
    ;;
  --video)
    make_zip "$OUT_DIR/video" video
    ;;
  --clean)
    echo "這會刪除 output 裡所有生成的檔案，以及 downloads 裡的 zip，刪了救不回來。"
    read -r -p "確定已經下載好了？輸入 y 繼續：" ans
    if [ "$ans" != "y" ]; then echo "已取消"; exit 0; fi
    find "$OUT_DIR" -mindepth 1 ! -name '_output_images_will_be_put_here' -delete
    rm -f "$ZIP_DIR"/*.zip
    say "清空完成"
    echo "永久硬碟目前使用：$(du -sh "$WORKSPACE" 2>/dev/null | cut -f1)（上限 150 GB）"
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
    echo "用法：bash pack_output.sh [--zip|--video|--clean]"
    exit 1
    ;;
esac
