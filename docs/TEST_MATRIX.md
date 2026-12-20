# TEST MATRIX

## 2026-12-13　輔助中點、每日分段同雙人房

[試跑數據及雙方畫面](../evidence/web/assist-rematch-20261213/index.html) · [測試摘要](../evidence/web/assist-rematch-20261213/tests/summary.txt) · [正式站核對](../evidence/web/assist-rematch-20261213/production.json)

- 轉向同自動煞車各自調整。0 關閉，5 套用上一版 7 級嘅轉向、甩尾門檻、收油及煞車增益，10 保留上限。0–5、5–10 各自線性插值。1–4 級依照今次要求加入漸進煞車。舊存檔嘅 7 讀成 5，其他級別保留，儲存新版偏好後再揀 7 亦會保留。以三條路各跑 11 級，對比上版同一路線 7 級，逐彎及整圈數據相同。
- 每日挑戰保留原本日期同距離網址。自選附上首 100 個檢查點嘅累計毫秒，資料無效就略過並提示。回戰重置自己嘅時間，保留好友目標。開發測試局無法分享個人成績。
- 網戰雙方確認完賽後可以換位、轉到下一條路或新開三局兩勝。P1 選擇、P2 確認，每場交換頭位。短暫失聯保留原位 15 秒，逾時釋放。先收到另一方成績都要等自己完成先判定。延誤起跑、重收結算、離場同短暫中斷有獨立驗證。
- 50 個離線賽道案例用本輪首個測試副本完成，之後只調整雙人房顯示、起跑同釋放房間。其餘 13 套用最終遊戲檔案重跑，合計 258 項通過。網戰用同一部 Mac 上兩個獨立 WebKit 環境及隔離頻道。實體 iPhone 鎖屏、換網、多指、發熱及真人試玩仍未驗收。

2026-11-26 嘅歷史部署 `dpl_F9v4BrhdyXYdNfmap7Ls8nPdKnRb`，build SHA-256 `cf5fcc995893ec5ab7640ce60cf808de087652fef0dda9f1a06107df10449d8b`。

## 2026-12-02 入彎提示、分段練習同每日拉力

- 雪谷下坡順走嘅箭嘴由 0 增至 19，午夜山道長版由 122 減至 53。幾何測試覆蓋 21 條路線嘅順走同逆走，檢查路牌正面朝向入彎前 35 米嘅車道，同隧道口保持距離。[雪谷修改前](../evidence/web/play-features-20261202-snow-before.jpg) · [同機位修改後](../evidence/web/play-features-20261202-snow-after.jpg)
- 計時賽完賽後可以重練一段。有齊個人最佳分段時，會揀今次相對自己紀錄失時最多嗰段。首次完賽就揀用時最長嗰段。分段練習獨立計時及保存。重試可再練同一段，「完整賽道」可返回正式計時。[計時賽整合測試](../evidence/tests/play-features-final-20261202/t2_race.json) · [分段練習結算畫面](../evidence/web/play-features-20261202-practice.jpg)
- 每日拉力以澳門日期固定路線同車款，重試同開分享連結會重現該日組合。當日最遠距離獨立於自由拉力儲存。[拉力整合測試](../evidence/tests/play-features-final-20261202/t2_rally.json) · [試玩版瀏覽器紀錄](../evidence/web/PLAYTEST-features-20261202.json)
- 155 個單元測試、9 個場景案例、50 個賽道案例同其餘整合套件全部通過。試玩版 39 個公開檔案已逐一核對 SHA-256。[回歸結果](../evidence/tests/play-features-final-20261202/summary.log) · [Build manifest](../evidence/builds/BUILD_MANIFEST-play-features-2aea984806e3.json)

## 2026-12-01 三條新賽道試玩版

