# EVO 1 實證索引

所有相對目錄由 [evidence/web/evolution-20261219](../../../evidence/web/evolution-20261219/) 起計。圖中係實際啟動嘅遊戲。除說明嘅停車角度比較外，動態證據由實際輸入或明示嘅遊戲內領航取得。測試隔離本機存檔，原始資料唔包含正式帳戶。

| 門檻 | 原始證據 | 解讀 |
|---|---|---|
| B0 | [Web 身分](../../../evidence/web/evolution-20261219/baseline/BUILD_MANIFEST.json) · [兩份還原檔雜湊](../../../evidence/web/evolution-20261219/baseline/CHECKSUMS) · [驗證](../../../evidence/web/evolution-20261219/baseline/restore.log) | source.tar.gz 對 source.json，web.tar.gz 對 SHA256SUMS。還原到空目錄，唔覆蓋工作樹 |
| G1、V4–5 | [首次遊玩](../../../evidence/web/evolution-20261219/baseline/play/first.webm) · [逐點紀錄](../../../evidence/web/evolution-20261219/baseline/play/first.json) · [聲音](../../../evidence/web/evolution-20261219/baseline/audio/game.wav) | 快速試玩 TRK-01 同混音 TRK-06 分兩次取樣，唔對齊當同一段 |
| V1–3 | [16 組截圖與參數](../../../evidence/web/evolution-20261219/baseline/scenes/) | 同名 jpg 和 json 配對，追車角度優先 |
| G2、G4 | [設定、賽事、對戰及拉力](../../../evidence/web/evolution-20261219/baseline/modes/) | 有領航嘅測試只用作重現畫面、對手活動及流程 |
| G3、G5 | [有效圈](../../../evidence/web/evolution-20261219/baseline/player/valid-finish.jpg) · [輸入樣本](../../../evidence/web/evolution-20261219/baseline/player/samples.json) · [重開](../../../evidence/web/evolution-20261219/baseline/player/reload.json) | 實際觸控與鍵盤，自動化導引，無內建領航 |
| P1 | [4 圈](../../../evidence/web/evolution-20261219/baseline/laps/) · [觸控及進程](../../../evidence/web/evolution-20261219/baseline/input-metal/input.json) | 獨立運行，讀像素時間只用作回饋代理 |

## R1 接觸與復位

- [舊物理 24 例](../../../evidence/web/evolution-20261219/baseline/rail-extended/rail.log) · [候選 24 例](../../../evidence/web/evolution-20261219/r1-final/suite/rail.log) · [每幀數值](../../../evidence/web/evolution-20261219/r1-final/suite/rail.json) · [原版全套](../../../evidence/web/evolution-20261219/baseline/suite/all.log)。舊版無 scraping_wall()，僅在測試腳本查詢接觸時改用 is_on_wall()，速度、命令、碰數及時間判定一致。
- [失敗嘅頂欄圈](../../../evidence/web/evolution-20261219/rail-a/suite/rail-lap.json) · [修正後比較](../../../evidence/web/evolution-20261219/r1-final/suite/rail-lap.json)。放手時間擴至 21–29 幀，預加速 140–153 幀，舊候選 [17 次重複](../../../evidence/web/evolution-20261219/r1/suite/sweep.log)，[修正後 0 次](../../../evidence/web/evolution-20261219/r1-final/suite/sweep.log)。
- [三指舊版](../../../evidence/web/evolution-20261219/baseline/touch/) · [重試前](../../../evidence/web/evolution-20261219/r1/touch/) · [兩側重驗](../../../evidence/web/evolution-20261219/r1-final/touch/) · [錄音對照數據](../../../evidence/web/evolution-20261219/r1-final/audio/mix.json)。滾動搖桿、油門同手掣都經 Chromium 接觸點輸入，唔代表真機觸屏。

## R2 光影與接地

- [原版 16 景](../../../evidence/web/evolution-20261219/baseline/scenes/) → [R2 16 景](../../../evidence/web/evolution-20261219/r2-shade/scenes/)。原版高密度[實拍局部](../../../evidence/web/evolution-20261219/baseline/detail/)係另一次擷取，對照時讀對應 JSON，原圖保持不變。
- [首輪玻璃](../../../evidence/web/evolution-20261219/r2-glass/scenes/)、[路肩](../../../evidence/web/evolution-20261219/r2-road/scenes/)、[光向](../../../evidence/web/evolution-20261219/r2-key/scenes/)、[回歸](../../../evidence/web/evolution-20261219/r2-shade/suite/)。
- [原版 5 段](../../../evidence/web/evolution-20261219/baseline/drive/) → [R2 5 段](../../../evidence/web/evolution-20261219/r2-shade/drive/)。比較 JSON 實際時間及位置，影片有分開錄製，唔作逐像素同步或測 FPS。

