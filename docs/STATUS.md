# STATUS

更新：2026-11-11 · 最新 build：`0.1.0-m0+12445723`（commit 1244572，build SHA256 9b7f54b1528315b9f9f42b31eb36b30925cb0c717f43ff0df09faad93677f563；之後嘅 commit 只有文件同證據）

## Batch 狀態
| Batch | 範圍 | 狀態 | 備註 |
|---|---|---|---|
| B00 | 環境、repo、SDD 文件基線 | IMPLEMENTED | Master Plan 逐字原文待 Penny 存入；Blender 未裝（M4 先需要） |
| B01 | 最小 Web 3D demo | IMPLEMENTED · TESTED_LOCAL · WEB_EXPORTED · **DEVICE_UNVERIFIED** | 超出原定範圍：已升級為 TRK-01 山路 + 程序化車模（見 SPEC-M0-001 v1.1） |
| B02 | 物理架構實驗 | IMPLEMENTED（實驗 v2）· ADR-PHY-001 = **Proposed** | 有列明嘅實驗限制；最終決定等試車 |
| M0 Gate | iPhone 可顯示、可操作、可復位 | **BLOCKED on T5** | 需要 Penny 用真機跑 `docs/IPHONE_TEST_CHECKLIST.md` |

**已部署**：https://touge-run-five.vercel.app/ （Vercel 新專案 `touge-run`，Penny 2026-11-11 指示「接上去 vercel」）。build `0.1.0-m0+b50c4969`。
注意：Vercel 將新專案第一次部署自動設為 **production target**，唔係原本打算嘅 preview。狀態 = DEPLOYED，桌面 Chromium smoke test 通過（`evidence/web/PROD-smoke-20261111.json`）；**iPhone 未驗證，唔可以叫 PRODUCTION_VERIFIED**。重新部署：`tools/build_web.sh release && tools/deploy_vercel.sh`（加 `--prod` 先會更新正式網址）。

## 執行者紀錄
Master Plan 指定 Coordinator = Claude Fable 5.2。本 session 前半（環境、B01 第一版、commit 64a94d4 / 28a95ea）由 Claude Opus 5.5 執行，後半（review、TRK-01、B02、文件，commit 0ed24ea 起）由 Claude Fable 5.2 執行。全部審核屬 SELF_REVIEW，冇獨立審核。冇用 subagent。

## Known Issues
| ID | 級別 | 問題 | 處置 |
|---|---|---|---|
| KI-01 | P1（Gate） | iPhone Safari 完全未驗證（顯示、觸控、性能、音效限制、安全區） | 等 T5 |
| KI-02 | P2 | 冇比賽流程：冇主選單、倒數、計時、檢查點、終點判定、成績（M2） | 按里程碑 |
| KI-03 | P2 | 冇音效（M4） | 按里程碑 |
| KI-04 | P2 | UI 全英文；Web build 冇 CJK 字型（R-011） | M3 bundle OFL 字型 |
| KI-05 | P2 | 車模同場景係程序生成嘅過渡美術，唔係 Blender 正式模型；車身冇輪拱開孔 | M4；等 Penny 對現時畫面嘅意見 |
| KI-06 | P2 | 手感數值全部由自動測試定，冇人試過 | AC-015 |
| KI-07 | P3 | 長時間磨護欄時「撞牆次數」會跳好多次（接觸抖動），磨欄減速偏重 | M1 調校 |
| KI-08 | P3 | 自動駕駛 85 s 跑完 TRK-01；人手估計 100–130 s，可能短過 §6.2 目標 2–4 分鐘 | 試車後決定加長定接受 |
| KI-09 | P3 | T4 瀏覽器測試係人手驅動 Playwright，未入 repo 做可重跑腳本 | M3 前補 tests/e2e |
| KI-10 | P3 | 車頭燈 SpotLight 同地形 34.6k 三角 + 1900 棵樹對 iPhone 嘅性能影響未知 | T5 量度後決定要唔要 Low 畫質 |
| KI-11 | P3 | `../_toolchain/godot-4.7.2/tpl/`（解壓咗嘅全套 export templates，約 1.9 GB）係多餘嘅，Agent 嘅刪除被安全檢查擋咗 | Penny 可以自己刪 |

