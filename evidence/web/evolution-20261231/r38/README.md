# R38　尖東梳士巴利道

[下載 24 秒前後對照](Salisbury.mp4) · [晴天起步](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-16&car=gt&time=day&weather=clear) · [雨夜起步](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-16&car=gt&time=night&weather=rain) · [來源及驗收條件](../../../../docs/specs/hong-kong/SALISBURY.md)

影片上面是 R37，下面是 R38。兩車在同一幀駛過相同位置。3 秒左右看地道右邊的對向車道與中央石壆，9 秒看駛出地道後的海濱。14.5 秒切到雨夜，在黃格路口留意右側的木椅和樹幹，以及左側店門前的行人路。

|紅色 GT 跟車鏡頭|改動前 · b757e011|改動後 · 2eae8149|
|---|---|---|
|地道內，154 km/h|![地道舊版](look/before/clear-0100.png)|![地道新版](look/after/clear-0100.png)|
|駛向海濱，117 km/h|![海濱舊版](look/before/clear-0260.png)|![海濱新版](look/after/clear-0260.png)|
|雨夜接近黃格，129 km/h|![雨夜舊版](look/before/wet-0140.png)|![雨夜新版](look/after/wet-0140.png)|
|黃格路口，59 km/h|![黃格舊版](look/before/wet-0224.png)|![黃格新版](look/after/wet-0224.png)|
|反跑黃昏，132 km/h|![反向舊版](look/before/reverse-0030.png)|![反向新版](look/after/reverse-0030.png)|
|反向 685 米，固定車位|![反向暗部舊版](look/before/TRK-16-night-rain-rev-685.png)|![反向暗部新版](look/after/TRK-16-night-rain-rev-685.png)|
|市內 1,180 米，固定車位|![商店舊版](look/before/TRK-16-night-rain-fwd-1180.png)|![商店新版](look/after/TRK-16-night-rain-fwd-1180.png)|

[舊版原圖](look/before/) · [新版原圖](look/after/) · [44 張原圖的雜湊](look/stills.json) · [鏡頭與行駛資料](look/metadata/) · [逐幀比對](look/motion.json) · [影片格式及雜湊](look/video.json)

## 比較方法

兩次從 Godot 4.7.2 的正式匯出來源啟動同一場景，控制交給路徑駕駛器。紅色 GT、轉向和剎車輔助各 5，畫面 1584 × 732，4× MSAA。固定 60 Hz，晴天由 146 至 676 米、雨夜由 510 至 768 米，各隔一幀錄製。上下兩段 435 和 285 對畫面合成一段 30 FPS 無聲影片。另在黃昏反跑每 18 步抽取一幀，共 90 對。810 對的時間、車身、鏡頭、速度及剎車狀態一致。固定步長的錄影只作視覺對照。

移除 HUD 的照片屬於實際賽道的固定車位觀察。核對 [72 組街景](look/views.json)、[8 組路緣近景](geometry/kerb_views.json)及[另外 27 組市區與跨線機位](geometry/away.json)。風、雨絲等瞬間變化可以不同。表內有 HUD 的截圖取自行駛紀錄。

## 地道與街道

- 原來地道對面車路是一整片灰藍色，兩側受光不同。現在用同一瀝青紋理及粗粒色調，保留冷白燈列與牆腳暖光。燈池每 12 米重複，遠處按每個像素覆蓋的距離平滑，出入口逐步過渡。[晴天地道](look/after/TRK-16-day-clear-fwd-242.png) · [雨夜地道](look/after/TRK-16-night-rain-fwd-242.png)
- 利用路政署、運輸署及地政總署資料核對橫斷面和標線。重建對向路和中央分隔帶，保留比賽路線。乾地 25、481、729 米對向與比賽車道[畫面亮度中位數比](geometry/asphalt.json)從 0.790、0.884、0.938 變為 0.974、1.041、1.045，均在 0.76–1.22 之內。這些比值只能排除明顯錯色，兩個版本原本都符合這項門檻。
- 從遊戲[讀回 23,996 個三角面](geometry/printed.json)，跟製作資料逐面相符。1,187 個標線面在 8,154 個交點離地 17.994–18.002 mm。地道 24,454 個三角面的位置及法線保持一致。[行車範圍](geometry/clearance.json)分別外擴 0.15 和 0.75 米，均沒有新增路面或街道設施侵入。
- 路緣截面從基準線抬高 125 mm，實際地面有坡差。頂面 117–199 mm，底裙埋入 5.87–87.96 mm。獨立覆核提出最高處偏高，按[逐面相交面積](geometry/extent.json)計，25.10 平方米中約 0.020 平方米超過 180 mm，佔 0.081%。[正向](look/after/TRK-16-day-clear-fwd-1.png)及[反向](look/after/TRK-16-day-clear-rev-22.png)檢查起點一帶，位於賽道護欄外。此處保留實測差異。原始檔的 kerb.gap_bad 與 error 來自對所有面套用的 18 mm 標線量尺，路緣另查頂部、覆蓋及埋深。