### R2B · G6 及 V6

- [六種原版路況](../../../evidence/web/evolution-20261219/baseline/experience/) → [第二次混音](../../../evidence/web/evolution-20261219/flow-b/experience/) · [第三彎實拍](../../../evidence/web/evolution-20261219/flow-e/experience/chain-18700.jpg) · [失手、甩尾、隧道及連段聲壓](../../../evidence/web/evolution-20261219/flow-e/experience/mix-report.json)。MediaRecorder 直取遊戲畫布及 Web Audio，無後配音，非揚聲器及咪高峰量度。全程片段與同名 JSON 可對時間。
- [實車物理判定](../../../evidence/web/evolution-20261219/flow-e/suite/) · [初版回歸](../../../evidence/web/evolution-20261219/flow-a-check/suite/)。失敗版本保留在 flow-a 至 flow-d。用 tests/e2e/evolution/experience.cjs、check_mix.py 及 tests/integration/run_corner_exits.gd 重現。

### R3 · G2、V4–5、V7

- [9 組介面及 JSON](../../../evidence/web/evolution-20261219/r3f/ui/) · [出彎靜音](../../../evidence/web/evolution-20261219/r3f/ui/saved.json) · [下載失敗後成功](../../../evidence/web/evolution-20261219/r3f/ui/download.json) · [取消](../../../evidence/web/evolution-20261219/r3f/ui/cancel-back.jpg)。WebKit 實際 taps，設定重開使用同一隔離 origin。桌面及各尺寸畫面獨立檢視，模擬結果不代表真機。
- [首次畫面](../../../evidence/web/evolution-20261219/r3d/play/first.webm) · [出彎及連段](../../../evidence/web/evolution-20261219/r3d/experience/) · [最終水霧與雪地](../../../evidence/web/evolution-20261219/r3f/experience/) · [窄屏首次未過](../../../evidence/web/evolution-20261219/r3e/suite/unit.log) → [通過](../../../evidence/web/evolution-20261219/r3f/suite/unit.log)。FOV、車速、勝負同輔助物理無刻意改動。

### R4 · G3、G5、G6b

- [舊流程原始圈、新圈、練習、返回與重開](../../../evidence/web/evolution-20261219/r4a/migrate/) · [場景回歸](../../../evidence/web/evolution-20261219/r4a/suite/race_flow.log) · [原子更新測試](../../../evidence/web/evolution-20261219/r4-core/suite/unit.log)。單元用測試檔，Web 由頁面起步，CDP 控制實際方向與油門，唔注入進度。原始 404 參考 r4a/attempt-route，唔計通過。

### R4b · G7

- [九場實體賽事](../../../evidence/web/evolution-20261219/r4b/suite/series.json) · [第一二場過關、第三場失手](../../../evidence/web/evolution-20261219/r4c/weekly/) · [同一個隔離 profile 直接續關](../../../evidence/web/evolution-20261219/r4c-retry/weekly/) · [自由計時仍無個人紀錄](../../../evidence/web/evolution-20261219/r4c-retry/weekly/free-after-series.json)。錄影同名 JSON 含觸控前後狀態。錄影用瀏覽器畫面，唔含音軌。星期始於 2026-12-14。

### R4d–R5g · 衝線、對手、好友

- [三場結算及再次進入](../../../evidence/web/evolution-20261219/r4d/weekly/) · [衝線後引擎及胎聲](../../../evidence/web/evolution-20261219/r5e/weekly/) · [對手聲像、方位及駕駛](../../../evidence/web/evolution-20261219/r5c/rivals/)
- [初次模式行車](../../../evidence/web/evolution-20261219/r5c/mode-laps/) · [發現終點卡頓](../../../evidence/web/evolution-20261219/r5c/finish/) · [處理後](../../../evidence/web/evolution-20261219/r5f/finish/) · [守位賽及特殊模式](../../../evidence/web/evolution-20261219/r5f/mode-laps/)
- [邀請連結](../../../evidence/web/evolution-20261219/r5f/links/) · [發出方本機產生](../../../evidence/web/evolution-20261219/r5g/send/) · [第二個隔離瀏覽器接收](../../../evidence/web/evolution-20261219/r5g/receive/)。冇傳訊息俾其他人。

