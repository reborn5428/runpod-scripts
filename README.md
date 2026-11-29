# RunPod ComfyUI 操作手冊

用 RunPod 跑 ComfyUI，模型從 Google Drive 搬過來，影片傳回 Drive。

> 📌 **已經設定好了、只想看每天怎麼用 → [每日操作小抄](每日操作.md)**

| 檔案 | 用途 |
|---|---|
| `setup.sh` | 安裝並啟動 ComfyUI |
| `drive_sync.sh` | 從 Google Drive 搬模型 |
| `pack_output.sh` | 把影片傳回 Drive 或打包下載 |
| `config.sh` | 設定（Drive 資料夾要搬到哪裡） |

---

## 第一次（只做一次）

### 1. 註冊與儲值
1. 到 https://www.runpod.io 註冊，用 Google 帳號登入最簡單
2. 左邊 **Billing** → 儲值 25 美元

### 2. 租永久硬碟
1. 左邊 **Storage** → **New Network Volume**
2. **Data Center**：選一個有大顯存 GPU 的地點，看右邊 Availability 選 **Med** 以上的（目前用的是 **EUR-IS-1**，有 RTX PRO 6000）
3. **Name**：`comfyui`
4. **Size**：`150`
5. **Create**

### 3. 開機器（Pod）
1. 在剛建的硬碟旁按 **Deploy**（或左邊 **Pods** → **Deploy**，並選這個硬碟）
2. GPU 選 **RTX PRO 6000**（96 GB 顯存；A100 在 EUR-IS-1 沒有）
3. Template 選 **RunPod PyTorch**
4. 按 **Set overrides**，在 **Exposed HTTP ports** 第一格填 `8888`、下一格填 `8188`（一格一個，不能用逗號）
5. **Deploy On-Demand**

### 4. 拿到腳本
機器開好後：**Connect** → **Jupyter Lab** → **Terminal**，貼上：

```bash
cd /workspace
git clone https://github.com/reborn5428/runpod-scripts
```

> 這個 repo 是 Private，clone 會要你登入。兩種解法挑一個：
> - **最簡單**：到 GitHub 把 repo 改成 Public（Settings → 最下面 Change visibility）。腳本裡沒有密碼或鑰匙，公開也安全。
> - **不想公開**：在 GitHub 網頁按 **Code → Download ZIP**，在 Jupyter 左邊進入 `workspace` 資料夾，把 zip 拖進去，然後在 Terminal 執行
>   `cd /workspace && python3 -m zipfile -e runpod-scripts-main.zip . && mv runpod-scripts-main runpod-scripts`

### 5. 安裝 ComfyUI（約 15～30 分鐘）
```bash
cd /workspace/runpod-scripts
bash setup.sh
```
看到「ComfyUI 已啟動！」就完成了。

### 6. 給 Drive 鑰匙（要用電腦）
**在你的 Windows 電腦上：**
1. 到 https://rclone.org/downloads/ 下載 **Windows / Intel/AMD 64 Bit**
2. 解壓縮，打開解壓出來的資料夾
3. 在資料夾上方的網址列輸入 `cmd` 按 Enter，會跳出黑色視窗
4. 輸入：`rclone authorize "drive"` 按 Enter
5. 瀏覽器會打開 Google 登入頁，登入後按「允許」
6. 黑色視窗會出現：
   ```
   Paste the following into your remote machine --->
   （一長串文字）
   <---End paste
   ```
7. 把中間那一長串文字**整段複製**

**回到 RunPod 的 Terminal：**
```bash
bash drive_sync.sh --setup
```
貼上剛剛複製的文字，按 Enter，看到「鑰匙設定成功」就好。

### 7. 確認資料夾對應（不會真的搬）
```bash
bash drive_sync.sh --list
```
它會列出每個 Drive 資料夾會搬到 ComfyUI 的哪裡，以及裡面的前幾個檔案。
**如果位置不對**，把畫面截圖給 Claude，或自己改 `config.sh` 裡的 `DRIVE_MAP`。