## 下一個 Batch（需要 Penny 先做 T5 / 答 Q-01–Q-03）
見交付報告 §H。

## B01c / B01d（2026-11-11）按 Penny 參考圖同「要更寫實」嘅要求改視覺
- B01c：日間、闊葉植被、平滑車身、街機 HUD（轉速錶 / 檔位 / 小地圖 / 自由行計時）。
- B01d：改用 CC0 掃描素材——PBR 柏油路（法線 + 粗糙度）、掃描地面、HDRI 天空、由掃描樹模型烘出嘅相片樹卡、實時陰影（自動降級）。
- 測試：T1 22/22、T2 7/7、T2-track 1/1（`evidence/tests/B01d-*/`）。截圖：`evidence/web/B01d-scan-*.png`。
- 只跟參考圖風格，冇用參考遊戲素材或真實車款。

- B01e：車改用授權模型 "Car Concept"（CC BY 4.0，虛構概念超跑，21.3 萬面；隱藏內飾後約 14.8 萬面）。車輪轉動 / 轉向、煞車燈已接駁。

- B02m：**選單 + 4 條賽道 + 4 架車**。賽道：MOUNTAIN PASS（山路）、FOREST RUN（森林晨霧）、SNOW RIDGE（雪地，抓地 ×0.72）、NIGHT CITY（城市夜景，樓宇外牆程序生成）。車：CONCEPT GT / DRIFT / R（同一車身、唔同塗裝同調校）+ RETRO COUPE。每條賽道 + 每架車有本機最佳時間。
- 測試：T1 24/24、T2 7/7、T2-track **4/4（四條賽道都由自動駕駛全程跑通，0 撞欄）**、引擎錯誤行 0。

- B03：每條賽道 **順行 + 逆行**（獨立最佳時間；8 次自動駕駛全程 8/8）。城市重做為 DOWNTOWN DUSK：掃描牆身材質、反射天空嘅玻璃、地舖同招牌、退台 + 天台機房、150 幢遠景天際線、行道樹、濕滑路面、黃昏斜陽陰影。
- 傳輸量實測（Vercel brotli）：wasm 9.6 MB + pck 34.8 MB ≈ **44 MB**，達 §14.3 ≤ 80 MB。

- **T5 iPhone 真機第一次回報（2026-11-11，`evidence/device/`）**：選單同行車正常、畫面顯示 FPS 60 / p95 18 ms；載入約 1 分鐘（FAIL）；Penny 指出鏡頭太遠、車輪轉動時變形。
- B04（回應真機回報）：鏡頭改為跟車速移動（之前 120 km/h 會落後 4.7 m）兼拉近；車輪顯示轉速封頂 + 高速模糊輪（消除頻閃變形），車模 LOD 門檻調高；包體瘦身——車模剔走內飾 / 引擎 / 雨刷同**所有商標貼圖**（11.8 → 6.7 MB），貼圖只出 ETC2 一套格式（pck 45.7 → 25.3 MB）；引擎 / 資源檔名每次 build 唯一，可以安全長期快取；載入畫面換成自家標題。

- B08–B10（Penny 授權 Agent 自行試、自行改）：山路街機式操控（自動甩尾、鬆手回正、入彎 / 路線輔助）、程式合成音效同輪胎白煙、車漆降反光；**完整計時賽流程**（倒數、分段、結果、紀錄、原地復位 + 罰時）。
- 測試（`evidence/tests/B10-*/`）：T1 35/35、T2 場景 8/8、T2 賽道 8/8（含「新手全油」同「推盡方向髮夾彎」門檻）、T2 賽事流程 1/1、引擎錯誤 0。
- 現時邊啲係 Agent 判斷唔到嘅：手機上嘅手感、音效好唔好聽 / 音量、iPhone FPS（上次真機 60，之後加咗 MSAA / glow / 白煙 / 音效未再量）。