### R5h–R6i · C++ 車身演進

- [舊車體試加尾飾](../../../evidence/web/evolution-20261219/r5h/fleet/) · [拒收版 97ecd376](../../../evidence/web/evolution-20261219/r5l/fleet/) · [拒收版車檔及遊戲還原包](../../../evidence/web/evolution-20261219/r5l/recovery/)
- [車輪與燈組](../../../evidence/web/evolution-20261219/r6d/junction/fleet.jpg) · [原始行車影像](../../../evidence/web/evolution-20261219/r6d/moving/) · [拉花](../../../evidence/web/evolution-20261219/r6e/junction/fleet.jpg) · [整車角度、切換及轉色](../../../evidence/web/evolution-20261219/r6h/switch/)
- [玻璃修正前](../../../evidence/web/evolution-20261219/r6h/fleet/coupe.jpg) · [修正後](../../../evidence/web/evolution-20261219/r6i/fleet/coupe.jpg) · [圖庫負向測試](../../../evidence/web/evolution-20261219/r6i/public-check/faults.log)

### R6j–R6r · 直屏、車身、冷起動及換車

- [寫入故障](../../../evidence/web/evolution-20261219/r6j/suite/menu.log) · [九個操作版面](../../../evidence/web/evolution-20261219/r6l/orbit/) · [早期出現卡頓嘅連續錄影](../../../evidence/web/evolution-20261219/r6l/take/continuous.webm)
- [銀色長軸 GT 舊版](../../../evidence/web/evolution-20261219/r6h/switch/liner-side.jpg) → [延長車頂後](../../../evidence/web/evolution-20261219/r6n/view/liner-side.jpg) · [純色](../../../evidence/web/evolution-20261219/r6n/view/liner-plain.png) · [六架車幾何](../../../evidence/web/evolution-20261219/r6n/geometry/)
- [桌面白車舊版](../../../evidence/web/evolution-20261219/r6l/orbit/desktop/open.jpg) → [光位修正](../../../evidence/web/evolution-20261219/r6n/orbit/desktop/open.jpg) · [同一區域近全白像素及亮度](../../../evidence/web/evolution-20261219/r6n/studio-light.jsonl)
- [重複下載試驗](../../../evidence/web/evolution-20261219/r6q/cache-probe.json) · [撤回預載後](../../../evidence/web/evolution-20261219/r6r/cache-probe.json) · [WebKit 同 Chromium 真實 GET](../../../evidence/web/evolution-20261219/r6r/first-request.log)

### R6s　平板、計時器及配對

- [原控制列](../../../evidence/web/evolution-20261219/r6r/packaged/orbit/tablet/open.jpg) · [重現失敗](../../../evidence/web/evolution-20261219/r6s-red/suite/menu.log) · [修正後](../../../evidence/web/evolution-20261219/r6s/check/tablet/open.jpg) · [色板](../../../evidence/web/evolution-20261219/r6s/check/tablet/paint.jpg) · [獨立覆核範圍](../../../evidence/web/evolution-20261219/final/review.md)
- [舊 HUD](../../../evidence/web/evolution-20261219/r6r/starts/) · [新 HUD](../../../evidence/web/evolution-20261219/r6s/starts/) · [實際重啟後](../../../evidence/web/evolution-20261219/r6s/starts/phone/still.jpg) · [車房進入賽道](../../../evidence/web/evolution-20261219/final/preflight/liner-driving.jpg)
- [遊戲 7987d84a](../../../evidence/web/evolution-20261219/r6s/BUILD_MANIFEST.json) · [含對照圖 99c195a7](../../../evidence/web/evolution-20261219/final/BUILD_MANIFEST.json) · [圖庫錯誤注入](../../../evidence/web/evolution-20261219/r6s/public-check/faults.log) · [公開入口預檢](../../../evidence/web/evolution-20261219/final/preflight/readback.json)
- [C++17 及車檔讀回](../../../evidence/web/evolution-20261219/r6s/code/vehicles.log) · [全部引擎測試](../../../evidence/web/evolution-20261219/r6s/suite/full-run.log) · [護欄](../../../evidence/web/evolution-20261219/r6s/suite/t2_rail.json) · [出彎](../../../evidence/web/evolution-20261219/r6s/suite/t2_corner_exits.json) · [舊存檔升級再開](../../../evidence/web/evolution-20261219/final/migrate/reload.json)
- [開工時版本對照 44 組](../../../evidence/web/evolution-20261219/r6s/v-original/compare.html) · [被拒收版本對照 44 組](../../../evidence/web/evolution-20261219/r6s/junction/compare.html) · [前斜角](../../../evidence/web/evolution-20261219/r6s/public-check/front.jpg) · [後斜角](../../../evidence/web/evolution-20261219/r6s/public-check/fleet.jpg) · [光影](../../../evidence/web/evolution-20261219/r6s/public-check/lights.jpg)