### 8. 搬模型
```bash
bash drive_sync.sh
```
只會搬 `config.sh` 裡 `WANTED_FILES` 列出的檔案（工作流程實際用到的），以及 `WHOLE_FOLDERS` 列的整個資料夾（`COMFYUI_AudioInput` → input、`COMFYUI_VAE_APPROX` → models/vae_approx）。
要加新模型：在 `WANTED_FILES` 照格式多加一行，再跑一次 `bash drive_sync.sh`，已經搬過的會跳過。
真的要整包搬：`bash drive_sync.sh --all`（全部約 210 GB，硬碟要先加大）。

### 9. 安裝自訂節點
```bash
bash drive_sync.sh --nodes
bash setup.sh stop && sleep 5 && bash setup.sh
```
它會讀 Drive 上 `custom_nodes` 裡每個節點的 GitHub 網址，**改從 GitHub 下載最新版**（直接從 Drive 搬幾千個小檔案會被 Google 限速）。
找不到網址的節點，或工作流程打開後還有紅色節點：在 ComfyUI 右上角 **Manager → Install Missing Custom Nodes** 補裝。

> 💡 **省錢**：第 5～9 步（安裝、搬模型、裝節點）都用不到 GPU。可以先開一台便宜的機器掛同一個硬碟來做，做完 Stop，要生成影片時再開 RTX PRO 6000。

---

## 之後每次使用

```bash
cd /workspace/runpod-scripts
bash setup.sh
```
然後 RunPod 網頁 → **Connect** → 等 Port 8188 變 **Ready** → 點 **HTTP Service** 打開 ComfyUI。
> 一般視窗出現 403 的話，改用**無痕視窗**（Ctrl+Shift+N）開同一個網址。

### 影片傳到 Drive（自動同步，目前預設關閉）
打開後，`setup.sh` 啟動時會一起開**自動同步**：每 5 分鐘把新影片傳到 Drive 的 `ComfyUI_Output`（間隔可在 `config.sh` 的 `AUTO_SYNC_MINUTES` 改）。
- 生成完直接關機也沒關係：影片留在永久硬碟，下次開機自動補傳
- 想立刻傳：`bash pack_output.sh`
- 打包下載：`bash pack_output.sh --video`（只打包影片）或 `--zip`（整個 output）
- 下載確認後清空：`bash pack_output.sh --clean`（會先問你確認）
- 不想自動傳：`bash setup.sh sync-off`（以後開機也維持關閉）；要再打開：`bash setup.sh sync-on`

### ⚠️ 最後一定要關機器
RunPod 網頁 → **Pods** → 你的機器 → **Stop**。
不關的話會一直扣錢（RTX PRO 6000 每小時約 2.7 美元）。

下次要用：Pods → **Start**，再跑 `bash setup.sh`。
如果 Start 時顯示 **Your Pod's GPUs are no longer available**：選 **Automatically migrate your Pod data**，會自動開一台一樣設定的新機器（ComfyUI 網址會變，從 Connect 點進去）。舊機器用 **⋮ → Terminate** 刪掉即可，永久硬碟不會刪。

| 按鈕 | 永久硬碟 |
|---|---|
| Pod 的 **Stop** | ✅ 保留 |
| Pod 的 **Terminate** | ✅ 保留 |
| Storage 頁面的 **Delete** | ❌ **全部不見，不要按** |

---

## 常用指令

| 指令 | 做什麼 |
|---|---|
| `bash setup.sh` | 啟動 ComfyUI 和影片自動同步 |
| `bash setup.sh stop` | 停止 ComfyUI |
| `bash setup.sh status` | 看 ComfyUI、自動同步有沒有在跑，硬碟用了多少 |
| `bash setup.sh log` | 看 ComfyUI 的記錄（出錯時用，Ctrl+C 離開） |
| `bash drive_sync.sh` | 從 Drive 同步新模型（已經有的會跳過） |
| `bash pack_output.sh` | 影片傳回 Drive |
| `bash pack_output.sh --video` | 只打包影片成 zip，從 Jupyter 下載 |
| `bash pack_output.sh --clean` | 清空 output 和 zip（下載確認後再用） |
| `bash setup.sh sync-on` / `sync-off` | 打開／關閉自動傳 Drive |

## 要記得的事
- **機器**：不關會一直扣錢，用完一定要 Stop
- **硬碟**：關機也會每月扣約 10.5 美元；**帳戶餘額歸零的話硬碟可能被刪除**，要一直留一點錢
- 硬碟不夠大：Storage 頁面可以加大（只能加大不能縮小）