- 主選單有 14 條賽道，另有 7 條長版。海岸爬坡長 1,812 米，有 8 個彎；森林連彎長 1,583 米，有 8 個彎同一段 140 米隧道；雪谷下坡長 1,876 米，有 9 個彎。
- CONCEPT GT 跟配速線完成三條賽道嘅順走同逆走，六次都零撞欄。順走用最高轉向同煞車輔助全油門，分別以 50.03、48.47 同 58.55 秒完成，同樣零撞欄。[賽道測試](../evidence/tests/courses-20261201/t2_track.json) · [輔助測試](../evidence/tests/courses-20261201/t2_easy.json)
- 手機選單採用三欄五行，每條賽道嘅地形獨立下載。[選單截圖](../evidence/web/courses-20261201-menu.jpg) · [WebKit 試玩紀錄](../evidence/web/PLAYTEST-courses-20261201.json)

## 2026-11-27 轉向同自動煞車 0–10 級試玩版

- 兩項可以獨立加減。CONCEPT GT 嘅轉向 0、1、2、3、4、5 級分別跟隨彎道曲率嘅 0%、0.5%、1%、1.5%、2%、2.5%。5 對應舊弱，10 對應舊中（14%）。8 秒固定輸入髮夾彎對照，轉向 10、自動煞車 0 同舊中嘅位置、車速、車頭方向同碰欄次數吻合。
- 固定 60 Hz、山道 661.7 米，同一車速 108 km/h 入彎。已鬆油、計劃要求全煞車時，頭四級自動煞車輸入分別係 0.33%、1.60%、4.28%、8.80%。同一位置踩盡油門時，頭四級只輕收油。另用同一個全油門車手，兩項設定由 0 至 10 各跑一轉，全數完成。兩項都設 10 嘅成績係 63.35 秒、零撞欄。[逐級數據](../evidence/web/PLAYTEST-assist-levels-20261127.json)
- iPhone 13 橫向 WebKit 模擬，主選單改到轉向 4、煞車 2 後，快速試玩讀到相同數值。賽中逐格點按、兩端限位、恢復行車同重新載入亦通過。[試玩版控制面板](../evidence/web/assist-levels-20261127.png)
- 152 個單元測試、9 個場景案例、44 個賽道案例同其餘所有整合套件通過，引擎錯誤為零。[回歸結果](../evidence/tests/assist-levels-20261127/summary.log)
- Vercel 試玩版 `dpl_699WbiZPS8zAKJn6Zm96DHyWue1A` 嘅 36 個公開檔案經分享連結逐一核對 SHA-256。[Build manifest](../evidence/builds/BUILD_MANIFEST-assist-levels-b8a4baa17af0.json)

## 2026-11-26 光影試玩版

- iPhone 13 橫向 WebKit 模擬，CONCEPT GT 停喺 TRK-01 同一個 650 米彎位，分別影日間、黃昏同夜間。夜間彎前同一小塊無標線路面，平均灰階由 11.45 升到 59.33（0–255）。[同機位前後對照](../evidence/web/lighting-20261126-comparison.jpg)
- 高畫質日間、黃昏同夜間各跑一次，兩版各採樣 100 幀。行車時修改前 p95 為 18 ms，修改後為 17–18 ms。另驗證低畫質日間、夜間及雨地。實體 iPhone 幀時間待量度。[瀏覽器數據](../evidence/web/PLAYTEST-lighting-20261126.json)
- Godot 匯入、151 個單元測試、44 個賽道案例及其餘整合套件全部通過。試玩版 `dpl_DTrGEzaJRJMmHMazPsiCjVcvCDNi` 36 個公開檔案逐一核對 SHA-256，分享連結可直接開夜賽。[回歸結果](../evidence/tests/lighting-20261126/summary.log) · [Build manifest](../evidence/builds/BUILD_MANIFEST-lighting-c88c444c6dba.json)

## 2026-11-26 轉向、煞車及車尾鏡頭試玩版

山道順行、CONCEPT GT、乾地、固定 60 Hz。每次都用同一個全油門測試車手按前方道路轉向。表內係完成時間同撞欄次數。[前後基準數據](../evidence/web/PLAYTEST-handling-20261126.json)

| 設定 | 舊試玩版 | 新試玩版 |
|---|---|---|
| 弱轉向＋自動煞車 | 83.10 秒，0 次 | 63.43 秒，0 次 |
| 強轉向＋自動煞車 | 78.30 秒，0 次 | 63.65 秒，0 次 |
| 轉向及煞車輔助關閉 | 61.27 秒，41 次 | 65.42 秒，28 次 |