## 海濱與夜光

- [海傍行道樹](geometry/positions.csv)由分散的 16 棵改為 7 組共 34 棵，相距 6.27–8.07 米，橋梯、路燈和過路處有留空。[全線 248 棵](geometry/sites.json)中其餘 214 棵位置及排序保留。樹列、矮燈和長椅的細節按現有場景和公開參考重建，沒有逐件實地測量。
- 由模型提取 [21 個燈罩中心](geometry/anchors.json)，逐一核對已匯出資源。768 × 768 燈光圖裏有 2,604 格收到矮燈光，13 米外零格，與獨立重算相差最多一個 8 位色階。另外從 36,859 個低層發光三角面計算商舖反光，按距離、方向、面積及遮擋投影，保留冷暖區別。[燈光驗收](geometry/verified.json) · [建置記錄](test/generation.txt)
- 初版只有燈罩會亮。K5 在燈下已有局部光，K6 樹冠可見，樹下仍暗。K7 的亮度通道無法保存櫥窗色彩，改為一張 RGBA8 圖，R 記錄燈具，GBA 保留街舖的三色成分。K8 仍有背光樹幹消失，最後加上由枝幹方向、朝天程度和對面樓高估算的夜空反射。這種近似用在尖東全線夜間樹木，對向路面和行人路按各自材質接光。
- 以[診斷材質](lighting/diagnostic/)分離同一批樹幹，向內縮一像素，再讀取正常遊戲影像。反向 685 米樹幹下段 1,616 個像素中，低於 6/255 的數量由 K8 的 1,513 降到 0，中位數由 3.08 升至 21.47。這是[同幾何試版與交付版比較](geometry/bark.json)，舊版 R37 的樹位有別，不能套用相同輪廓。早期驗收文件列出的 1,653 是前一次輪廓取樣，風動畫會令邊界略變。診斷圖不作遊戲畫面展示。
- [雨夜三個機位](geometry/night.json)天空取樣的亮度中位數維持不變，路中三處最大中位數差為 0.49/255。反向遠處樹冠仍暗。光照為離線計算的固定高度近似，沒有逐幀模擬每個櫥窗的間接光。

## 遊玩及回歸

[五組完整物理測試與兩組有畫面的全圈](laps/results.json)共核對 46,538 步，每組新舊版本的軌跡、時間、分段和車速一致。晴天正向 1:50.599，雨夜反向 1:51.016，零撞牆、零重置。測試用隔離存檔。這些時間用來檢查物理有否被改動。

[原生測試](test/summary.txt)包括 308 項單元、17 項場景、50 項賽道、24 個護欄及 48 個出彎情境。原版在新場景檢查中出現 8 個預期失敗。另在舊版重現固定步長下退出時仍持有 8 個 WAV 資源的警告。測試退出前讓音訊混合器多處理 600 ms，舊引擎流程及新版均能乾淨退出。等待只在測試收尾，沒有加到玩家流程。[對照記錄](test/scenes.txt)

[四線網頁試跑及車庫](test/web.txt)包括暫停、切換輔助線、重開及回復原設定。[內容包失敗測試](test/course_recovery/)覆蓋重試、截斷檔和取消。正式封包對照顯示[七個尖東資源改動](look/packs.json)，主包多 8,180 bytes，尖東多 383,728 bytes，其餘 41 包和字型一致。第一次建立乾淨匯入快取時，編輯器曾在字型生成前報找不到字型，正式封包已確認包含相同的 184,543 bytes 字型，匯出及運行檢查沒有此錯誤。

[其他路線的原圖](test/routes/)同時有舊版、舊版重拍與新版。13 個機位逐像素量度三個色彩通道中最大的絕對差，再取全圖平均。澳門五處取中位，舊版重拍與新版分別為 0.0032、0.0036，荃錦五處為 0.1671、0.1790，首都高三處為 0.1428、0.1339，量尺為 0–255。[重拍數據](geometry/repeat.json)保留細微差異，未見整片路面的色調改變。

## 完整瀏覽器賽事

