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

## R11　2026-12-24

[實際基準](../../../evidence/web/evolution-20261224/r11/base/) · [操作及行駛影片](../../../evidence/web/evolution-20261224/r11/base-drive/) · [初次超時及完整圈](../../../evidence/web/evolution-20261224/r11/notes/) · [原有發行封存](../../../evidence/web/evolution-20261219/r10-film/b/web/)。發行資料與本機 QA 分開保存。只用 [RUSIRU 實際遊戲](https://games.rusirugames.com/rideworld/) 作觀察參考。

- R11n　[23 組兩版遊戲畫面](../../../evidence/web/evolution-20261224/r11/all-scenes.html) · [逐組版本、相機、時間及 SHA-256](../../../evidence/web/evolution-20261224/r11/pairs.json) · [原始差異](../../../evidence/web/evolution-20261224/r11/notes/pairs-initial.log) · [補拍採用記錄](../../../evidence/web/evolution-20261224/r11/notes/matches.log)。
- [獨立覆核範圍](../../../evidence/web/evolution-20261224/r11/qa/review-1.md) · [牆頂回歸失敗](../../../evidence/web/evolution-20261224/r11/qa/bank-red.log) · [補驗座標](../../../evidence/web/evolution-20261224/r11/qa/bank-final.log) · [完整 T0–T2](../../../evidence/web/evolution-20261224/r11/qa/native-final/all.log) · [原生車流](../../../evidence/web/evolution-20261224/r11/qa/native-final/t2_traffic.log)。
- [首頁交接](../../../evidence/web/evolution-20261224/r11/candidate/landing/) · [直屏、暫停及橫屏操作](../../../evidence/web/evolution-20261224/r11/candidate/rotate/turn/) · [煞車](../../../evidence/web/evolution-20261224/r11/candidate/drive/brake.json) · [首次操作](../../../evidence/web/evolution-20261224/r11/candidate/first/first.webm) · [完整車流實錄](../../../evidence/web/evolution-20261224/r11/candidate/sunset/run-traffic.webm) · [兩場有效時間](../../../evidence/web/evolution-20261224/r11/candidate/player/events.json)。

### R11s · P10

- [原候選五場](../../../evidence/web/evolution-20261224/r11/qa/p10/r/baseline/) · [只改二檔](../../../evidence/web/evolution-20261224/r11/qa/p10/one/one-change/) · [新版五場](../../../evidence/web/evolution-20261224/r11/qa/p10/prime1/verify/) · [30 包內容及 340 個基礎元件核對](../../../evidence/web/evolution-20261224/r11/qa/p10/prime1/pack.json)。
- [檢查程式](../../../evidence/web/evolution-20261224/r11s/recipe/check-launch.py) · [原版本重現](../../../evidence/web/evolution-20261224/r11s/notes/old-launch.log) · [同場數據](../../../evidence/web/evolution-20261224/r11s/notes/launch.md)。此處係診斷記錄，唔用作操控延遲、整場幀率或發行驗收。

### R11s　車流操控、實際場景同舊版轉移

- [同路揀線](../../../evidence/web/evolution-20261224/r11s/notes/traffic-final.md) · [過線前提示](../../../evidence/web/evolution-20261224/r11s/notes/finish.md) · [跨圈碰撞](../../../evidence/web/evolution-20261224/r11s/notes/ring.md) · [原速跨圈短片](../../../evidence/web/evolution-20261224/r11s/qa/ring/compare.mp4)。
- [二十三組同場原圖](../../../evidence/web/evolution-20261224/r11s/release-scenes.html) · [移動車嘅時計核對](../../../evidence/web/evolution-20261224/r11s/notes/grid.md) · [五處對時](../../../evidence/web/evolution-20261224/r11s/recipe/alignment.json) · [輸出核對](../../../evidence/web/evolution-20261224/r11s/album-6/ssim.log)。
- [同分頁舊版更新、實際制動、追尾提示](../../../evidence/web/evolution-20261224/r11s/notes/controls-local.md) · [同來源有效、練習及重開](../../../evidence/web/evolution-20261224/r11s/notes/carry.md) · [完整錄影](../../../evidence/web/evolution-20261224/r11s/qa/carry/upgrade.webm)。
- [比較頁首次及延誤](../../../evidence/web/evolution-20261224/r11s/album-6/delay/qa.log) · [手指拖動](../../../evidence/web/evolution-20261224/r11s/album-6/touch/results.json) · [正式套件本機重載](../../../evidence/web/evolution-20261224/r11s/album-6/reload/update.json) · [封裝清單檢查](../../../evidence/web/evolution-20261224/r11s/final-release/verified.json)。

### R11s　同一封裝嘅車房、連玩、恢復

- [首頁連續畫面及八車選擇](../../../evidence/web/evolution-20261224/r11s/notes/garage.md) · [逐幀明暗](../../../evidence/web/evolution-20261224/r11s/qa/garage/frames.csv) · [燈房、拉花、開燈、顏色重載及開賽](../../../evidence/web/evolution-20261224/r11s/qa/garage/switches/results.json)。
- [觸控及三條路各重試](../../../evidence/web/evolution-20261224/r11s/notes/release-resources.md) · [24 張行車及過線畫面、主機狀態](../../../evidence/web/evolution-20261224/r11s/notes/continuous.md) · [進場時間分段](../../../evidence/web/evolution-20261224/r11s/notes/boot-stages.md)。
- [匯出及原生版本關係](../../../evidence/web/evolution-20261224/r11s/notes/native.md) · [主內容及各路線大小](../../../evidence/web/evolution-20261224/r11s/notes/package.md) · [118 檔變更清單](../../../evidence/web/evolution-20261224/r11s/recovery/changed.sha256) · [本機備份檢查](../../../evidence/web/evolution-20261224/r11s/recovery/verify.log)。

### R11s　44 場同條件對比

- [逐秒圖](../../../evidence/web/evolution-20261224/r11s/frame-time.html) · [手機同桌面逐秒操作測試](../../../evidence/web/evolution-20261224/r11s/notes/chart-ui.log) · [各組結果及主機情況](../../../evidence/web/evolution-20261224/r11s/notes/cohorts.md) · [每圈結果同原始取樣](../../../evidence/web/evolution-20261224/r11s/notes/release-pace.md)。
- [所有長幀](../../../evidence/web/evolution-20261224/r11s/notes/stalls.md) · [同段追查](../../../evidence/web/evolution-20261224/r11s/notes/stalls-retest.md) · [市區 1.13 秒附近](../../../evidence/web/evolution-20261224/r11s/notes/street-start.md) · [過線時序](../../../evidence/web/evolution-20261224/r11s/notes/finish-timing.md) · [上載對照](../../../evidence/web/evolution-20261224/r11s/notes/road-uploads.md)。

### R11t　V30b 公開相片及發行包

- [首輪獨立覆核](../../../evidence/web/evolution-20261224/r11s/qa/review-release.md) · [未通過嘅兩張圖、重拍原圖及最終六組](../../../evidence/web/evolution-20261224/r11s/notes/six-photos.md) · [兩種時鐘讀數及逐檔差異](../../../evidence/web/evolution-20261224/r11s/v30b/checks/changes.json)。
- [舊工具會放行](../../../evidence/web/evolution-20261224/r11s/v30b/first/timing.log) · [修正後以相同圖像重試](../../../evidence/web/evolution-20261224/r11s/v30b/checks/timing.log) · [唯一封裝工具差異](../../../evidence/web/evolution-20261224/r11s/v30b/recovery/package.patch)。
- [版本 7aeb6c8d 清單](../../../evidence/web/evolution-20261224/r11s/v30b/release/verified.json) · [輸入檔清單](../../../evidence/web/evolution-20261224/r11s/v30b/recovery/changed.sha256) · [118 項復原檔驗證](../../../evidence/web/evolution-20261224/r11s/v30b/recovery/verify.log) · [兩段實錄重驗](../../../evidence/web/evolution-20261224/r11s/v30b/checks/ssim.log)。
- [相簿到行車及舊分頁更新](../../../evidence/web/evolution-20261224/r11s/notes/web-bundle.md) · [制動、入場同連續超車](../../../evidence/web/evolution-20261224/r11s/notes/controls-bundle.md) · [雙引擎延誤、重試及轉場](../../../evidence/web/evolution-20261224/r11s/album-8/delay/qa.log) · [六種尺寸](../../../evidence/web/evolution-20261224/r11s/album-8/album/qa.log)。

### R11t　封裝覆核與正式網址

- [R11t 獨立覆核範圍](../../../evidence/web/evolution-20261224/r11s/qa/review-release-t.md) · [項目及版本核對](../../../evidence/web/evolution-20261224/r11s/live/target.json) · [之前](../../../evidence/web/evolution-20261224/r11s/live/before.log) · [之後](../../../evidence/web/evolution-20261224/r11s/live/after.log)。
- [新舊實拍及在相簿直接開跑](https://touge-run-five.vercel.app/sunset.html) · [日落車流](https://touge-run-five.vercel.app/?lang=zh&track=TRK-01&car=gt&time=dusk&weather=clear&traffic=1) · [雙畫面原速 10 秒](https://touge-run-five.vercel.app/sunset/b0aff7174bff59617679.mp4) · [連續超車 27.6 秒](https://touge-run-five.vercel.app/sunset/d663ca590286bc54eb3f.mp4)。兩段影片無聲。

- [正式站讀回及檔案驗證範圍](../../../evidence/web/evolution-20261224/r11s/notes/web-live.md) · [新舊全程幀距同完場畫面](../../../evidence/web/evolution-20261224/r11s/notes/official-traffic.md) · [首頁至落場、重載及觸控](../../../evidence/web/evolution-20261224/r11s/notes/launch-live.md) · [環道影像及讀數](../../../evidence/web/evolution-20261224/r11s/notes/ring-live.md)。

## R12　2026-12-25

[基準清單](../../../evidence/web/evolution-20261225/r12/base/BUILD_MANIFEST.json) · [原始 118 個輸入驗證](../../../evidence/web/evolution-20261225/r12/base/source.log) · [完賽及再次入場](../../../evidence/web/evolution-20261225/r12/base/steer/) · [音樂關閉嘅三段 Web Audio 實錄](../../../evidence/web/evolution-20261225/r12/base/takes/) · [聲道事件](../../../evidence/web/evolution-20261225/r12/base/takes/mix.json) · [重現及量度腳本](../../../evidence/web/evolution-20261225/r12/recipe/)。基準包括程式控制正常觸控同鍵盤嘅有效比賽、無效自動駕駛聲畫及獨立正常時鐘計時。

[首輪聲道](../../../evidence/web/evolution-20261225/r12/sound1/takes/mix.json) · [試作接觸畫面](../../../evidence/web/evolution-20261225/r12/proto/steer/valid-hits1.jpg) · [新舊賽果及重載](../../../evidence/web/evolution-20261225/r12/test2/steer/) · [單元及車流](../../../evidence/web/evolution-20261225/r12/qa/test2/) · [W12 原版 WebKit 擷取](../../../evidence/web/evolution-20261225/r12/base/street/)。

### 2026-12-26　R12e–g　公開前覆核

- [完整舊新 8 對 WebKit](../../../evidence/web/evolution-20261225/r12/notes/pacing.md) · [雨天 4 對](../../../evidence/web/evolution-20261225/r12/notes/repeat.md) · [首次街車水霧及完場時間窗](../../../evidence/web/evolution-20261225/r12/notes/approach.md) · [舊版行車中上載](../../../evidence/web/evolution-20261225/r12/qa/early-refresh.log) · [R12e 同項未過](../../../evidence/web/evolution-20261225/r12/qa/early-final.log)。
- [相簿第一輪快取順序](../../../evidence/web/evolution-20261225/r12/album3/priority.log) · [R12f 捲動後只見圖底](../../../evidence/web/evolution-20261225/r12/album3/priority/webkit-video.jpg) · [重試掣喺畫面外](../../../evidence/web/evolution-20261225/r12/album3/priority/webkit-lost.jpg)。
- [程式覆核](../../../evidence/web/evolution-20261225/r12/review/second.md)。相簿同後續修改屬自行覆核，獨立覆核範圍以原文為準。

- [R12g 圖片與弱網前後](../../../evidence/web/evolution-20261225/r12/notes/album.md) · [相簿核對紀錄](../../../evidence/web/evolution-20261225/r12/qa/release-final.log) · [啟動同重載](../../../evidence/web/evolution-20261225/r12/album4/cache/qa.log) · [14 對互動紀錄](../../../evidence/web/evolution-20261225/r12/notes/owner.html) · [無車流控制組](../../../evidence/web/evolution-20261225/r12/notes/control-window.md)。
- [原生受控完賽](../../../evidence/web/evolution-20261225/r12/qa/cards.log) · [舊版同英文額外上載](../../../evidence/web/evolution-20261225/r12/qa/glyph/cues/archived.log) · [R12e 全程測試確實捉到兩次上載](../../../evidence/web/evolution-20261225/r12/qa/glyph/confirmed/run.log)。最後一場係為咗檢查回歸測試，期間有其他工作，唔列入正式幀率數據。

### R12h–i　賽果、首次達標、街道比對
- P12e　[同一事件按版本分開](../../../evidence/web/evolution-20261225/r12h/notes/glyph.md) · [首次上載回歸失敗](../../../evidence/web/evolution-20261225/r12/qa/glyph/confirmed/run.log) · [最終六組](../../../evidence/web/evolution-20261225/r12h/qa/glyph/final/run.log) · [P10 舊有轉波判準](../../../evidence/web/evolution-20261225/r12h/qa/p10/verify.log)
- G12c　原生 73.466 秒、上次連超四架，同一個指定輸入嘅[舊賽果](../../../evidence/web/evolution-20261225/r12h/qa/cards-before/zh-4-844-390/saved.png)同[進步幅度](../../../evidence/web/evolution-20261225/r12h/qa/cards/zh-4-844-390/saved.png) · [儲存失敗](../../../evidence/web/evolution-20261225/r12h/qa/cards/zh-4-844-390/blocked.png) · [英文短橫屏追平](../../../evidence/web/evolution-20261225/r12h/qa/cards/en-6-568-320/saved.png)
- V36　[九站日夜實拍](../../../evidence/web/evolution-20261225/r12h/notes/streets.html) · [逐次調整同中途失敗](../../../evidence/web/evolution-20261225/r12h/notes/streets.md) · [所有原始相片位置及雜湊](../../../evidence/web/evolution-20261225/r12h/qa/streets/pairing.json)
- V36b–c　[74 個位置](../../../evidence/web/evolution-20261225/r12h/qa/streets/survey.log) · [15 面原樣，一面重做](../../../evidence/web/evolution-20261225/r12h/qa/streets/signs.log) · [最後一次原生單元驗收](../../../evidence/web/evolution-20261225/r12h/qa/sight-green/units.log)
- 封存　[來源輸入同各階段差異](../../../evidence/web/evolution-20261225/r12h/recovery/binding.json) · [相對 Git 基準所有遊戲變更](../../../evidence/web/evolution-20261225/r12h/recovery/r12-inputs.tar.gz) · [匯出清單](../../../evidence/web/evolution-20261225/r12h/final/BUILD_MANIFEST.json) · [市區包分拆](../../../evidence/web/evolution-20261225/r12h/qa/streets/pack.log)

### R13　真實光影

[參考、審核及實作次序](../../../evidence/web/evolution-20261226/r13/notes/references.md) · [基準版本](../../../evidence/web/evolution-20261226/r13/ref/BUILD_MANIFEST.json) · [覆核 145 項輸入同檔案權限](../../../evidence/web/evolution-20261226/r13/ref/verify.log)

- R13 [GT7、Forza、Touge Run 行車逐格比較](../../../evidence/web/evolution-20261226/r13/notes/frame-study.md)附影片出處、連續幀範圍同自家實錄索引。外部作品無打包。

- U40 [操作鍵透明度互動比較](../../../evidence/web/evolution-20261226/r13/notes/controls.html)、[獨立覆核同修正](../../../evidence/web/evolution-20261226/r13/notes/review-u40.md)。
- V38b [第一次被退回嘅山](../../../evidence/web/evolution-20261226/r13/lift/frames/hills-19150.jpg) · [地區分離](../../../evidence/web/evolution-20261226/r13/beyond/frames/hills-19150.jpg) · [條紋修正](../../../evidence/web/evolution-20261226/r13/dales/frames/hills-19150.jpg) · [淨空](../../../evidence/web/evolution-20261226/r13/qa/headroom3/check.log) · [三種光源](../../../evidence/web/evolution-20261226/r13/qa/sun-crowned/light.log)。
- V41 [實際光源定位](../../../evidence/web/evolution-20261226/r13/qa/skymap/measure.txt) · [原生天空誤差](../../../evidence/web/evolution-20261226/r13/qa/skyprobe/probe.log) · [方向對照](../../../evidence/web/evolution-20261226/r13/qa/skyprobe3/probe.log) · [後窗早期](../../../evidence/web/evolution-20261226/r13/market/frames/city-18300.jpg) · [改後](../../../evidence/web/evolution-20261226/r13/glasspan/frames/city-18300.jpg) · [山景朝向量度](../../../evidence/web/evolution-20261226/r13/qa/bearing/score.txt)。

- R13e 見 `evidence/web/evolution-20261226/r13/`。方位同細坡向資料喺 `recipe/relief-headings.gd`、`recipe/bearings.py`、`qa/folds-red`、`qa/folds-green`。遠山浮空先看 `slopes/frames/hills-13600.jpg`，分層證據 `qa/air1`、`qa/air6`，實際再驗 `air/frames/{hills,ice,dusk}-13600.jpg`。

- R13f `r13/qa/beam{0,1,2,3}/` 為固定位置引擎診斷。路燈同頭燈開關、鋪地、近燈樹冠。網頁實際行車見 `r13/{lamplit,lantern}/frames`。門前照明烘焙記錄 `qa/spill{1,2,3,check}`，紅綠測試 `qa/v42-red`、`qa/v42-first`、`qa/lamps-red`、`qa/lamps2`。分區外框 `qa/stands/bounds.log`、`qa/stands-t{1,2}`。

- P13c [舊版及分層版嘅著色器差異](../../../evidence/web/evolution-20261226/r13/qa/mask-check.log) · [首輪實際失敗](../../../evidence/web/evolution-20261226/r13/trial-links/final/laps/night.json) · [分層整合驗證](../../../evidence/web/evolution-20261226/r13/qa/lit-t2/)。
- P13f [41bdedb9 八對完整比較，包括六場長幀](../../../evidence/web/evolution-20261226/r13/trial-packs/qa/p13-pacing.log) · [匯出混入測試內容](../../../evidence/web/evolution-20261226/r13/qa/build-scope/red.log) · [新匯出逐項結果](../../../evidence/web/evolution-20261226/r13/qa/build-scope/outcome.json) · [拒收及重建驗證](../../../evidence/web/evolution-20261226/r13/qa/build-scope/compare.log)。

### R13 封版　2026-12-26

- [交付範圍同實測](../../../evidence/web/evolution-20261226/r13/notes/owner.md)，包含舊正式版對發布候選嘅畫面、六組全程量度、未驗項目。
- [六組 WebKit 成對結果](../../../evidence/web/evolution-20261226/r13/qa/pacing-night-white-rainflow-city-sunset-day.json)，按場分列。保留日間山路未達標紀錄。
- [正式包裝步驟](../../../evidence/web/evolution-20261226/r13/recipe/release-cut.py)。輸入為已封存遊戲同 R12 實錄，需本地證據庫，Git 唔包含 WebAssembly 匯出同測試用瀏覽器資料。

### R14–15　2026-12-27　b4bacc86

[驗收及量度](../../../evidence/web/evolution-20261227/edges/README.md) · [21 條路前後對照](../../../evidence/web/evolution-20261227/edges/routes.html) · [正式站實測](../../../evidence/web/evolution-20261227/edges/line/verified.json) · [交付檔案核對](../../../evidence/web/evolution-20261227/edges/line/live.json)

### R16　2026-12-27　d3046ddf

[視線改善及效能限制](../../../evidence/web/evolution-20261227/sight/README.md) · [22 組對照及錄影](../../../evidence/web/evolution-20261227/sight/release/compare.html) · [正式站驗證](../../../evidence/web/evolution-20261227/sight/release/live.json)

東望洋研究獨立於發行版本。[互動圖](../../../evidence/web/evolution-20261227/sight/guia/map.html) · [資料來源](../../../evidence/web/evolution-20261227/sight/guia/README.md) · [驗證](../../../evidence/web/evolution-20261227/sight/guia/validation.txt) · [資料包](../../../evidence/web/evolution-20261227/sight/macau-guia-research.zip)

### R17　東望洋特別賽　2026-12-28

[路線幾何及資料來源](../../../evidence/web/evolution-20261227/macau/README.md) · [各段高低圖、實際機位及兩組前後對照](../../../evidence/web/evolution-20261227/macau/東望洋路段實景.html) · [四段行車片](../../../evidence/web/evolution-20261227/macau/release/macau.mp4) · [全圈取樣](../../../evidence/web/evolution-20261227/macau/release/test/sections.csv) · [正反向計時與進度](../../../evidence/web/evolution-20261227/macau/release/test/guiarun.log) · [完整場次及長幀](../../../evidence/web/evolution-20261227/macau/pace.md)

[正式站檔案核對](../../../evidence/web/evolution-20261227/macau/release/live.json) · [正式首頁入場及重賽](../../../evidence/web/evolution-20261227/macau/release/public/launcher.json) · [上斜](../../../evidence/web/evolution-20261227/macau/release/public/climb-phone.png) · [髮夾彎](../../../evidence/web/evolution-20261227/macau/release/public/melco-phone.png) · [落斜路基](../../../evidence/web/evolution-20261227/macau/release/public/arm-phone.png)

- R18　[來源、主線驗證及正式站回讀](../../../evidence/web/evolution-20261227/macau/r18/README.md) · [23 組前後對照](../../../evidence/web/evolution-20261227/macau/r18/街景對照.html) · [七段試車合輯](../../../evidence/web/evolution-20261227/macau/r18/drive.mp4)

- R19　[實施、參考及正式站驗證](../../../evidence/web/evolution-20261227/macau/r19/README.md) · [16 組新舊畫面](../../../evidence/web/evolution-20261227/macau/r19/街景對照.html) · [27 秒試車](../../../evidence/web/evolution-20261227/macau/r19/drive.mp4)

- R20　[實施及驗證](../../../evidence/web/evolution-20261227/macau/r20/README.md) · [倒數及 12 組新舊畫面](../../../evidence/web/evolution-20261227/macau/r20/街景對照.html) · [27 秒試車](../../../evidence/web/evolution-20261227/macau/r20/drive.mp4)

- [R21 葡京彎 · 規格、12 組對照、試車影片及全圈數據](../../../evidence/web/evolution-20261227/macau/r21/README.md) · SELF-REVIEW，正式站受阻。

- [R21 GitHub Pages 開車、輔助線、重開](../../../evidence/web/evolution-20261227/macau/r21/pages-final/launcher.json) · [公開版實拍](../../../evidence/web/evolution-20261227/macau/r21/pages-final/moving-phone.png)

### R22　2026-12-30　葡京入口、光影、護網及跨版

[驗收同限制](../../../evidence/web/evolution-20261230/r22/README.md) · [21 組機位](../../../evidence/web/evolution-20261230/r22/test/compare.json) · [WebKit 全圈](../../../evidence/web/evolution-20261230/r22/test/performance-release.log) · [普通操控跨版](../../../evidence/web/evolution-20261230/r22/player/restored.json) · [公開站 188 檔](../../../evidence/web/evolution-20261230/r22/pages/http.json) · [直接拖動比較](https://penny323mo.github.io/touge-run/guia.html#turn)

## R23　2026-12-30　東方彎及行車研究

36 個固定條件、兩個全圈、街角亮度窗口、實際錄影版本、輔助行車示範同互動頁讀數。 [範圍、證據及限制](../../../evidence/web/evolution-20261230/r23/README.md)

## R24　2026-12-30　友誼大馬路與松山

[實景核對](../../../evidence/web/evolution-20261230/r24/REFERENCES.md) · [入口](../../../evidence/web/evolution-20261230/r24/test/street-f3c11c28.log) · [四圈](../../../evidence/web/evolution-20261230/r24/test/shipped-f3.log) · [線上資源](../../../evidence/web/evolution-20261230/r24/pages/http.json) · [主頁操作](../../../evidence/web/evolution-20261230/r24/pages/home/launcher.json) · [直接起跑](../../../evidence/web/evolution-20261230/r24/pages/direct-lap.json)。兩種相機分開列出，實機仍待驗。 [本輪紀錄](../../../evidence/web/evolution-20261230/r24/README.md)

## R25　2026-12-30　澳門光照、彎道練習及手機畫質

[R24 網站檔案核對](../../../evidence/web/evolution-20261230/r24/pages/media/http.json) · [R25 規格](../../../evidence/web/evolution-20261230/r25/SPEC.md) · [實際畫面與驗收](../../../evidence/web/evolution-20261230/r25/README.md) · [完整測試](../../../evidence/web/evolution-20261230/r25/test/regression-741c3ed8.log) · [入口和天橋](../../../evidence/web/evolution-20261230/r25/test/ready-lighting.log) · [內容包](../../../evidence/web/evolution-20261230/r25/test/ready-pack.json) · [練彎](../../../evidence/web/evolution-20261230/r25/test/quick-741c3ed8.log) · [畫質切換](../../../evidence/web/evolution-20261230/r25/test/phone-741c3ed8.log) · [對照頁](../../../evidence/web/evolution-20261230/r25/ready-gallery/webkit.json)

- [R25 公開站](../../../evidence/web/evolution-20261230/r25/pages/README.md) · 遊戲 741c3ed8，網站 4aa87ce3
- [R26 規格與鏡位](../../../evidence/web/evolution-20261230/r26/SPEC.md) · [測試位置](../../../evidence/web/evolution-20261230/r26/recipe/sites.json)
- [R26 行車影片來源及裁切](../../../evidence/web/evolution-20261230/r26/movie/film.json) · [日夜反射和測試總表](../../../evidence/web/evolution-20261230/r26/README.md) · [六組原圖及摘要](../../../evidence/web/evolution-20261230/r26/test/plates.json) · [穩定度與壓力](../../../evidence/web/evolution-20261230/r26/test/laps.json)
- [R26 公開站實測](../../../evidence/web/evolution-20261230/r26/pages/README.md) · 公開檔案核對、手機模擬起步、日夜錄影回放。
- [R27 實景依據](../../../evidence/web/evolution-20261230/r27/REFERENCES.md) · [視覺及受光規格](../../../evidence/web/evolution-20261230/r27/SPEC.md) · [追車與地面相機對照](../../../evidence/web/evolution-20261230/r27/README.md)。
- [R27 日夜行車片](../../../evidence/web/evolution-20261230/r27/movie/macau-seng-vo.mp4) · [完整圈](../../../evidence/web/evolution-20261230/r27/test/laps.json) · [長幀位置](../../../evidence/web/evolution-20261230/r27/test/stalls.json)。

### R28 · 街區、全圈與交付

[原始問題及取捨](../../../evidence/web/evolution-20261230/r28/SPEC.md) · [同位置圖片與結果](../../../evidence/web/evolution-20261230/r28/README.md) · [塔身](../../../evidence/web/evolution-20261230/r28/test/tower-final.json) · [藝園](../../../evidence/web/evolution-20261230/r28/test/garden.json) · [完整圈](../../../evidence/web/evolution-20261230/r28/test/laps.json) · [新舊版本交接](../../../evidence/web/evolution-20261230/r28/lean/update/launcher.json) · [圖集 WebKit](../../../evidence/web/evolution-20261230/r28/lean/gallery/webkit.json) · [圖集 Chromium](../../../evidence/web/evolution-20261230/r28/lean/gallery/chromium.json) · [上一版公開站覆核](../../../evidence/web/evolution-20261230/r27/pages/README.md)。

### R29–30 · 葡京彎及賽事布置

[R28 上線換版](../../../evidence/web/evolution-20261230/r28/pages/handoff/handoff.json) · [R29 看台與頭燈](../../../evidence/web/evolution-20261230/r29/README.md) · [R30 規格](../../../evidence/web/evolution-20261231/r30/SPEC.md) · [正反同角度對照](../../../evidence/web/evolution-20261231/r30/README.md) · [路面](../../../evidence/web/evolution-20261231/r30/test/check_guia_apron-5d1b26fa.log) · [橋面](../../../evidence/web/evolution-20261231/r30/test/check_guia_screens-5d1b26fa.log) · [沿街](../../../evidence/web/evolution-20261231/r30/test/check_guia_track_boards-5d1b26fa.log) · [日出](../../../evidence/web/evolution-20261231/r30/test/dawn-new.log) · [回歸](../../../evidence/web/evolution-20261231/r30/test/regression-5d1b26fa.log)

[路牌首次出現的時間段](../../../evidence/web/evolution-20261231/r30/test/approach.json) · [全圈晴天及夜雨](../../../evidence/web/evolution-20261231/r30/test/laps.json) · [長幀及主機負載](../../../evidence/web/evolution-20261231/r30/test/stalls.json) · [正反跑預繪](../../../evidence/web/evolution-20261231/r30/test/verified-preload.json)

## R31　香港兩線及澳門髮夾彎

[澳門回頭彎八組對照與勾邊測試](../../../evidence/web/evolution-20261231/melco/README.md) · [香港兩線畫面、物理、完整圈及觸控](../../../evidence/web/evolution-20261231/r31/README.md) · [實景及駕駛遊戲觀察](../hong-kong/DRIVING_REFERENCES.md) · [尖東現地資料](../hong-kong/HARBOUR_FIELD.md) · [荃錦現地資料](../hong-kong/TWISK_FIELD.md) · [封裝對照](../../../evidence/web/evolution-20261231/r31/test/packs.json) · [原生回歸](../../../evidence/web/evolution-20261231/r31/test/regression-c78f6f84.log)

## R31.1　澳門髮夾彎接地

[原賽道幾何](../../../evidence/web/evolution-20261231/melco/README.md) · [R31 正式網頁讀回](../../../evidence/web/evolution-20261231/r31/pages/http.json) · [R31.1 完整證據](../../../evidence/web/evolution-20261231/melco-grade/README.md) · [改前](../../../evidence/web/evolution-20261231/melco-grade/before/contact.png) · [改後](../../../evidence/web/evolution-20261231/melco-grade/after/contact.png) · [慢鏡](../../../evidence/web/evolution-20261231/melco-grade/compare/Melco-GT.mp4) · [圈速和接地](../../../evidence/web/evolution-20261231/melco-grade/test/compared.json) · [WebKit 幀時間](../../../evidence/web/evolution-20261231/melco-grade/test/laps.json)

## R31.3　東望洋外線、葡京及香港路肩

[東望洋接地、慢鏡、荃錦支承及完整網頁圈](../../../evidence/web/evolution-20261231/melco-grade/README.md) · [飄移實拍與逐格資料](../../../evidence/web/evolution-20261231/melco-grade/slide/README.md) · [逐圈幀時間與主機狀況](../../../evidence/web/evolution-20261231/melco-grade/test/laps.json) · [舊版 Pages 公開讀回](../../../evidence/web/evolution-20261231/r31/pages/http.json) · [舊頁切換測試](../../../evidence/web/evolution-20261231/r31/pages/handoff/handoff.json)。

## R32　東京首都高 C1

[驗收報告](../../../evidence/web/evolution-20261231/r32/README.md) · [600 格相同車位及鏡頭影片](../../../evidence/web/evolution-20261231/r32/compare/C1-GT.mp4) · [全部原生畫面](../../../evidence/web/evolution-20261231/r32/views/) · [內容包](../../../evidence/web/evolution-20261231/r32/test/packs.json) · [四個原生整圈](../../../evidence/web/evolution-20261231/r32/test/release-native.log) · [網頁載入](../../../evidence/web/evolution-20261231/r32/test/loading.json) · [下載恢復](../../../evidence/web/evolution-20261231/r32/local-launch/course_recovery/) · [WebKit 整圈](../../../evidence/web/evolution-20261231/r32/test/laps.json) · [腳本及量度方法](../../../evidence/web/evolution-20261231/r32/recipe/)。

## R33　十六車車庫及高速入彎

[十六車報告及前後實跑數據](../../../evidence/web/evolution-20261231/r33/README.md) · [澳門同步起步影片](../../../evidence/web/evolution-20261231/r33/compare/README.md) · [原生路線重算](../../../evidence/web/evolution-20261231/r33/recipe/release.py) · [原始失敗和最終圈](../../../evidence/web/evolution-20261231/r33/test/laps.json) · [瀏覽器重算](../../../evidence/web/evolution-20261231/r33/recipe/web_results.py) · [WebKit 整圈及車庫幀距](../../../evidence/web/evolution-20261231/r33/pace) · [公開站 475 檔核對](../../../evidence/web/evolution-20261231/r33/pages/http.json) · [實際觸控與重開](../../../evidence/web/evolution-20261231/r33/pages/touch)。

## R34　東京 C1 沿河街景及實跑驗證

[R34 交付](../../../evidence/web/evolution-20261231/r34/README.md) · [真實場景來源](../shuto/EDOBASHI.md) · [三圈及公開檔案](../../../evidence/web/evolution-20261231/r34/release/verification.json) · [兩次重跑、八次進場、觸控讀回](../../../evidence/web/evolution-20261231/r34/pace/recheck/result.json) · [影片摘要](../../../evidence/web/evolution-20261231/r34/compare/SHA256SUMS) · [發布工作](../../../evidence/web/evolution-20261231/r34/pages/workflow.json)。

## R35　首次選車及進入 360° 車房

[車房實測及回歸](../../../evidence/web/evolution-20261231/r35/README.md) · [快速連按畫面](../../../evidence/web/evolution-20261231/r35/draw/first/) · [含主機忙碌度的時間表](../../../evidence/web/evolution-20261231/r35/draw/entry-review.json) · [晴天及夜雨整圈](../../../evidence/web/evolution-20261231/r35/draw/course/laps.json) · [未使用的讀取實驗](../../../evidence/web/evolution-20261231/r35/download/README.md)

## R36　CONCEPT GT

[主要記錄](../../../evidence/web/evolution-20261231/r36/README.md) · [選圖座標及雜湊](../../../evidence/web/evolution-20261231/r36/views/selection.json) · [360 幀影片](../../../evidence/web/evolution-20261231/r36/compare/GT.mp4) · [五段實際車身離地檢測](../../../evidence/web/evolution-20261231/r36/clearance/summary.json) · [首次進車庫](../../../evidence/web/evolution-20261231/r36/entry/entry.json) · [完整圈幀距](../../../evidence/web/evolution-20261231/r36/road/laps.json) · [原生回歸](../../../evidence/web/evolution-20261231/r36/test/summary.txt) · [相簿觸控](../../../evidence/web/evolution-20261231/r36/site/concept/) · [進入駕駛](../../../evidence/web/evolution-20261231/r36/site/concept_drive/) · [成品重建](../../../evidence/web/evolution-20261231/r36/site/check-package.json)。

## R37　東望洋起步、水塘看台與外港

[總覽及限制](../../../evidence/web/evolution-20261231/r37/) · [21 秒前後影片](../../../evidence/web/evolution-20261231/r37/Guia.mp4) · [17 對同機位](../../../evidence/web/evolution-20261231/r37/look/) · [幾何](../../../evidence/web/evolution-20261231/r37/look/grid.json) · [曝光](../../../evidence/web/evolution-20261231/r37/look/solar.json) · [行駛](../../../evidence/web/evolution-20261231/r37/laps/) · [首次入彎失敗與修正](../../../evidence/web/evolution-20261231/r37/first_sector/) · [完整瀏覽器圈](../../../evidence/web/evolution-20261231/r37/road/) · [自動測試及載入中斷](../../../evidence/web/evolution-20261231/r37/test/) · [原始檢查程式](../../../evidence/web/evolution-20261231/r37/recipe/)

## R38　尖東梳士巴利道、行車地道與海濱夜景

[版本與對照表](../../../evidence/web/evolution-20261231/r38/README.md) · [24 秒錄影](../../../evidence/web/evolution-20261231/r38/Salisbury.mp4) · [原圖與機位](../../../evidence/web/evolution-20261231/r38/look/) · [樹列、照明、淨空及路緣](../../../evidence/web/evolution-20261231/r38/geometry/) · [原生全圈](../../../evidence/web/evolution-20261231/r38/laps/) · [網頁全圈](../../../evidence/web/evolution-20261231/r38/road/) · [測試與失敗重現](../../../evidence/web/evolution-20261231/r38/test/) · [覆核程式](../../../evidence/web/evolution-20261231/r38/recipe/check_evidence.py)。診斷遮罩只用於識別木質部分，影片及主圖均為實際 Godot 畫面。

## R39　特別賽道進場

[試版取捨](../../../evidence/web/evolution-20270101/r39/README.md) · [交付版報告](../../../evidence/web/evolution-20270101/r39/second/README.md) · [28 秒實錄](../../../evidence/web/evolution-20270101/r39/second/film/C1.mp4) · [尖東新舊對照](../../../evidence/web/evolution-20270101/r39/second/lab/summary.json) · [共用限速下的所有請求](../../../evidence/web/evolution-20270101/r39/second/lab/shared/server.json) · [下載中改選](../../../evidence/web/evolution-20270101/r39/second/tests/late/swap.json) · [完整比賽](../../../evidence/web/evolution-20270101/r39/second/road/laps.json) · [重測方法](../../../evidence/web/evolution-20270101/r39/recipe/README.md)

R39 [公開版紀錄](../../../evidence/web/evolution-20270101/r39/second/README.md#github-pages-公開版) · [初次失敗](../../../evidence/web/evolution-20270101/r39/second/pages/first-attempt/http.json) · [完整重驗](../../../evidence/web/evolution-20270101/r39/second/pages/http.json) · [開局對照](../../../evidence/web/evolution-20270101/r39/second/pages/launch.json) · [跨版舊分頁](../../../evidence/web/evolution-20270101/r39/second/pages/handoff/handoff.json) · [四線操作](../../../evidence/web/evolution-20270101/r39/second/pages/touch)

## R40　荃錦公路邊坡與林線

[同機位原圖](../../../evidence/web/evolution-20270101/r40/gallery.md) · [連續行車對照](../../../evidence/web/evolution-20270101/r40/film/Twisk.mp4) · [16 次行車同限制](../../../evidence/web/evolution-20270101/r40/README.md) · [首輪同覆測判決](../../../evidence/web/evolution-20270101/r40/road/recheck.json) · [地形驗證](../../../evidence/web/evolution-20270101/r40/geometry/verified.json)

## R41　實景續跑、路段導覽與荃錦街景

[R41 實跑報告](../../../evidence/web/evolution-20270101/r41/README.md) · [實景街景原圖](../../../evidence/web/evolution-20270101/r41/gallery.md) · [同機位影片](../../../evidence/web/evolution-20270101/r41/film/Architecture.mp4) · [尖東瀏覽器片段](../../../evidence/web/evolution-20270101/r41/film/Seafront.mp4) · [路段與完賽頁](../../../evidence/web/evolution-20270101/r41/controls/checks.json) · [分包取消測試](../../../evidence/web/evolution-20270101/r41/tests/claimed.json) · [所有配對](../../../evidence/web/evolution-20270101/r41/road/paired.json) · [主機記錄](../../../evidence/web/evolution-20270101/r41/road/preflight.json) · [停頓對應採樣](../../../evidence/web/evolution-20270101/r41/road/host_windows.json)

## R41　GitHub Pages 公開驗收

[公開站實測](../../../evidence/web/evolution-20270101/r41/README.md) · [部署](https://github.com/penny323mo/touge-run/actions/runs/53201134085) · [公開內容逐項驗證](../../../evidence/web/evolution-20270101/r41/pages/http.json) · [四站觸控](../../../evidence/web/evolution-20270101/r41/pages/touch/)。建置 a1b44a6eb1fcdcd9f07a91d2e253ab83385380f28ebd8d637de689fd0917cc11。

## R42　尖東海旁嘅街道比例

[實跑報告](../../../evidence/web/evolution-20270102/r42/README.md) · [同機位影片](../../../evidence/web/evolution-20270102/r42/film/Harbour.mp4) · [網頁雨夜](../../../evidence/web/evolution-20270102/r42/film/HarbourNight.mp4) · [原始對照](../../../evidence/web/evolution-20270102/r42/compare.json) · [手機畫面](../../../evidence/web/evolution-20270102/r42/phone/pairs.json) · [場景](../../../evidence/web/evolution-20270102/r42/geometry/verification.json) · [完整駕駛](../../../evidence/web/evolution-20270102/r42/road/paired.json)

## R42　GitHub Pages 公開驗收

[公開站實測](../../../evidence/web/evolution-20270102/r42/README.md) · [部署](https://github.com/penny323mo/touge-run/actions/runs/53285722095) · [公開內容逐項驗證](../../../evidence/web/evolution-20270102/r42/pages/http.json) · [四站觸控](../../../evidence/web/evolution-20270102/r42/pages/touch/)。建置 934eb320dee8775c75017c6cae4b3f2abb115415fb67198109c645512125beca。