### R6s 行車及 R7 聲音

- [R6s 六車行車對照](../../../evidence/web/evolution-20261219/final/before-after.mp4) · [起點及時間位置](../../../evidence/web/evolution-20261219/final/before-after.json) · [舊車片](../../../evidence/web/evolution-20261219/baseline/ride/) · [R6s 候選](../../../evidence/web/evolution-20261219/final/ride/) · [R6s 車房間距](../../../evidence/web/evolution-20261219/final/garage-report.md)
- [TOFU 著色器診斷](../../../evidence/web/evolution-20261219/r6s/shader-diagnostic/webkit-phone.json) · [首次處理兩種材質後嘅結果](../../../evidence/web/evolution-20261219/r7b/pacing/) · [原本八架車嘅錄音](../../../evidence/web/evolution-20261219/r6s/voice-control/)
- [缺少獨立車聲](../../../evidence/web/evolution-20261219/r7a/red-unit.log) · [第一版實拍音](../../../evidence/web/evolution-20261219/r7a/engine-comparison.m4a) · [調整後](../../../evidence/web/evolution-20261219/r7b/engine-comparison.m4a) · [前後數值](../../../evidence/web/evolution-20261219/r7b/engine-comparison.json)
- [合成及重建](../../../tools/audio/motors/README.md) · [六車模型重建驗證](../../../evidence/web/evolution-20261219/r7c/code/vehicles.log) · [PCM 讀回](../../../evidence/web/evolution-20261219/r7c/code/motors.log) · [車包分配](../../../evidence/web/evolution-20261219/r7c/pack-size.log)
- [缺檔測試條件](../../../evidence/web/evolution-20261219/r7c/fallback/fixture.json) · [回退實拍](../../../evidence/web/evolution-20261219/r7c/fallback/muscle.webm) · [讀數](../../../evidence/web/evolution-20261219/r7c/fallback/observed.json)。只喺隔離副本改一個資源名，讀出嘅原清單標示來源遊戲。絕無用呢份測試包交付。

### R7c　Owner 可以直接核對嘅資料

- [六車實錄入口](../../../evidence/web/evolution-20261219/index.html) · [前次試作同新版行車比較](../../../evidence/web/evolution-20261219/release/previous/before-after.mp4) · [開工前正式版同新版行車比較](../../../evidence/web/evolution-20261219/release/before-after.mp4) · [車庫連續實拍，無聲](../../../evidence/web/evolution-20261219/release/garage.mp4)
- [六款引擎舊新交替](../../../evidence/web/evolution-20261219/release/engine-comparison.m4a) · [獨立原音](../../../evidence/web/evolution-20261219/release/listen/) · [實際油門、轉速及車包](../../../evidence/web/evolution-20261219/release/voices/) · [數值](../../../evidence/web/evolution-20261219/release/engine-comparison.json)
- [甩尾同四連彎實錄](../../../evidence/web/evolution-20261219/release/exits.mp4) · [鏡頭來源及出彎時刻](../../../evidence/web/evolution-20261219/release/exits.json) · [未剪聲畫](../../../evidence/web/evolution-20261219/release/exits/) · [左右擦欄](../../../evidence/web/evolution-20261219/release/touch/) · [原版觸控](../../../evidence/web/evolution-20261219/baseline/touch/)
- [開工時正式版 44 對](../../../evidence/web/evolution-20261219/compare.html) · [前次試作 44 對](../../../evidence/web/evolution-20261219/r7c/junction/compare.html) · [公開圖庫 17 對](../../../evidence/web/evolution-20261219/play/web/compare.html) · [六款前斜角](../../../evidence/web/evolution-20261219/r7c/public-check/front.jpg) · [六款斜後](../../../evidence/web/evolution-20261219/r7c/public-check/fleet.jpg)
- [直接開啟前準備](../../../evidence/web/evolution-20261219/play/launch.command) 會在本機核對檔案再開啟 127.0.0.1 端口 51445。以 file 開啟嘅圖庫內「360° 睇車」使用該端口。上面六車實錄頁嘅圖片、短片及聲音直接讀本地，去正式遊戲及車房先打開網站。
- [影片逐格讀秒](../../../evidence/web/evolution-20261219/release/clocks/README.md) · [上次試作時間](../../../evidence/web/evolution-20261219/release/previous/before-after.json) · [原版時間](../../../evidence/web/evolution-20261219/release/before-after.json) · [首次白車錄影間距](../../../evidence/web/evolution-20261219/release/ride-gap/spacing.jsonl) · [第二次](../../../evidence/web/evolution-20261219/release/ride-gap-2/spacing.jsonl) · [分開工作後](../../../evidence/web/evolution-20261219/release/ride/spacing.jsonl)
- [本地入口原本會拉長車身](../../../evidence/web/evolution-20261219/release/viewer-stretched/mobile-liner.jpg) · [比例測試先失敗](../../../evidence/web/evolution-20261219/release/viewer-stretched/ratios-red.log) · [修正後](../../../evidence/web/evolution-20261219/release/viewer/mobile-liner.jpg) · [桌面](../../../evidence/web/evolution-20261219/release/viewer/desktop-opening.jpg)