本機以將交付的網頁包、紅色 GT、相同路線及輸入跑至終點。A 為舊版，B 為新版。按實際次序列出，點選圈號可開啟原始逐幀數據。「最慢 1%」是最慢 1% 幀時間的平均再換算 FPS。起步是本機瀏覽器測得的 GO 耗時。負載為全機 CPU 取樣平均，換出為主機記憶體頁數換算的 MiB。

### WebKit 27.2　晴天　2532 × 1170

|圈|起步 s|平均 FPS|最慢 1% FPS|P95 ms|P99 ms|首 10 秒最長 ms|全圈最長 ms|超過 50 ms|負載 %|換出 MiB|畫質維持|節奏達標|
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
|[A1](road/webkit/a1/harbour.json)|6.673|60.0|44.17|20|22|24|33|0|86.45|0.0|是|是|
|[B1](road/webkit/b1/harbour.json)|7.812|60.0|45.61|19|21|22|28|0|98.1|0.0|是|是|
|[B2](road/webkit/b2/harbour.json)|7.041|60.0|43.11|21|22|23|33|0|32.93|0.0|是|是|
|[A2](road/webkit/a2/harbour.json)|7.065|60.0|44.17|21|22|22|25|0|25.85|0.0|是|是|

### Chromium 159.0.8154.6　雨夜　1688 × 780

|圈|起步 s|平均 FPS|最慢 1% FPS|P95 ms|P99 ms|首 10 秒最長 ms|全圈最長 ms|超過 50 ms|負載 %|換出 MiB|畫質維持|節奏達標|
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
|[B1](road/chromium/b1/harbourWet.json)|26.471|60.0|47.91|18.9|20.3|23.3|23.3|0|27.27|0.0|是|是|
|[A1](road/chromium/a1/harbourWet.json)|14.14|60.0|48.61|18.7|20|20.9|23.1|0|27.45|0.0|是|是|
|[A2](road/chromium/a2/harbourWet.json)|10.265|60.0|48.32|18.8|20.2|21.3|22|0|21.9|0.0|是|是|
|[B2](road/chromium/b2/harbourWet.json)|10.05|60.0|47.16|19.2|20.5|20|25.8|0|28.16|0.0|是|是|

[所有圈及主機取樣](road/) · [幀時間和畫質重算](road/laps.json) · [途中著色器及長幀](road/start.json)

由 GO 到終點量度瀏覽器動畫回呼間隔，沒有用固定步長影片估計 FPS。兩個瀏覽器的畫布不同，只可在同一引擎與畫質內比較。主機高負載和長幀同時出現只代表時間重合，不能判斷因果。這些觀測無法代替手機螢幕實際呈現、觸控延遲、獨立 GPU 佔用或長時間溫度。

## 起步時間及操作

[逐段時間](road/startup.json)顯示 Chromium 雨夜 B1 開頁至起步量度點為 26.47 秒，當中由場景建好至預熱完成佔 16.46 秒。A1 是 14.14 秒，預熱佔 5.65 秒。反序重跑時 A2、B2 分別為 10.27 和 10.05 秒，兩次預熱均約 1.6 秒。第一次 B1 的額外等候仍未釐清，量度不能區分驅動程式快取、首次渲染與其他系統因素。

另以[正常玩家連結](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-16&car=gt&time=night&weather=rain)的相同參數從本機交付包開啟，關閉自動駕駛，每次啟用新的 Chromium 程序及隔離的使用者目錄，不清除作業系統或顯示驅動快取。以遊戲實際發出 driving 記號計算，次序 A1 / B1 / B2 / A2 的時間為 11.40 / 10.22 / 9.18 / 10.09 秒。這項測試不混入全圈結果。[觸控模擬](recipe/open_night.cjs)按油門到 47.25 km/h，再按剎車至 3.01–3.62 km/h，四次均無碰撞，賽事仍有效。[開始和煞車資料](test/night/starts.json) · [新版加速截圖](test/night/b1/driving.png) · [新版減速截圖](test/night/b1/braked.png)

## 結論

- 本輪範圍內，對向路及地道受光、海濱樹幹可見度、完整駕駛和網頁幀距達標。新舊各四趟，平均均為 60 FPS，每趟維持起步畫質，沒有超過 50 ms 的幀距。新版最慢 1% 為 43.11–45.61 FPS（WebKit）及 47.16–47.91 FPS（Chromium）。數據支持改景後維持流暢度，沒有證明整體加速。
- 獨立覆核檢視遊戲差異、地道和海濱原圖、照明、樹幹與路緣。先前未齊全圈結果，現補回八趟完整資料。起步時間波動、反向遠樹及起點護欄外局部路緣高差仍保留記錄。
- 實機 iPhone 連續多圈、螢幕呈現、溫升、真實觸控延遲及玩家主觀評分均為 UNVERIFIED。沒有以測試數量推算畫面分數、整個專案完成度或等同主機級產品。