- B11（2026-11-11，Penny：「全部批，自己決定、自己執行」）：甩尾連段計分（越耐倍數越高、撞欄清零、衝線結算、每條賽道每架車有最佳分）；幽靈車（自己最佳紀錄，未有紀錄時用預先烘好嘅配速車）+ 即時時間差 + 小地圖位置；駕駛畫面嘅除錯字預設隱藏（`?debug=1` 顯示）。build `0.1.0-m0+9411b2d6` 已部署正式網址。
- 測試（`evidence/tests/B11-20261111T153010Z`）：T1 42/42、T2 場景 8/8、T2 賽道 8/8、T2 賽事流程 1/1（含幽靈車存檔同重播）、引擎錯誤 0。正式網址 smoke：`evidence/web/PROD-smoke-20261111-g.json`。**iPhone 未驗證**；瀏覽器入面「自己紀錄嘅幽靈車」未實測（只有 headless 測試覆蓋）。

- B12（2026-11-11，Penny：「點解轉顏色就當第二部」）：選車清單改為四個**唔同車身**——CONCEPT GT（原有授權概念超跑）、SPORT COUPE、V8 MUSCLE、STREET SEDAN（三個 Quaternius CC0 低面數車身，`tools/prep_cars.gd` 轉換）。刪走兩個換色車同程序生成嘅 RETRO COUPE。新三架係低面數模型，細節明顯唔及概念超跑；寫實級無品牌車模要 Penny 提供檔案或者 Sketchfab 下載權限先做到。
- 測試（`evidence/tests/B12-20261111T153816Z`）：T1 42/42、T2 8/8、賽道 8/8、賽事 1/1、引擎錯誤 0（自動測試只用 CONCEPT GT 行車；另外三架只喺瀏覽器截圖核對過外觀）。

- B13（2026-11-12，Agent 自行試玩後決定）：**速度感**——85 km/h 起有風線掠過鏡頭、畫面四邊收暗、鏡頭微震，撞欄時鏡頭震一下（`game/scripts/camera/speed_fx.gd`，只係視覺，唔影響操控）。SPORT COUPE 由死白改為銀灰。配速幽靈車用現時 CONCEPT GT 調校重新烘過（1'08"–1'24"）。
- B13 修正：新增「每架車跑一圈」測試後，捉到三個低面數車身喺場景釋放（即返回選單）時會出引擎錯誤 `Parameter "material" is null`（原生 GL 同 headless 都重現到）；原因係共用嘅覆蓋材質早過網格實例被釋放，已修正並重測為 0。
- 測試（`evidence/tests/B13-20261111T235555Z`）：T1 45/45、T2 場景 8/8、T2 賽道 **11/11**（原有 8 條 + COUPE / MUSCLE / SEDAN 各自由自動駕駛跑完 TRK-01，0 撞欄）、T2 賽事 1/1、引擎錯誤 0。**iPhone 未驗證**（風線係 48 粒 CPU 粒子，預計影響細，但未量）。

- B14（2026-11-12，自主迴圈）：城市賽道舖面——招牌由純色方塊改為有「字樣」嘅燈箱 / 霓虹牌，舖面加門口、窗框、簷篷同貨架室內；路燈頭縮細並加光暈。**背景音樂**：程式合成嘅原創 150 BPM 循環（`tools/bake_audio.gd::_music`，0.56 MB），暫停選單有 MUSIC ON/OFF 並會記住。
- 測試（`evidence/tests/B14-20261112T013255Z`）：T1 46/46、T2 8/8、賽道 11/11、賽事 1/1、引擎錯誤 0。**音樂冇人聽過**（Agent 聽唔到聲，只確認到檔案生成、播放器接駁同開關儲存）；iPhone 未驗證。

- B15（2026-11-12，自主迴圈）：三架低面數車加車尾配件令輪廓各自唔同——全部有擴散器 + 雙排氣喉；SPORT COUPE 高尾翼、V8 MUSCLE 鴨尾擾流、STREET SEDAN 尾箱唇（`car_visual_builder.gd::_dress_prepared`，尺寸由車殼頂點量出嚟）。文件 TEST_MATRIX / EVIDENCE_INDEX 更新到現況。
- 測試（`evidence/tests/B15-20261112T013821Z`）：T1 46/46、T2 8/8、賽道 11/11、賽事 1/1、引擎錯誤 0。配件位置只由桌面截圖核對；iPhone 未驗證。

