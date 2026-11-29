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
  "^COMFYUIUP$|models/upscale_models"
  "^COMFYUI文件$|models/diffusion_models"
  "^COMFYUI_VAE$|models/vae"
)

# ---------------------------------------------------------
#  實際要搬的檔案（bash drive_sync.sh 預設只搬這些）
#  格式： "檔名|ComfyUI 裡的位置"
#  腳本會在上面所有 Drive 資料夾（含子資料夾）裡找同名檔案
#  要加新模型：照格式多加一行；要全部資料夾整包搬：bash drive_sync.sh --all
# ---------------------------------------------------------
WANTED_FILES=(
  # 底模
  "DasiwaMinimaxH3_dasiwaHybridV1.safetensors|models/diffusion_models"
  # 文字/視覺編碼器
  "qwen3vl_32b_minimax_h3_int8_convrot.safetensors|models/text_encoders"
  "clip_vision_h.safetensors|models/clip_vision"
  # VAE
  "minimax_h3_video_vae_fp16.safetensors|models/vae"
  "minimax_h3_audio_vae_fp32.safetensors|models/vae"
  # 放大
  "RealESRGAN_x2plus.pth|models/upscale_models"
  # LoRA
  "MysticXXX_MMH3-V4.safetensors|models/loras"
  "MysticXXX_MMH3-V5.safetensors|models/loras"
  "H3_VBVR_Pro_attn_only.safetensors|models/loras"
  "H3_Motion_BoosterV2.safetensors|models/loras"
  "H3_Slop_Twerk_LoRa_V0.2_epoch_6.safetensors|models/loras"
  "H3_slop_bounce.safetensors|models/loras"
  "HMCumshot_V1.0.safetensors|models/loras"
)

# 整個資料夾直接搬的（素材類，例如參考音訊），bash drive_sync.sh 預設也會搬
# 格式同 DRIVE_MAP
WHOLE_FOLDERS=(
  "^COMFYUI_AudioInput$|input"
  "^COMFYUI_VAE_APPROX$|models/vae_approx"
)

# 自訂節點所在的 Drive 資料夾（drive_sync.sh --nodes 才會用到）
DRIVE_NODES_DIR="custom_nodes"

# 影片輸出要傳回的 Drive 資料夾
DRIVE_OUTPUT_DIR="ComfyUI_Output"

# 自動同步影片到 Drive 的間隔（分鐘），setup.sh 啟動時會一起開
AUTO_SYNC_MINUTES=5
AUTOSYNC_LOG="$WORKSPACE/autosync.log"
# 這個檔案存在 = 自動同步關閉（用 bash setup.sh sync-off / sync-on 切換）
AUTOSYNC_OFF_FLAG="$WORKSPACE/.autosync_off"

# 讓 rclone 指令找得到設定檔與執行檔
export PATH="$BIN_DIR:$PATH"
export RCLONE_CONFIG="$RCLONE_CONF"
