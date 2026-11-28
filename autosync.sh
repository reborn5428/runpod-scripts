#!/usr/bin/env bash
# =========================================================
#  背景自動同步：每隔幾分鐘把新影片傳到 Google Drive
#  由 setup.sh 自動啟動，一般不需要手動執行
#  記錄檔：/workspace/autosync.log
# =========================================================
source "$(dirname "$0")/config.sh"

OUT_DIR="$COMFY_DIR/output"
INTERVAL=$((AUTO_SYNC_MINUTES * 60))

while true; do
  if [ -d "$OUT_DIR" ] && [ -f "$RCLONE_CONF" ]; then
    echo "[$(date '+%F %T')] 開始同步"
    # --min-age 1m：剛生成、可能還在寫入的檔案等下一輪再傳
    rclone copy "$OUT_DIR" "$REMOTE:$DRIVE_OUTPUT_DIR" \
      --min-age 1m --transfers 4 --log-level NOTICE \
      && echo "[$(date '+%F %T')] 同步完成" \
      || echo "[$(date '+%F %T')] 同步失敗，下一輪再試"
  fi
  sleep "$INTERVAL"
done