## 如何覆核

[讀取保留的證據](recipe/check_evidence.py)不會執行遊戲。由 repo 根目錄執行下列指令，會重算保留的相片及短片雜湊，比對 810 組時間、相機、車身及控制紀錄，核對 7 組全圈結果、燈具與樹幹樣本。將原生錄影合成後只保留交付影片、逐幀雜湊及選定的 PNG，沒有再把所有來源幀提交一份。

```sh
python3 -B evidence/web/evolution-20261231/r38/recipe/check_evidence.py
```

重新進行測試時，使用已匯入的隔離副本，兩版分別提供全新的使用者資料夾及輸出路徑，依照 [Hong Kong 重建說明](../../../../tools/hk/README.md)準備環境。移動對照重用 [R37 跟車程式](../r37/recipe/matched.gd)及[逐幀核對](../r37/recipe/check_motion.py)。固定視角重用 [R37 場景程式](../r37/recipe/views.gd)及[本輪相機檢查](recipe/check_stills.py)。用戶目錄須與真實存檔分離。

|輸入|啟動遊戲後的參數|
|---|---|
|晴天跟車|`TRK-16 day clear 0 6.5 435 2 fwd`|
|雨夜跟車|`TRK-16 night rain 0 16 285 2 fwd`|
|反跑抽查|`TRK-16 dusk clear 0 80 90 18 rev`|
|雨夜固定車位|`TRK-16 night rain fwd 481 729` 和 `TRK-16 night rain rev 685`|

隔離環境的 HOME 及 CFFIXED_USER_HOME 指向同一個空白目錄。跟車程式要求 GARAGE_TEST_PROFILE=isolated 及已建立的 GT_FRAMES 輸出目錄。固定機位和識別程式要求 HK_TEST_PROFILE=isolated 及 HK_PHOTO 輸出目錄。移動畫面設 60 Hz 固定步長，匯出 1584 × 732。固定相機和[識別材質的場景程式](recipe/bark.gd)用相同的車位與視角。正式畫面的色值由[樹幹檢查](recipe/bark.py)讀取。[地面回讀](recipe/terrain.gd)及[面積計算](recipe/kerb_extent.py)用 NumPy、Shapely 2，影像分析另用 Pillow、SciPy。WebKit、Chromium 測試重用[全圈程式](../r35/recipe/web_lap.sh)，晴天採用 harbour，雨夜採用 harbourWet。[全圈核對](../r37/recipe/web_pairs.py)和[起步階段](recipe/startup.py)可從保留的 JSON 及 CSV 重算。

## GitHub Pages 回讀

