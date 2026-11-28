#!/usr/bin/env bash
# =========================================================
#  從 Google Drive 搬模型到永久硬碟
#
#  用法：
#    bash drive_sync.sh --setup   第一次：貼上 Drive 鑰匙（token）
#    bash drive_sync.sh --list    先看 Drive 上有哪些資料夾、會搬到哪裡（不會真的搬）
#    bash drive_sync.sh           只搬 config.sh 裡 WANTED_FILES 列的檔案（已經有的會跳過）
#    bash drive_sync.sh --all     整個資料夾全部搬（很大，硬碟要夠）
#    bash drive_sync.sh --nodes   另外把 Drive 的 custom_nodes 也搬過來並安裝
# =========================================================
set -euo pipefail
source "$(dirname "$0")/config.sh"

say() { echo -e "\n\033[1;36m==> $*\033[0m"; }
warn() { echo -e "\033[1;33m[注意] $*\033[0m"; }

install_rclone() {
  if command -v rclone >/dev/null 2>&1; then return; fi
  say "安裝 rclone 到永久硬碟（只需要一次）"
  mkdir -p "$BIN_DIR"
  local tmp; tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/rclone.zip" https://downloads.rclone.org/rclone-current-linux-amd64.zip
  python3 -m zipfile -e "$tmp/rclone.zip" "$tmp"
  cp "$tmp"/rclone-*-linux-amd64/rclone "$BIN_DIR/rclone"
  chmod +x "$BIN_DIR/rclone"
  rm -rf "$tmp"
}

setup_token() {
  install_rclone
  mkdir -p "$(dirname "$RCLONE_CONF")"
  echo
  echo "請在你的電腦上執行：  rclone authorize \"drive\""
  echo "登入 Google、按允許之後，電腦畫面會出現："
  echo "    Paste the following into your remote machine --->"
  echo "    （一長串文字）"
  echo "    <---End paste"
  echo "把中間那一長串文字整段複製，貼在這裡，然後按 Enter："
  echo
  local raw token
  read -r raw
  if ! token="$(printf '%s' "$raw" | python3 "$(dirname "$0")/parse_token.py")"; then
    warn "貼上的內容看起來不對。請把 ---> 和 <---End paste 中間那一整段貼上，再執行一次 bash drive_sync.sh --setup"
    exit 1
  fi
  cat >"$RCLONE_CONF" <<EOF
[$REMOTE]
type = drive
scope = drive
token = $token
EOF
  chmod 600 "$RCLONE_CONF"
  if rclone lsf "$REMOTE:" --dirs-only --max-depth 1 >/dev/null 2>&1; then
    say "鑰匙設定成功！可以連到你的 Drive 了"
  else
    warn "鑰匙存好了，但連不到 Drive。請重新在電腦跑一次 rclone authorize \"drive\" 再設定"
    exit 1
  fi
}

need_token() {
  install_rclone
  if [ ! -f "$RCLONE_CONF" ]; then
    warn "還沒設定 Drive 鑰匙，請先執行：bash drive_sync.sh --setup"
    exit 1
  fi
}

# 依照對應表，在 Drive 最上層找出符合的資料夾
resolve_folders() {
  local all; all="$(rclone lsf "$REMOTE:" --dirs-only --max-depth 1 | sed 's:/$::')"
  local entry pattern dest name
  for entry in "${DRIVE_MAP[@]}"; do
    pattern="${entry%%|*}"
    dest="${entry#*|}"
    name="$(echo "$all" | grep -E "$pattern" | head -n 1 || true)"
    echo "${name}|${dest}|${pattern}"
  done
}

list_plan() {
  need_token
  say "Drive 上的資料夾 → 會搬到 ComfyUI 的哪裡"
  local name dest pattern
  while IFS='|' read -r name dest pattern; do
    if [ -z "$name" ]; then
      printf '  %-30s → 找不到符合 %s 的資料夾\n' "(沒有)" "$pattern"
    else
      local size
      size="$(rclone size "$REMOTE:$name" 2>/dev/null | grep -i 'total size' | sed 's/.*: *//' || true)"
      printf '  %-30s → %-28s %s\n' "$name" "$dest" "$size"
      echo "      裡面的前幾個檔案："
      { rclone lsf "$REMOTE:$name" --max-depth 1 2>/dev/null || true; } | head -n 5 | sed 's/^/        /' || true
    fi
  done < <(resolve_folders)
}

