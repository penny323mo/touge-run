# TEST MATRIX

更新：2026-11-24 · Build `0.1.0-m0+7797e5a0`（正式網址 https://touge-run-five.vercel.app/） · Reviewer：Coordinator（**SELF_REVIEW**，未有獨立審核）

## 層級結果（最新一次：`evidence/tests/B160-20261124-053805/`）
| 層級 | 內容 | 結果 | 環境 |
|---|---|---|---|
| T0 | import / parse | PASS | Godot 4.7.2 headless，macOS 27.0，Mac mini |
| T1 | 單元（上列之外加：網上房間 / 結果判定、控制設定、路邊物件離路（建築、植物、煞車牌、箭咀牌、地標）、車身合併 draw cost、植物分格等） | 150 PASS / 150 RUN | 同上 |
| T2 場景 | 測試場：落地、直線、復位、撞牆、上落坡、漂移、車輪對位、暫停 | 9 PASS / 9 RUN | 同上，真 Godot 物理 |
| T2 賽道 | 全部賽道 × 順 / 逆行自動駕駛全程 + 其他車款跑圈；含撞欄、卡欄脫困、新手全油、鍵盤髮夾彎、煞車牌 | 30 PASS / 30 RUN | 同上 |
| T2 賽事 | 倒數→計時→分段→衝線→結果→重試→幽靈車 | 1 PASS / 1 RUN | 同上 |
| T2 模式 | VS 電腦（含罰時判定）、簡易、車流、追逐、領跑、拉力、選單、甩尾、網上對戰（兩個 NetLink） | 各 1 PASS / 1 RUN（9 套） | 同上 |
| — | T2 日誌入面嘅引擎 ERROR 行 | 0 | `tools/test.sh` 有任何 ERROR 即判失敗 |
| T3 | Web export + manifest + 部署核對 | PASS | `evidence/builds/BUILD_MANIFEST-<commit>.json`（每次部署）；`tools/smoke_prod.sh` 逐檔比對正式網址 SHA-256（36 / 36，含按需下載嘅內容包） |
| T4 | 桌面瀏覽器（Playwright Chromium）：正式網址選單、行車、觸控模擬（CDP）、四種視窗尺寸（1280×590、844×390、951×640、668×902） | 每次部署人手驅動（`evidence/web/PROD-smoke-*.txt` / `.json`）；**未做成可重跑嘅瀏覽器腳本** | Apple Silicon，ANGLE Metal |
| T5 | iPhone / iPhone Duo 真機 | **只有一次用戶回報（2026-11-11，B03 build，普通 iPhone）**；B04–B160 全部 **DEVICE_UNVERIFIED**（期間 Penny 有用手機試玩並口頭回報手感／視覺問題，但冇量度數字）；iPhone Duo 從未喺真機行過 | `evidence/device/` |
| T6 | 用戶試玩 | Penny 持續回饋（輔助強度、撞欄懲罰、煙、音效、尾燈、車漆、載入），逐項修正；未有完整一輪結構化試玩 | — |

## 18 個 AC
**9 PASS（列明層級內） / 18 TOTAL · 9 未完成**。PASS 只代表「喺列明嘅層級通過」，唔代表 iPhone 通過。

| AC | 內容 | 狀態 | 已有證據 / 欠缺 |
|---|---|---|---|
| AC-001 | iPhone Safari 入到遊戲冇黑畫面 | PARTIAL（T5 一次） | 2026-11-11 真機截圖：選單同行車正常；之後嘅 build 未喺真機睇過 |
| AC-002 | iPhone 多指油門 + 轉向 + 漂移 | NOT_RUN（T5） | T1 邏輯 PASS、T4 CDP 三指 PASS（舊 build）；浮動搖桿改版後未有真機確認 |
| AC-003 | 入彎、漂移、反軚、回正，冇無限 spin | PASS（T1/T2） | drift 劇本、亂數輸入 fuzz、引擎內漂移測試 |
| AC-004 | 30 / 60 FPS 物理冇重大差異 | PASS（T1） | 30/60/120 Hz 終點差測試 |
| AC-005 | 護欄碰撞：唔穿、唔彈飛、唔永久卡死 | PASS（T2） | 測試場牆 + TRK-01 護欄 + 卡欄脫困 |
| AC-006 | 上落坡貼地，唔穿路面 | PASS（T2） | 坡道測試 + 全部賽道全程「最大低於路面」檢查 |
| AC-007 | Checkpoint 順序 | PASS（T1/T2） | RaceDirector 單元測試 + 賽事流程測試 |
| AC-008 | 倒數→計時→終點→結果→重試 | PASS（T2） | `run_race_flow.gd` |
| AC-009 | 復位到合法位置 + 懲罰 | PASS（T2） | 原地復位 + 罰時（賽事流程測試） |
| AC-010 | Safari 背景 / 返回：暫停、油門唔卡 | NOT_RUN（T5） | T2 blur 測試 PASS；欠真機切 App |
| AC-011 | 橫直切換冇錯位 | NOT_RUN（T5） | 桌面模擬直向出遮罩並暫停；欠真機 |
| AC-012 | 候選版連續 5 次全流程 | NOT_RUN | 自動測試每次跑 1 次全流程；未做連續 5 次、亦未喺瀏覽器做 |
| AC-013 | Build 可追溯到 commit | PASS（T3） | 每次部署有 manifest；`window.__tougeRun.build` 顯示 commit |
| AC-014 | 非自製資產有授權 | PASS | `licenses/LICENSE_LEDGER.md`：Poly Haven（CC0）、Car Concept（CC BY 4.0，已署名、商標貼圖已剔走）、Quaternius 車身（CC0）；音效 / 音樂全部程式合成 |
| AC-015 | 用戶認可手感 | NOT_RUN | 街機化操控（B08–B10）之後未有用戶回饋 |
| AC-016 | 完整首版視覺，唔用白模 | PARTIAL | 掃描材質、授權車模、四條主題賽道已做；用戶目標「PS4 GT 級」未達（見 STATUS 差距） |
| AC-017 | iPhone + 桌面性能達標 | PARTIAL | 桌面中位 120 FPS、p95 8.33 ms；手機模擬（CPU ×4）120 FPS、長賽道 0 卡頓；每格 draw call 約 170–230、三角形約 23–46 萬（B144–B158 減咗約 40%）；iPhone 只有 B03 一次（60 FPS / p95 18 ms）。`?debug=1` 可喺真機睇 FPS |
| AC-018 | 新玩家 30 秒內識玩 | NOT_RUN | 自動「新手全油」測試可完成賽道，但未有真人測試 |
