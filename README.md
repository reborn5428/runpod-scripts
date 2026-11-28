# RunPod ComfyUI 操作手冊

用 RunPod 跑 ComfyUI，模型從 Google Drive 搬過來，影片傳回 Drive。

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
2. **Data Center**：選一個有 **A100** 的地點（最好 L40S、H100 也有）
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
只會搬 `config.sh` 裡 `WANTED_FILES` 列出的檔案（工作流程實際用到的），以及 `COMFYUI_AudioInput` 整個資料夾（搬到 ComfyUI 的 input）。
要加新模型：在 `WANTED_FILES` 照格式多加一行，再跑一次 `bash drive_sync.sh`，已經搬過的會跳過。
真的要整包搬：`bash drive_sync.sh --all`（全部約 210 GB，硬碟要先加大）。

### 9.（需要的話）搬自訂節點
如果打開 ComfyUI 後節點顯示紅色（缺少），有兩種方法：
- 在 ComfyUI 右上角 **Manager → Install Missing Custom Nodes**
- 或從 Drive 的 `custom_nodes` 搬：`bash drive_sync.sh --nodes`

---

## 之後每次使用

```bash
cd /workspace/runpod-scripts
bash setup.sh
```
然後 RunPod 網頁 → **Connect** → 等 Port 8188 變 **Ready** → 點 **HTTP Service** 打開 ComfyUI。
> 一般視窗出現 403 的話，改用**無痕視窗**（Ctrl+Shift+N）開同一個網址。

### 生成完後
```bash
bash pack_output.sh          # 傳回 Drive 的 ComfyUI_Output（推薦）
bash pack_output.sh --zip    # 或：打包成 zip，從 Jupyter 下載
```

### ⚠️ 最後一定要關機器
RunPod 網頁 → **Pods** → 你的機器 → **Stop**。
不關的話會一直扣錢（RTX PRO 6000 每小時約 2.7 美元）。

---

## 常用指令

| 指令 | 做什麼 |
|---|---|
| `bash setup.sh` | 啟動 ComfyUI |
| `bash setup.sh stop` | 停止 ComfyUI |
| `bash setup.sh status` | 看有沒有在跑、硬碟用了多少 |
| `bash setup.sh log` | 看 ComfyUI 的記錄（出錯時用，Ctrl+C 離開） |
| `bash drive_sync.sh` | 從 Drive 同步新模型（已經有的會跳過） |
| `bash pack_output.sh` | 影片傳回 Drive |

## 要記得的事
- **機器**：不關會一直扣錢，用完一定要 Stop
- **硬碟**：關機也會每月扣約 10.5 美元；**帳戶餘額歸零的話硬碟可能被刪除**，要一直留一點錢
- 硬碟不夠大：Storage 頁面可以加大（只能加大不能縮小）