### R7c　驗收記錄

- [遊戲清單](../../../evidence/web/evolution-20261219/r7c/BUILD_MANIFEST.json) · [連比較頁嘅清單](../../../evidence/web/evolution-20261219/release/BUILD_MANIFEST.json) · [工作樹、匯出同封包](../../../evidence/web/evolution-20261219/release/inputs.log) · [獨立覆核範圍](../../../evidence/web/evolution-20261219/release/review.md) · [先行驗證](../../../evidence/web/evolution-20261219/release/preflight/readback.json)
- [全套測試](../../../evidence/web/evolution-20261219/r7c/suite/full-run.log) · [極近車欄及 45 度碰撞](../../../evidence/web/evolution-20261219/r7c/suite/t2_scene.log) · [輕擦時機](../../../evidence/web/evolution-20261219/r7c/suite/t2_rail.json) · [出彎判斷](../../../evidence/web/evolution-20261219/r7c/suite/t2_corner_exits.json) · [多人房](../../../evidence/web/evolution-20261219/r7c/suite/t2_online.log)
- [手機開賽、暫停、重新開始](../../../evidence/web/evolution-20261219/release/play/) · [載入、重試、設定組合](../../../evidence/web/evolution-20261219/release/ui/) · [11 條實際進入路徑](../../../evidence/web/evolution-20261219/release/direct/results.json) · [九種尺寸](../../../evidence/web/evolution-20261219/release/orbit/) · [過光讀數](../../../evidence/web/evolution-20261219/release/studio-light.jsonl)
- [原版有效圈](../../../evidence/web/evolution-20261219/release/migrate/original-finish.jpg) · [升級後圈](../../../evidence/web/evolution-20261219/release/migrate/updated-finish.jpg) · [練習過後復原](../../../evidence/web/evolution-20261219/release/migrate/restored.json) · [發起挑戰](../../../evidence/web/evolution-20261219/release/send/invitation.json) · [接收挑戰](../../../evidence/web/evolution-20261219/release/receive/receive-finish.jpg) · [重練回場](../../../evidence/web/evolution-20261219/release/receive/practice-replay.json)
- [週賽三場](../../../evidence/web/evolution-20261219/release/weekly/) · [領章](../../../evidence/web/evolution-20261219/release/weekly/complete.jpg) · [三段衝線實拍](../../../evidence/web/evolution-20261219/release/weekly/endings/) · [手動轉向、煞停、光照轉換](../../../evidence/web/evolution-20261219/release/moving/) · [十段混音](../../../evidence/web/evolution-20261219/release/experience/mix-report.json)

### 影片、對照頁同第一組量度

