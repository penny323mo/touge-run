# iPhone 真機測試清單（T5）— M0 Gate

狀態：**DEVICE_UNVERIFIED**（Agent 冇辦法操作 iPhone；以下要 Penny 親手做）

## 0. 開網址
方法 A（最快，同一個 Wi-Fi；**未確認** iOS 會唔會因為唔係 HTTPS 而拒絕）：
```bash
cd ~/AgentTrinity/initialX/TougeRun
tools/build_web.sh release          # 如果 build/web 唔存在
python3 tools/serve.py 8060         # 已經有一個喺度跑緊就唔使再開
ipconfig getifaddr en0              # Mac 嘅 LAN IP
```
iPhone Safari 開 `http://<Mac IP>:8060/`。
方法 B（正式途徑）：批准開新 Vercel Preview 專案後，用 HTTPS preview 網址。

記低：iPhone 型號、iOS 版本、畫面最底嗰行 build 字（例如 `v0.1.0-m0 · afd99139`）。

> 2026-11-11 更新：轉向已改為**左邊浮動搖桿**（左半畫面任何位置落指，左右拖），FPS / 手指數顯示喺畫面最底嗰行細字。下表「◀ ▶」請理解為「搖桿向左 / 向右」；多指時底部會顯示例如 `2 finger(s) STICK(-0.60)+GAS`。

## 1. 逐項試（每項寫 PASS / FAIL + 一句現象）
| # | 動作 | 預期 | AC |
|---|---|---|---|
| 1 | 開網址，等載入 | 見到山路同車，唔係黑畫面；記低大約幾多秒 | AC-001 |
| 2 | 直揸手機 | 出現 "Rotate your phone to landscape" 遮罩，遊戲暫停 | AC-011 |
| 3 | 打橫，撳 RESUME | 遮罩消失；掣冇被劉海 / Home 橫條遮住 | AC-011 |
| 4 | 右手撳住 GAS | 車向前；左上角顯示 `1 finger(s) GAS` | AC-002 |
| 5 | GAS 唔放，左手撳 ◀ 再撳 ▶ | 車轉向；顯示 `2 finger(s) LEFT+GAS` / `RIGHT+GAS` | AC-002 |
| 6 | GAS + ▶ 唔放，再加 DRIFT（三指） | 顯示 `3 finger(s) RIGHT+GAS+DRIFT`；左上角狀態變 DRIFTING | AC-002 / AC-003 |
| 7 | 漂移中改撳相反方向 | 車尾收返，狀態返 GRIP | AC-003 |
| 8 | BRAKE + 轉向 | 減速同時轉到向 | AC-002 |
| 9 | 撳住 GAS，手指慢慢滑出個掣 | 油門放開（顯示 0 finger） | §8.5 |
| 10 | 撳住 GAS，上滑返主畫面，等 5 秒再返 Safari | 遊戲係暫停狀態；撳 RESUME 之後車**唔會**自己加速 | AC-010 |
| 11 | 撳 RESET | 車返起點、車速 0 | M0-5 |
| 12 | 連續揸 2 分鐘，睇左上角 `FPS xx  p95 xx ms` | FPS ≥ 30、p95 ≤ 50 ms（記低實際數字） | AC-017 |
| 13 | 有冇：雙擊放大、長按彈選單、畫面被拖動 | 全部唔應該發生 | §8.5 |

## 2. 主觀感受（AC-015 / AC-016，直接講）
- 轉向太快 / 太慢？漂移易唔易入、收唔收得返？
- 速度感夠唔夠？鏡頭遠近啱唔啱？
- 畫面睇唔睇得清條路？邊度最「假」？

## 3. 回報方法
影低畫面（截圖或錄屏）+ 將上面表格結果貼返畀 Agent。FAIL 項目請講明喺邊個動作之後出現。
