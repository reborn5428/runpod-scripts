#!/usr/bin/env bash
# =========================================================
#  共用設定：其他腳本都會讀這個檔案
#  一般只需要改「Drive 資料夾對應表」那一段
# =========================================================

# 永久硬碟（Network Volume）在 Pod 裡的位置
WORKSPACE="/workspace"

COMFY_DIR="$WORKSPACE/ComfyUI"
VENV_DIR="$WORKSPACE/venv"
BIN_DIR="$WORKSPACE/bin"
RCLONE_CONF="$WORKSPACE/.rclone/rclone.conf"
LOG_FILE="$WORKSPACE/comfyui.log"
COMFY_PORT=8188

# rclone 連到 Google Drive 時用的名字
REMOTE="gdrive"

# ---------------------------------------------------------
#  Drive 資料夾對應表
#  格式： "Drive 資料夾名稱（可用正規表示式）|ComfyUI 裡的位置"
#  名稱前後的 ^ $ 代表「整個名稱完全一樣」
#  標 (待確認) 的是猜的，確認後改右邊的位置就好
# ---------------------------------------------------------
DRIVE_MAP=(
  "^COMFYUI_ClipVision$|models/clip_vision"
  "^COMFYU.*ncoder$|models/text_encoders"
  "^COMFYUILORA$|models/loras"
  "^COMFYUIUP$|models/upscale_models"          # (待確認)
  "^COMFYUI文件$|models/diffusion_models"       # (待確認)
)

# 自訂節點所在的 Drive 資料夾（drive_sync.sh --nodes 才會用到）
DRIVE_NODES_DIR="custom_nodes"

# 影片輸出要傳回的 Drive 資料夾
DRIVE_OUTPUT_DIR="ComfyUI_Output"

# 讓 rclone 指令找得到設定檔與執行檔
export PATH="$BIN_DIR:$PATH"
export RCLONE_CONFIG="$RCLONE_CONF"