- [前次試作對照](../../../evidence/web/evolution-20261219/release/previous/before-after.mp4) · [開工時正式版對照](../../../evidence/web/evolution-20261219/release/before-after.mp4) · [讀秒記錄](../../../evidence/web/evolution-20261219/release/clocks/README.md) · [不完整時間序列，已停用](../../../evidence/web/evolution-20261219/release/first-timing/)
- [本機六車入口](../../../evidence/web/evolution-20261219/index.html) · [未放大](../../../evidence/web/evolution-20261219/release/viewer-zoom/mobile-uncropped.jpg) · [放大](../../../evidence/web/evolution-20261219/release/viewer-zoom/mobile-opening.jpg) · [桌面檢查](../../../evidence/web/evolution-20261219/release/viewer-zoom/desktop.json) · [手機檢查](../../../evidence/web/evolution-20261219/release/viewer-zoom/mobile.json) · [窄屏檢查](../../../evidence/web/evolution-20261219/release/viewer-zoom/compact.json)
- [兩種入車房路徑及主選單](../../../evidence/web/evolution-20261219/release/garage-report.md) · [原始 GT 直入](../../../evidence/web/evolution-20261219/release/pacing/webkit-gt.json) · [七個環境](../../../evidence/web/evolution-20261219/release/pacing/)
- [逐圈資料](../../../evidence/web/evolution-20261219/release/performance.md) · [首次雨夜長間距](../../../evidence/web/evolution-20261219/release/laps/night.json) · [再跑雨夜](../../../evidence/web/evolution-20261219/release/laps/night2.json) · [海岸公路舊](../../../evidence/web/evolution-20261219/baseline/model-laps/coupe/coast.json) · [海岸公路新](../../../evidence/web/evolution-20261219/release/model-laps/coupe/coast.json)
- [保留首次結果](../../../evidence/web/evolution-20261219/release/performance-first.md) · [四組新舊交錯次序](../../../evidence/web/evolution-20261219/release/logs/paired-laps.log) · [環境有冇真機](../../../evidence/web/evolution-20261219/release/logs/physical-device.log) · [本輪真機清單](../../IPHONE_TEST_CHECKLIST.md)

### P4 同 V20　直接睇車

- [四對車房交錯重測](../../../evidence/web/evolution-20261219/release/launch-ab/report.md)同[實際起動次序](../../../evidence/web/evolution-20261219/release/logs/garage-ab.log)。收到車包至預備時間同首次換車分開。
- [開啟本機正式封包](../../../evidence/web/evolution-20261219/road-film/launch.command) · [完整清單](../../../evidence/web/evolution-20261219/road-film/f/BUILD_MANIFEST.json) · [核對 89 個檔案](../../../evidence/web/evolution-20261219/road-film/f/checksums.log) · [測試混版、時差、來源](../../../evidence/web/evolution-20261219/road-film/f/test.log) · [實際遊戲起步](../../../evidence/web/evolution-20261219/road-film/f/preflight/readback.json)
- [手機片對照](../../../evidence/web/evolution-20261219/road-film/web/views/f88aec2008162e214c60.mp4) · [編碼紀錄](../../../evidence/web/evolution-20261219/road-film/f/pack.log) · [每段指標最低幀](../../../evidence/web/evolution-20261219/road-film/f/chapter-ssim.log) · [對應實拍](../../../evidence/web/evolution-20261219/road-film/f/inspection/) · [完整 792 幀](../../../evidence/web/evolution-20261219/road-film/f/frames.log)
- [初版時間刻度錯配](../../../evidence/web/evolution-20261219/road-film/b/frames.log) · [早期轉章慢半拍](../../../evidence/web/evolution-20261219/road-film/c/playback/phone-failure.jpg) · [200 不能選章](../../../evidence/web/evolution-20261219/road-film/d/playback/seek.log) · [206 正常跳轉](../../../evidence/web/evolution-20261219/road-film/d-range/seek.log) · [舊圖示失敗](../../../evidence/web/evolution-20261219/road-film/e-range/logs/missing-icon.log)
- [最終 200 回退](../../../evidence/web/evolution-20261219/road-film/f/playback/desktop.json) · [網絡錯誤後再播](../../../evidence/web/evolution-20261219/road-film/f/playback/desktop-offline.jpg) · [最終 206 手機](../../../evidence/web/evolution-20261219/road-film/f-range/playback/phone.json) · [桌面](../../../evidence/web/evolution-20261219/road-film/f-range/playback/desktop.json) · [手機橫屏](../../../evidence/web/evolution-20261219/road-film/f-range/playback/landscape-ready.jpg) · [重現方法](../../../evidence/web/evolution-20261219/release/recipe/README.md)

### R8f　完整競賽後追加檢查

- [原版](../../../evidence/web/evolution-20261219/baseline/mode-laps/)及 [R8f](../../../evidence/web/evolution-20261219/release/mode-laps/)各四場完整嘅逐幀間距及圖片。報告對應遊戲本體嘅時間標記，實際測試 origin 內容由 [35356ec5](../../../evidence/web/evolution-20261219/road-film/f/BUILD_MANIFEST.json) 提供。
- [閘位、兩種貼圖上載及結算](../../../evidence/web/evolution-20261219/gates/audit/first-splits.md) · [工作機後續抽樣](../../../evidence/web/evolution-20261219/release/logs/during-profiles.csv)。工作機抽樣由 13:56:22 UTC 開始，晚於守位。無進程名、用戶資料或其他程序命令。