sync_selected() {
  need_token
  if [ ! -d "$COMFY_DIR" ]; then
    warn "還沒安裝 ComfyUI，請先執行：bash setup.sh"
    exit 1
  fi

  say "在 Drive 資料夾裡找需要的檔案（含子資料夾，需要一點時間）"
  local index; index="$(mktemp)"
  local name dest pattern
  while IFS='|' read -r name dest pattern; do
    [ -n "$name" ] || continue
    echo "  搜尋 $name ..."
    rclone lsf -R --files-only --format "sp" --separator "|" "$REMOTE:$name" 2>/dev/null \
      | grep -v '\.ipynb_checkpoints/' \
      | sed "s:|:|$name/:" >>"$index" || true
  done < <(resolve_folders)

  local entry fname target match size path total=0 found=() missing=()
  for entry in "${WANTED_FILES[@]}"; do
    fname="${entry%%|*}"
    target="${entry#*|}"
    match="$(FNAME="$fname" awk -F'|' '{ n = split($2, p, "/"); if (p[n] == ENVIRON["FNAME"]) { print; exit } }' "$index")"
    if [ -z "$match" ]; then
      missing+=("$fname")
      continue
    fi
    size="${match%%|*}"
    path="${match#*|}"
    total=$((total + size))
    found+=("$path|$target|$fname|$size")
  done
  rm -f "$index"

  say "找到 ${#found[@]} 個，合計約 $(awk -v b="$total" 'BEGIN { printf "%.1f GB", b / 1e9 }')"
  for entry in "${found[@]}"; do
    IFS='|' read -r path target fname size <<<"$entry"
    printf '  %-55s → %s\n' "$fname" "$target"
  done
  if [ ${#missing[@]} -gt 0 ]; then
    warn "Drive 上找不到這些檔案（請確認檔名或放在哪個資料夾）："
    printf '    %s\n' "${missing[@]}"
  fi

  for entry in "${found[@]}"; do
    IFS='|' read -r path target fname size <<<"$entry"
    say "搬 $fname"
    mkdir -p "$COMFY_DIR/$target"
    rclone copyto "$REMOTE:$path" "$COMFY_DIR/$target/$fname" \
      --drive-chunk-size 64M --multi-thread-streams 8 \
      --stats 30s --stats-one-line -P
  done
  sync_whole_folders
  say "模型搬完了"
  echo "永久硬碟目前使用：$(du -sh "$WORKSPACE" 2>/dev/null | cut -f1)（上限是你建立硬碟時設定的大小）"
}

# 素材資料夾整包搬（例如參考音訊 → ComfyUI/input）
sync_whole_folders() {
  local all; all="$(rclone lsf "$REMOTE:" --dirs-only --max-depth 1 | sed 's:/$::')"
  local entry pattern dest name
  for entry in "${WHOLE_FOLDERS[@]}"; do
    pattern="${entry%%|*}"
    dest="${entry#*|}"
    name="$(echo "$all" | grep -E "$pattern" | head -n 1 || true)"
    if [ -z "$name" ]; then
      warn "Drive 上找不到符合 $pattern 的資料夾，跳過"
      continue
    fi
    say "搬整個資料夾 $name → $dest"
    mkdir -p "$COMFY_DIR/$dest"
    rclone copy "$REMOTE:$name" "$COMFY_DIR/$dest" \
      --exclude '.ipynb_checkpoints/**' --transfers 8 --stats 30s --stats-one-line -P
  done
}

sync_models() {
  need_token
  if [ ! -d "$COMFY_DIR" ]; then
    warn "還沒安裝 ComfyUI，請先執行：bash setup.sh"
    exit 1
  fi
  local name dest pattern
  while IFS='|' read -r name dest pattern; do
    if [ -z "$name" ]; then
      warn "Drive 上找不到符合 $pattern 的資料夾，跳過"
      continue
    fi
    say "搬 $name → $dest"
    mkdir -p "$COMFY_DIR/$dest"
    rclone copy "$REMOTE:$name" "$COMFY_DIR/$dest" \
      --transfers 8 --checkers 16 --drive-chunk-size 64M \
      --stats 30s --stats-one-line -P
  done < <(resolve_folders)
  sync_whole_folders
  say "模型搬完了"
  echo "永久硬碟目前使用：$(du -sh "$WORKSPACE" 2>/dev/null | cut -f1)（上限是你建立硬碟時設定的大小）"
}

sync_nodes() {
  need_token
  # 節點有幾千個小檔案，直接從 Drive 搬會被 Google 限速（要好幾天）。
  # 所以只從 Drive 讀每個節點的 .git/config 拿到 GitHub 網址，再從 GitHub 下載最新版。
  say "讀取 Drive 上 $DRIVE_NODES_DIR 的節點清單，改從 GitHub 安裝"
  local n url failed=()
  cd "$COMFY_DIR/custom_nodes"
  while read -r n; do
    case "$n" in __pycache__|ComfyUI-Manager|"") continue ;; esac
    if [ -d "$n" ]; then
      echo "  - $n 已經裝過，跳過"
      continue
    fi
    url="$( { rclone cat "$REMOTE:$DRIVE_NODES_DIR/$n/.git/config" 2>/dev/null || true; } | awk '/url = /{print $3; exit}')"
    if [ -z "$url" ]; then
      failed+=("$n（Drive 上沒有記錄 GitHub 網址）")
      continue
    fi
    say "安裝 $n"
    if ! git clone -q --depth 1 "$url" "$n"; then
      failed+=("$n（從 GitHub 下載失敗）")
      continue
    fi
    if [ -f "$n/requirements.txt" ]; then
      "$VENV_DIR/bin/pip" install -q -r "$n/requirements.txt" || warn "$n 的套件沒有全部裝成功"
    fi
    if [ -f "$n/install.py" ]; then
      (cd "$n" && "$VENV_DIR/bin/python" install.py) || warn "$n 的 install.py 有錯誤，通常不影響使用"
    fi
  done < <(rclone lsf "$REMOTE:$DRIVE_NODES_DIR" --dirs-only | sed 's:/$::')

  if [ ${#failed[@]} -gt 0 ]; then
    warn "這些節點沒裝到，請在 ComfyUI 的 Manager → Install Missing Custom Nodes 補裝："
    printf '    %s\n' "${failed[@]}"
  fi
  say "節點裝完了，請重新啟動 ComfyUI：bash setup.sh stop && sleep 5 && bash setup.sh"
}

case "${1:-}" in
  --setup) setup_token ;;
  --list)  list_plan ;;
  --nodes) sync_nodes ;;
  --all)   sync_models ;;
  "")      sync_selected ;;
  *) echo "用法：bash drive_sync.sh [--setup|--list|--all|--nodes]"; exit 1 ;;
esac