[2027-01-01T07:48:05Z 發佈工作](https://github.com/penny323mo/touge-run/actions/runs/53108831515)通過。主分支發佈點 ac97d350，遊戲 2eae8149，靜態分支 4cc65eb1。[版本清單](pages/manifest.json)及[全部 514 項 HTTP 回讀](pages/http.json)逐一核對。SHA-256 清單雜湊 `5e58df3d7b4316e2dfc34da5a1be370e6d9f452c33bdfa5fd6567832e6bf105d`。[遊戲實錄對照影片下載](https://raw.githubusercontent.com/penny323mo/touge-run/ac97d350809b425e3b2e9b9c649b6d69566af3fd/evidence/web/evolution-20261231/r38/Salisbury.mp4)已由公開網址讀回核對檔案。

- [原有分頁](pages/handoff/handoff.json)更新期間仍可在舊版 b757e011 載入澳門並行駛。另開[四款特別路線](pages/special_launch/)均讀到新版，澳門、尖東、荃錦及首都高的起步取樣速度依序為 49.21、43.98、42.15、44.4 km/h。四線都有[暫停、輔助線、再駕駛、重開和設定還原](pages/touch/)記錄。
- [GT 展廳與三個試駕入口](pages/concept_drive/)、[澳門及東京單座車](pages/test_drives/)、[對照相簿](pages/concept/)和[車庫](pages/garage_day/)皆可用。
- 網上起步及由舊版過渡的驗收為 PASS。首輪首都高重開逾時，重測結果見下方。全圈時間來自本地匯出包，手機尺寸模擬不能驗證實體 iPhone 的持續表現。

### 公開連結開局及重開

從[尖東雨夜連結](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-16&car=gt&time=night&weather=rain)開新 Chromium 程序。每趟使用獨立設定檔、844 × 390 觸控視窗和 1688 × 780 畫布。[測試程式](recipe/open_night.cjs)按油門再剎車，沒有自動駕駛。三次起步均為有效場次，沒有撞牆。表內「預熱」為場景建立後的耗時，其餘時間從開頁起計。速度讀數來自遊戲遙測。連結內的按鍵測試畫面稍後才截取，車速錶讀數可有少量差異。

|測試|內容包就緒 s|場景建好 s|預熱 s|起步 s|加速後 → 剎車後 km/h|
|---|---:|---:|---:|---:|---:|
|[同步核對公開檔案及其他瀏覽器](pages/harbour_pedals/live/result.json)|17.967|19.000|25.820|47.810|[46.30](pages/harbour_pedals/live/driving.png) → [3.30](pages/harbour_pedals/live/braked.png)|
|[單獨重測 1](pages/harbour_solo1/live/result.json)|16.803|17.461|1.634|22.096|[47.25](pages/harbour_solo1/live/driving.png) → [3.01](pages/harbour_solo1/live/braked.png)|
|[單獨重測 2](pages/harbour_solo2/live/result.json)|16.381|17.044|1.630|21.673|[47.25](pages/harbour_solo2/live/driving.png) → [3.01](pages/harbour_solo2/live/braked.png)|

三次都是同一版本。首次預熱較兩次單獨重測多約 24 秒。兩次重測仍需約 16 秒才備妥內容包，這個時間包含引擎啟動。沒有對外網、作業系統或顯示驅動快取作控制，無法由這三次起步確定原因或推論手機實際速度。

[保留的兩次失敗](pages/first_attempt/failures.json)包括首輪 WebKit 在首都高重新開始時已進入倒數，15 秒內未觀察到再次駕駛，[截圖全黑](pages/first_attempt/touch/tokyo-error.png)。其後首次獨立啟動 Chromium 在 180 秒後超時，未進入網址，沒有遊戲載入時間。系統當時負載很高，未能證明跟上述現象的因果關係。待主機恢復空閒後，以原來的逾時設定重新測試，[首都高](pages/touch/tokyo.json)連同另外三線均可切換輔助線、回到賽事、重新開始和還原設定。黑畫面未能重現，原因待查。

### 首都高連續重開覆測

在一個新 WebKit 分頁重做首都高的暫停、切換輔助線及回到駕駛流程。保持同一分頁，三次經觸控選單重開並等待倒數結束，再用鍵盤油門加速。下表時間從發出重開觸控到測試觀察到 RUNNING，包含倒數。[測試程式](recipe/restart.cjs) · [遊戲數據](pages/tokyo_restart/results.json) · [畫面檢查](pages/tokyo_restart/frames.json)

|次序|重開至可駕駛 s|加速後 km/h|畫面|
|---|---:|---:|---|
|1|3.076|43.88|[倒數後](pages/tokyo_restart/ready-1.png) · [行車](pages/tokyo_restart/moving-1.png)|
|2|3.056|43.88|[倒數後](pages/tokyo_restart/ready-2.png) · [行車](pages/tokyo_restart/moving-2.png)|
|3|3.064|43.88|[倒數後](pages/tokyo_restart/ready-3.png) · [行車](pages/tokyo_restart/moving-3.png)|

首輪失敗時的 844 × 390 截圖全圖 RGB 最大值為 0。這六張覆測原圖都能辨認路面、車輛和駕駛介面。對每張原圖額外記錄中央範圍（橫向第 200–643 像素，縱向第 60–329 像素，從 0 起計）的 RGB 平均值。三次均沒有碰撞。這項測試可以證實當時畫面已恢復，未釐清第一次失敗的原因。

## 同一解像度的瀏覽器補測

[新增八圈逐幀記錄](common/)全部使用 1584 × 732 的畫布。兩個瀏覽器各自交換兩版的出場次序。新版四圈平均 60.0 FPS，P95 為 19–21 ms，P99 為 19.9–23 ms，沒有超過 50 ms 的幀或自動降畫質。舊版第一圈有一幀 61 ms。WebKit 晴天最慢 1% 舊版為 43.85、44.31 FPS，新版為 43.00、43.34 FPS。Chromium 雨夜最慢 1% 舊版為 47.40、50.62 FPS，新版為 46.78、48.94 FPS。主機負載有差異，這些結果不足以證明更新提升效能。

兩次公開連結的獨立測試都在開頁逾 16 秒才完成內容包階段。按[舊版清單](../r37/pages/manifest.json)及[新版清單](pages/manifest.json)，引擎 WASM、主程式 PCK、城市和尖東賽道四個檔案合計由 84,661,716 增至 85,053,624 bytes。這是未計 HTTP 壓縮和快取的檔案大小，不能單憑大小判斷下載時間。