### R9a　過閘同車流

- [原始程式](../../../evidence/web/evolution-20261219/gates/audit/source/) · [紅燈](../../../evidence/web/evolution-20261219/gates/audit/red/) · [第一次修正](../../../evidence/web/evolution-20261219/gates/r9a/engine-first/) · [獨立審核](../../../evidence/web/evolution-20261219/gates/r9a/review.md)。
- [R8 第一輪畫面](../../../evidence/web/evolution-20261219/gates/before/) · [R9a 畫面](../../../evidence/web/evolution-20261219/gates/r9a/pictures/) · [舊版有效第二場](../../../evidence/web/evolution-20261219/gates/before/earned-27/defend-finish.jpg) · [R9a 第二場](../../../evidence/web/evolution-20261219/gates/r9a/earned-27/defend-finish.jpg) · [R9a 程式](../../../evidence/web/evolution-20261219/gates/r9a/source/)。

### R9b　賽後分段、接觸及重破紀錄

- [上一版實際問題](../../../evidence/web/evolution-20261219/gates/r9a/earned-27/defend-finish.jpg) · [接觸計數失敗](../../../evidence/web/evolution-20261219/gates/r9b/engine-red-tally/traffic.log) · [修正後車流](../../../evidence/web/evolution-20261219/gates/r9b/engine-final/traffic.log) · [舊格式同有效成績重跑](../../../evidence/web/evolution-20261219/gates/r9b/engine-final/versus.log) · [完整回歸](../../../evidence/web/evolution-20261219/r9b/suite/full-run.log)
- [賽後成績同兩閘數據](../../../evidence/web/evolution-20261219/gates/r9b/earned.md) · [交通事件覆蓋同失敗](../../../evidence/web/evolution-20261219/gates/r9b/coverage.md) · [撞車同 CP2](../../../evidence/web/evolution-20261219/gates/r9b/earned-overlap/defend-hits6.jpg) · [輸畀對手、打破自己紀錄](../../../evidence/web/evolution-20261219/gates/r9b/earned-duel/defend-finish.jpg) · [獨立覆核](../../../evidence/web/evolution-20261219/gates/r9b/review.md)
- [正式舊版對照 44 組](../../../evidence/web/evolution-20261219/r9b/initial/compare.html) · [近期試作對照 44 組](../../../evidence/web/evolution-20261219/r9b/junction/compare.html) · [六車前方](../../../evidence/web/evolution-20261219/r9b/public-check/front.jpg) · [六車後方](../../../evidence/web/evolution-20261219/r9b/public-check/fleet.jpg) · [打包比對](../../../evidence/web/evolution-20261219/r9/logs/packs.log) · [設定同單車入口](../../../evidence/web/evolution-20261219/r9/direct/)

### R10　C++ 自家 05 同 07