- 11 條基本賽道嘅強轉向＋自動煞車測試全部零撞欄、零重置。150 個單元測試、44 個賽道案例同其餘整合測試全部通過。[回歸結果](../evidence/tests/handling-camera-verified-20261126/summary.log)
- iPhone 13 橫向 WebKit 模擬，用同一部車喺山道 650 米位置停低對照。車尾鏡頭後移 1.5 米、升高 0.65 米。[修改前](../evidence/web/handling-camera-20261126-before.png) · [試玩版](../evidence/web/handling-camera-20261126-preview.png)

## 2026-11-26 試玩定案

- 試玩版 `dpl_Fjo57BefzwyT6D9DTmJA17Xatqu9` 嘅 36 個公開資源經分享連結逐檔核對 SHA-256，全部吻合。[Build manifest](../evidence/builds/BUILD_MANIFEST-playtest-f094581adfec.json)
- WebKit 模擬 iPhone 13 橫向，撳標題畫面，再撳「快速試玩」就進入山道計時賽。CONCEPT GT 可用油門、暫停同繼續。舊版標題會請求兩個合共 3,800,608 bytes 嘅車款包，快速試玩全程額外內容包請求為零。另經自選車房揀 AERO POD 同海岸公路，兩個指定內容包載入後開賽。[瀏覽器實測](../evidence/web/PLAYTEST-final-20261126-browser.json)
- Godot 4.7.2 匯入通過，150/150 單元、9/9 場景、44/44 賽道案例及全部賽事與選單測試通過。[回歸結果](../evidence/tests/playtest-final-20261126/summary.log)

## 2026-11-26 修正驗證

- Godot 4.7.2 本機實跑，T0 通過，T1 150/150，T2 場景 9/9、賽道 44/44、賽事 1/1、其餘九套各 1/1。賽道包括 11 條基本路線及 7 條長版各自嘅順逆行，另加 8 次指定車款跑圈。車流賽道卡、拉力練習紀錄同清除紀錄後重新載入均有回歸檢查。[測試日誌](../evidence/tests/review-fixes-20261126T042614Z/summary.log)
- 用故意中斷斷言嘅測試驗證 T1，runner 回傳 exit 1，JSON 記低出錯檔案同行號。[預期失敗結果](../evidence/tests/review-fixes-20261126T042614Z/expected-runtime-error.json)
- 正式網址 36 個檔案 SHA-256 全部吻合。Chrome 載入 TRK-06 同 AERO POD 嘅版本化內容包後進入比賽。今次未做 iPhone 真機 T5。[Build manifest](../evidence/builds/BUILD_MANIFEST-review-fixes-cf5fcc995893.json)、[部署核對](../evidence/web/PROD-review-fixes-20261126-smoke.txt)、[瀏覽器結果](../evidence/web/PROD-review-fixes-20261126-browser.json)
- macOS WebKit 27.2 模擬 iPhone 13 橫向，成功解碼正式首頁指定嘅 180×180 紅色 CONCEPT GT 圖示。TRK-06 同 AERO POD 載入後進入比賽，雙指油門同轉向可同時生效，放手後兩項輸入歸零，觸控暫停同繼續亦通過。[WebKit 實測紀錄](../evidence/web/PROD-review-fixes-20261126-webkit.json)

## B160 層級結果（`evidence/tests/B160-20261124-053805/`）
| 層級 | 內容 | 結果 | 環境 |
|---|---|---|---|
| T0 | import / parse | PASS | Godot 4.7.2 headless，macOS 27.0，Mac mini |
| T1 | 單元（上列之外加：網上房間 / 結果判定、控制設定、路邊物件離路（建築、植物、煞車牌、箭咀牌、地標）、車身合併 draw cost 等） | 150 PASS / 150 RUN | 同上 |
| T2 場景 | 測試場：落地、直線、復位、撞牆、上落坡、漂移、車輪對位、暫停 | 9 PASS / 9 RUN | 同上，真 Godot 物理 |
| T2 賽道 | 11 條基本賽道順逆行共 22 次，另加 8 次指定車款跑圈；7 條可選長版未計入 B160 | 30 PASS / 30 RUN | 同上 |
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