- B16（2026-11-12，自主迴圈）：**獎牌目標**——每條賽道每個方向按配速車時間定 GOLD（快過配速車）/ SILVER（慢 8% 內）/ BRONZE（慢 20% 內）（`game/scripts/race/medals.gd`）；選單顯示現有獎牌同下一個目標時間，結果畫面顯示攞到嘅獎牌。順手補咗測試漏洞：單元測試檔 parse 失敗之前會被靜靜跳過，而家計做 FAIL。
- 測試（`evidence/tests/B16-20261112T014034Z` + 之後單獨重跑賽事流程 1/1）：T1 50/50、T2 8/8、賽道 11/11、賽事 1/1、引擎錯誤 0。結果畫面嘅獎牌行未喺瀏覽器影到相（要完整跑一圈）；獎牌門檻未有真人試過難度。

- B17（2026-11-12，自主迴圈）：選單展示台——鏡頭拉近、加冷色輪廓光同紅色地台邊環、地台改啞面；選單播同一段背景音樂（跟 MUSIC 開關）。新增 `tools/smoke_prod.sh`：可重跑嘅部署核對，逐個檔案比對正式網址同本機 build 嘅 SHA-256，並檢查 `index.html` 唔會被快取（唯讀 HTTP GET）。
- 測試（`evidence/tests/B17-20261112T014510Z`）：T1 50/50、T2 8/8、賽道 11/11、賽事 1/1、引擎錯誤 0。瀏覽器行車檢查仍然係人手驅動 Playwright（本機冇裝 playwright 套件，冇加新依賴）。

- B18（2026-11-12，自主迴圈）：樹木、灌木同草叢加**風吹擺動**（`foliage.gdshader` 頂點位移，樹腳唔郁、樹冠擺，各棵相位唔同），場景唔再係靜止佈景。
- 測試（`evidence/tests/B18-20261112T014807Z`）：T1 50/50、T2 8/8、賽道 11/11、賽事 1/1、引擎錯誤 0。瀏覽器暫停狀態下連影兩張，樹木區域像素有變（即有擺動）；擺幅啱唔啱只有截圖判斷，iPhone 未驗證。

**同目標嘅差距（如實）**
- 「PS4 GT 級」喺 iPhone Safari WebGL 2 做唔到；現時大約係 PS3 早期水平。
- 車係概念超跑，唔係參考圖嗰種 90 年代日系跑車；冇內飾可見、冇透明玻璃。
- 冇速度模糊、冇 AO、冇反射探針；樹係平面卡片。

**文件**：TEST_MATRIX / EVIDENCE_INDEX 已於 2026-11-12 更新到 build 6fe4a879；SPEC-M0-001 加咗現況註記（內文保留作 M0 歷史）。

**新增風險**
- 包體積：總計約 89 MB **未壓縮**（wasm 39.5 MB gzip 後約 10 MB；貼圖已係壓縮格式）。§14.3 目標係「傳輸量 ≤ 80 MB」，實際傳輸量要部署後量——**未量度**。車模 .glb 仲包住冇用到嘅內飾網格同貼圖，可以再瘦。
- 車模 14.8 萬面對 iPhone 可能偏重（有自動 LOD，未驗證）。
- iPhone 性能完全未量：實時陰影、2 張 2048×1024 樹卡、4096×2048 天空。有自動降級，但未喺真機驗證過。
- 樹木係平面卡片，貼近或者由上方睇會穿崩。
- 選單喺手機尺寸嘅掣高約 40 CSS px，低過 §8.5 建議嘅 56 px；未做專門手機選單版面。
- 城市樓宇仍然係方盒體量 + shader 外牆（已有真材質同玻璃反射），冇真實建築模型、冇路牌 / 車輛 / 行人等街道細節。
- 車輛嘅「三架 CONCEPT」外形一樣；要真正唔同車身需要更多授權車模（見交付說明）。