- [開工車型及產生器](../../../evidence/web/evolution-20261219/r10/source-before/) · [七車幾何及材質](../../../evidence/web/evolution-20261219/r10/logs/availability.log) · [版本對照](../../../evidence/web/evolution-20261219/r10/logs/packs-e.log) · [獨立覆核及跟進](../../../evidence/web/evolution-20261219/r10/review.md)
- [R9b 對 R10e 46 組靜止實拍](../../../evidence/web/evolution-20261219/r10e/junction/compare.html#fleet-tofu-front) · [最早開工版本對 R10e](../../../evidence/web/evolution-20261219/r10e/initial/compare.html#fleet-pod-side) · [深色門字](../../../evidence/web/evolution-20261219/r10/colours/tofu-blue-side.jpg) · [揭燈收合](../../../evidence/web/evolution-20261219/r10e/pairs/tofu-popup.jpg)
- 同一套駕駛輸入錄影，05 [開工](../../../evidence/web/evolution-20261219/r10-before/manual/tofu.webm)、[前次](../../../evidence/web/evolution-20261219/r10-previous/manual/tofu.webm)、[今次](../../../evidence/web/evolution-20261219/r10e/manual/tofu.webm)。07 [開工](../../../evidence/web/evolution-20261219/r10-before/manual/pod.webm)、[前次](../../../evidence/web/evolution-20261219/r10-previous/manual/pod.webm)、[今次](../../../evidence/web/evolution-20261219/r10e/manual/pod.webm)。真實遊戲程序，操作由測試程式發出，取樣時刻有差異。
- 七車領航影片[對開工](../../../evidence/web/evolution-20261219/r10/before-after.mp4)、[對上次](../../../evidence/web/evolution-20261219/r10/previous/before-after.mp4)，另有 [07 同 05 短片](../../../evidence/web/evolution-20261219/r10/previous/pod-tofu.mp4) 及[抽幀讀秒](../../../evidence/web/evolution-20261219/r10/clocks/README.md)。[畫質未達標](../../../evidence/web/evolution-20261219/r10-film/encode-01/pack.log)、[封面數量檢查失敗](../../../evidence/web/evolution-20261219/r10-film/encode-02/pack.log)、[成品核對](../../../evidence/web/evolution-20261219/r10-film/a/pack.log)。

### R10e　實際駕駛、開房及連貫驗收

- [對照總入口](../../../evidence/web/evolution-20261219/r10-home.html) · [車款、原始操作、比較角度及限制](../../../evidence/web/evolution-20261219/r10/README.md) · [每版封包](../../../evidence/web/evolution-20261219/r10/inventory.md) · [最新可恢復狀態](../../../evidence/web/evolution-20261219/r10/checkpoint.md)。
- [第一次車房錄影與分開重錄](../../../evidence/web/evolution-20261219/r10/switch-audit/README.md) · [七組無錄影測量](../../../evidence/web/evolution-20261219/r10/garage-report.md) · [實際延遲分包](../../../evidence/web/evolution-20261219/r10/arrival/) · [舊分頁演練](../../../evidence/web/evolution-20261219/r10-film/warm/rehearsal/update.json)。
- [兩款車黃昏首次對照](../../../evidence/web/evolution-20261219/r10/two-cars/first.md) · [額外市區完整圈](../../../evidence/web/evolution-20261219/r10/two-cars/start.md) · [四模式逐圈](../../../evidence/web/evolution-20261219/r10e/matching.md) · [原始中斷時段](../../../evidence/web/evolution-20261219/r10/logs/p7.log) · [重開續跑](../../../evidence/web/evolution-20261219/r10/logs/p7-resume.log)。
- [貼欄及遊戲進度](../../../evidence/web/evolution-20261219/r10/player.md) · [甩尾同四連彎原聲](../../../evidence/web/evolution-20261219/r10/exits.mp4) · [七個聽聲檔](../../../evidence/web/evolution-20261219/r10/listen/) · [十個場景嘅聲音記錄](../../../evidence/web/evolution-20261219/r10/experience/mix-report.json)。

### R10e · 完整圈及使用中資源

- [22 組逐項對照](../../../evidence/web/evolution-20261219/r10/metrics.md) · [導航、畫面間隔、觸控及 CPU 進程](../../../evidence/web/evolution-20261219/r10e/performance.md) · [交錯執行次序](../../../evidence/web/evolution-20261219/r10/logs/p1.log) · [全機負載](../../../evidence/web/evolution-20261219/r10/logs/p1-load.csv)。
- [重試同轉場原始六對](../../../evidence/web/evolution-20261219/r10/continuous/report.md) · [記錄覆核方法](../../../evidence/web/evolution-20261219/r10/recipe/README.md) · [離線啟動](../../../evidence/web/evolution-20261219/r10-film/launch.command)。

### R10 發布紀錄　2026-12-20

- [正式站讀回同直入連結](../../../evidence/web/evolution-20261219/r10/live-report.md) · [B 包](../../../evidence/web/evolution-20261219/r10-film/b/BUILD_MANIFEST.json) · [A、B 兩頁差異](../../../evidence/web/evolution-20261219/r10-film/b/change.log) · [93 個資源](../../../evidence/web/evolution-20261219/r10-film/b/live-hashes.log) · [正式重載](../../../evidence/web/evolution-20261219/r10-film/warm/public/update.json)。
- [首次車房編號失敗](../../../evidence/web/evolution-20261219/r10/logs/labels-red.log) · [兩款車由相片去車房](../../../evidence/web/evolution-20261219/r10-film/b/live-direct/readback.json) · [正式站兩架車操作及賽道](../../../evidence/web/evolution-20261219/r10-film/b/live-cars/results.json)。
- [P6b 失敗紀錄](../../../evidence/web/evolution-20261219/r10/same-window/README.md) · [P6c 倒序](../../../evidence/web/evolution-20261219/r10/reverse-window/README.md) · [起始備份校驗](../../../evidence/web/evolution-20261219/baseline/CHECKSUMS) · [交付版備份校驗](../../../evidence/web/evolution-20261219/r10/recovery/CHECKSUMS)。
