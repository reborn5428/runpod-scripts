#!/usr/bin/env bash
# =========================================================
#  安裝並啟動 ComfyUI
#  第一次：自動安裝到永久硬碟（約 15～30 分鐘）
#  之後：直接啟動（約 1～2 分鐘）
#
#  用法：
#    bash setup.sh          安裝（如果還沒裝）並啟動
#    bash setup.sh stop     停止 ComfyUI
#    bash setup.sh status   看 ComfyUI 有沒有在跑、硬碟用量
#    bash setup.sh log      看 ComfyUI 的即時記錄（按 Ctrl+C 離開）
#    bash setup.sh sync-off 關閉影片自動同步到 Drive
#    bash setup.sh sync-on  打開影片自動同步到 Drive
# =========================================================
set -euo pipefail
source "$(dirname "$0")/config.sh"

say() { echo -e "\n\033[1;36m==> $*\033[0m"; }
warn() { echo -e "\033[1;33m[注意] $*\033[0m"; }

check_volume() {
  if [ ! -d "$WORKSPACE" ]; then
    warn "找不到 $WORKSPACE，這台 Pod 沒有掛上永久硬碟。請重開 Pod 並選擇 Network Volume。"
    exit 1
  fi
  if ! mountpoint -q "$WORKSPACE" 2>/dev/null; then
    warn "$WORKSPACE 看起來不是永久硬碟，關機後裝的東西可能會不見。開 Pod 時記得選 Network Volume。"
  fi
}

disk_usage() {
  say "永久硬碟用量"
  echo "目前使用：$(du -sh "$WORKSPACE" 2>/dev/null | cut -f1)（上限是你建立硬碟時設定的大小）"
}

is_running() { pgrep -f "main.py.*--port $COMFY_PORT" >/dev/null 2>&1; }
autosync_running() { pgrep -f "bash .*autosync.sh" >/dev/null 2>&1; }

start_autosync() {
  if [ -f "$AUTOSYNC_OFF_FLAG" ]; then
    say "影片自動同步是關閉的（要打開：bash setup.sh sync-on）"
    return
  fi
  if [ ! -f "$RCLONE_CONF" ]; then
    warn "還沒設定 Drive 鑰匙，影片不會自動同步（設定方式：bash drive_sync.sh --setup）"
    return
  fi
  if autosync_running; then
    say "影片自動同步已經在跑了（每 $AUTO_SYNC_MINUTES 分鐘傳到 Drive 的 $DRIVE_OUTPUT_DIR）"
    return
  fi
  nohup bash "$(dirname "$0")/autosync.sh" >>"$AUTOSYNC_LOG" 2>&1 &
  say "已開啟影片自動同步：每 $AUTO_SYNC_MINUTES 分鐘傳到 Drive 的 $DRIVE_OUTPUT_DIR"
}

install_system_tools() {
  # Pod 每次重開，系統工具都會清空，所以每次都檢查一下
  if ! command -v ffmpeg >/dev/null 2>&1; then
    say "安裝 ffmpeg（影片輸出需要）"
    (apt-get update -qq && apt-get install -y -qq ffmpeg) >/dev/null 2>&1 \
      || warn "ffmpeg 安裝失敗，影片輸出可能會出問題"
  fi
}

install_comfyui() {
  say "第一次安裝 ComfyUI 到永久硬碟（約 15～30 分鐘，請不要關掉視窗）"

  if [ ! -d "$COMFY_DIR/.git" ]; then
    git clone https://github.com/comfyanonymous/ComfyUI.git "$COMFY_DIR"
  fi

  if [ ! -x "$VENV_DIR/bin/python" ]; then
    python3 -m venv "$VENV_DIR"
  fi
  "$VENV_DIR/bin/pip" install -q --upgrade pip

  say "安裝 PyTorch"
  "$VENV_DIR/bin/pip" install -q torch torchvision torchaudio \
    --index-url https://download.pytorch.org/whl/cu130

  say "安裝 ComfyUI 需要的套件"
  "$VENV_DIR/bin/pip" install -q -r "$COMFY_DIR/requirements.txt"

  say "安裝 ComfyUI-Manager（可在畫面上補裝缺少的節點）"
  if [ ! -d "$COMFY_DIR/custom_nodes/ComfyUI-Manager" ]; then
    git clone https://github.com/ltdrdata/ComfyUI-Manager.git \
      "$COMFY_DIR/custom_nodes/ComfyUI-Manager"
  fi
  "$VENV_DIR/bin/pip" install -q -r "$COMFY_DIR/custom_nodes/ComfyUI-Manager/requirements.txt" || true

  touch "$COMFY_DIR/.installed"
  say "ComfyUI 安裝完成"
}

start_comfyui() {
  if is_running; then
    say "ComfyUI 已經在跑了"
    return
  fi
  say "啟動 ComfyUI"
  cd "$COMFY_DIR"
  nohup "$VENV_DIR/bin/python" main.py --listen 0.0.0.0 --port "$COMFY_PORT" \
    >"$LOG_FILE" 2>&1 &

  echo -n "等待 ComfyUI 開好"
  for _ in $(seq 1 120); do
    if curl -s "http://127.0.0.1:$COMFY_PORT" >/dev/null 2>&1; then
      echo
      say "ComfyUI 已啟動！"
      echo "回到 RunPod 網頁 → 這台 Pod 的 Connect → 點 HTTP Service [Port $COMFY_PORT]"
      return
    fi
    if ! is_running; then
      echo
      warn "ComfyUI 啟動失敗，最後的記錄如下："
      tail -n 30 "$LOG_FILE"
      exit 1
    fi
    echo -n "."
    sleep 2
  done
  echo
  warn "等了 4 分鐘還沒開好，用 bash setup.sh log 看記錄"
}

case "${1:-start}" in
  start)
    check_volume
    mkdir -p "$BIN_DIR"
    install_system_tools
    [ -f "$COMFY_DIR/.installed" ] || install_comfyui
    start_comfyui
    start_autosync
    disk_usage
    ;;
  stop)
    if is_running; then pkill -f "main.py.*--port $COMFY_PORT"; say "ComfyUI 已停止"
    else say "ComfyUI 本來就沒在跑"; fi
    ;;
  status)
    if is_running; then say "ComfyUI 正在執行"; else say "ComfyUI 沒有在跑"; fi
    if autosync_running; then
      say "影片自動同步正在跑，最近的記錄："
      tail -n 3 "$AUTOSYNC_LOG" 2>/dev/null
    else
      say "影片自動同步沒有在跑"
    fi
    disk_usage
    ;;
  log)
    tail -f "$LOG_FILE"
    ;;
  sync-off)
    touch "$AUTOSYNC_OFF_FLAG"
    pkill -f "bash .*autosync.sh" 2>/dev/null || true
    say "已關閉影片自動同步（以後開機也不會自動開）"
    echo "想傳的時候手動執行：bash pack_output.sh"
    ;;
  sync-on)
    rm -f "$AUTOSYNC_OFF_FLAG"
    start_autosync
    ;;
  *)
    echo "用法：bash setup.sh [start|stop|status|log|sync-on|sync-off]"
    exit 1
    ;;
esac
