# 荃錦公路近景同實景賽道導航

[荃錦公路 31.5 秒對照影片](film/Architecture.mp4) · [尖東 15 秒瀏覽器行車](film/Seafront.mp4) · [原圖同機位資料](gallery.md)

上半畫面係上一輪本機 R40（cf132e1c），下半係 R41（f9115af5）。先睇第 6 秒右邊露台，然後第 16 秒右方村屋，最後第 24 秒路燈後面嘅外牆。上一輪未單獨發佈，故流暢度另用本輪開始時嘅 GitHub Pages 公開版 R39（f3e70d88）對比。由公開版開始嘅山坡及林線改動見 [R40 實跑](../r40/README.md)。

|行車時間|駕駛視線|改動前|改動後|
|---|---|---|---|
|0–4.5 秒|南豐中心反射、住宅塔樓同政府合署頂部|[荃灣](before/TRK-17-day-clear-fwd-130.png)|[荃灣](after/TRK-17-day-clear-fwd-130.png)|
|4.5–9 秒|木棉下轉角同二、三樓露台退位|[排屋](before/TRK-17-day-clear-fwd-220.png)|[排屋](after/TRK-17-day-clear-fwd-220.png)|
|9–13.5 秒|山腰窗格、樓群同林線比例|[山腰](before/TRK-17-day-clear-fwd-1410.png)|[山腰](after/TRK-17-day-clear-fwd-1410.png)|
|13.5–18 秒|川龍 1D 灰簷、窗框同天台設備，同後面嘅平台分開|[村前](before/TRK-17-day-clear-fwd-4380.png)|[村前](after/TRK-17-day-clear-fwd-4380.png)|
|18–22.5 秒|市區入夜後各層有獨立窗燈|[荃灣](before/TRK-17-night-rain-fwd-92.png)|[荃灣](after/TRK-17-night-rain-fwd-92.png)|
|22.5–27 秒|車頭燈照亮車道，唔再令側面屋牆成幅發白|[排屋](before/TRK-17-night-rain-fwd-220.png)|[排屋](after/TRK-17-night-rain-fwd-220.png)|
|27–31.5 秒|近路窗燈、屋簷同草叢遮擋|[川龍](before/TRK-17-night-rain-fwd-4380.png)|[川龍](after/TRK-17-night-rain-fwd-4380.png)|

### 木棉下雨夜，220 米

**R40**

![R40 開燈後出現大幅亮白外牆](before/TRK-17-night-rain-fwd-220.png)

**R41**

![R41 路燈下可辨認露台同個別窗燈](after/TRK-17-night-rain-fwd-220.png)

七段連續遊戲畫面由實際 Godot 賽事場景起步，紅色 CONCEPT GT，輔助 5 / 5，自動駕駛。固定 60 Hz 模擬，每兩個物理步擷取一張 1584 × 732 原圖，保留追車鏡頭、收起介面。上下畫面逐格核對車身、車速、鏡頭及輸入，945 對相同，兩版都無撞牆或重置。[機位、里程與速度](compare.json) · [實際版本](geometry/versions.json) · [擷取方式](../r40/recipe/drive.gd)。畫面外面加版本標籤。影片靜音，固定時步錄影不作幀率測試。

## 路名有咩用

由 [SF Racing](https://sf-racing-sigma.vercel.app/m/lite12/) 試駕得到嘅啟發，係轉彎之後可以即時分辨到邊一段，同埋知道下一個目標有幾遠。用本作四條實景賽道嘅測線整理出 51 段，繁中同英文，保留原有跑線同彎向提示。冇把外站嘅車、聲音、街景或程式放入遊戲。[位置、來源同規格](../../../../docs/specs/hong-kong/SPECIAL_ROUTES.md)

- [出發](film/anchors/after-0.png)睇小地圖旁嘅路名。尖東由梳士巴利道進入下通道，然後到尖東海旁，下面欄位換成科學館道。呢個係路段識別，唔指示玩家駛離主線。接近終點會顯示剩餘距離。
- [窄桌面原型](controls/compact/prototype/homes.png)曾經遮到左後燈。[修正後](controls/compact/after/homes.png)改放小地圖上面。36 組截圖係 24 組 WebKit、6 組標準桌面及 6 組桌面原型改前改後。成對座標相同，總共三組平板比例沿用原來 300 萬像素上限，兩版渲染比例皆為 0.6724。其餘為 1.0，全部用 4× MSAA。一般路線無新增路名。
- [舊版成績頁](controls/continuation/before/17-zh-fwd-results.png)按落去會跳返普通第一關。[新版](controls/continuation/after/17-zh-fwd-results.png)列出下一站，實景計時賽會由澳門去尖東，再去荃錦、東京，最後返澳門。四個按鈕實際按過，下一站都保留車款同方向，抵達後全部開到車。中途起步嘅測試時間唔會入榜。
- 尖東影片係兩次獨立 Chromium 瀏覽器實跑，844 × 390，從 163 米起步，保留介面同實際畫面節奏。[兩組影格定位](film/anchors/alignment.json)對準比賽時間，兩邊容許數十至百多毫秒偏差。別用變檔或某一格位置去推論操控差異。[過界及轉場資料](controls/checks.json)

## 畫質、載入同重試

[分項測試紀錄](tests/targeted.json)涵蓋突發停頓、持續低幀、手動低畫質、重選自動、暫停同重試。突發大停頓仍即場保護流暢度，下次起步讀回之前穩定嘅自動檔。持續負載下嘅降級會保留。用上輪八場嘅回調間隔重播兩種取樣方法，[16 種決策](tests/policy/policy-report.json)當中四種喺重開時保留到較高檔位。呢部分只驗設定邏輯，未測實體 iPhone 長時間發熱。

[本地模擬斷線](controls/download/)時，選路頁三種取消由按掣到測試伺服器收到斷線為 404–447 ms，成績頁轉場為 11–15 ms。之前有情況超過五秒。伺服器回覆 503 後，按重試可駛入東京，讀數 23.23 km/h。[冷啟動](controls/startup/)同[檔案截斷](controls/direct/)亦分別核對。實際網絡時延因裝置及網絡而異。

## 建模依據同限制

[建築物位置及來源](../../../../docs/specs/hong-kong/TWISK_ARCHITECTURE.md) · [幾何資料](geometry/twisk.json) · [重建檢查](geometry/verified.json) · [原生測試](tests/native/summary.json)

荃錦公路保留 349 個近景同 696 個背景建築識別碼，其中 204 個近景有配對高度。用實測輪廓限制樓高和平台，窗格、個別露台、房間燈光同冷氣機由參考相片推算。南豐中心由預計算嘅天際線近似反射天空、樓群同山勢，唔包含移動車輛。遠處部分大廈仍然偏方。場景離線幾何檢查合計 339,706 個三角面，限額 340,000。遊戲不作導航或測量用途。

荃錦內容包由公開版 11,980,448 bytes 增至 13,324,000 bytes，其餘 41 個選用包內容一致。共用字庫增加 63 個先前缺少嘅繁中字。未改存檔格式、車輛物理、賽道里程或排名規則。

## 雨夜起步實測及最後匯出

[原型完整八圈](iterations/preheat/)出現兩個問題。公開版 Chromium 第一場自動降到 2× MSAA，失去同畫質條件。候選 f9115af5 第一場雨夜起步錄到 291.9 ms 長幀，第二場同樣有行車時編譯，未達標。保留[逐場停頓](iterations/preheat/failures.json)同全機資料，沒有把呢八圈當作最後候選嘅成績。

[燈光調查](recipe/TWISK_WARM.md)發現預先顯示嘅屋群有遮擋近燈，開車時普通街景就要即時連結另一個組合。改為出發前實際畫齊兩個受光層。修正後 f6b8f12a 喺 [Chromium、WebKit 五個開局](iterations/lighting.json)頭九秒都冇新連結，雨夜逆向原本有兩次。呢組數據只驗開局。[乾淨匯出](release/tests/native/summary.json)及[日夜正反實跑](release/tests/native/drive.json)另列。

### 畫面比對邊界

影片同頁頂嘅街景對照保留製作當時嘅版本。最初重拍 23 組時，[相機、車輛及畫質相同，但時鐘未同步](iterations/clock/unlocked.json)，風、葉影、雨點嘅位置唔同。例子見 [4380 米原圖](after/TRK-17-day-clear-fwd-4380.png)及[再次拍攝](iterations/clock/TRK-17-day-clear-fwd-4380.png)。第一次用固定時鐘嘅單次診斷因試驗程式喺音效清理前關閉，未列入結果。

重拍用原有 [TRK-17 實景攝影程式](../../evolution-20261231/r31/recipe/views.gd)，[固定隨機起點](recipe/fixed_clock.py)同每秒 60 個遊戲步，拍完等待實際音效緩衝釋放。每批次兩個場景版本都由新程序開始，保留植被同雨。先對五個機位各拍三次，然後重拍所有 23 組。相機資料、天色、GT 姿態、1584 × 732 原生 3D 比例、4× MSAA、整張 PNG 嘅 SHA-256 全部相同。[兩版本逐圖記錄](release/shots.json) · [三次重測](release/fixed/clock.json) · [相同影像只保存一份，另存兩套場景資料](release/fixed/)。固定步長試驗只驗畫面，唔用嚟報幀率。

### 最後匯出重驗

f6b8f12a 重跑 [36 組同設定手機及桌面畫面、四站轉換及分包](release/controls/checks.json)。四次按「下一站」後都實際開到車，讀到 22.11–26.95 km/h。選單取消三個情境嘅本機接收斷線時間 353–428 ms，完賽畫面三種為 8–16 ms。重試由模擬 503 回復後去到 23.23 km/h。呢啲係模擬網絡故障嘅本機時間，唔係正式站下載速度。另驗[載入頁要求已經被 START 接手再取消](tests/claimed.json)，包括等候回應標頭期間嘅取消。未將樣本速度當做車輛極速。

## 荃錦公路全程駕駛

A 為 R39 網上版，B 為候選版。先後次序在兩組內對調。自動駕駛不寫入排名。每次從 GO 到 FINISHED 逐幀記錄，場景建立和預熱時間分開計。負載為整台測試機一秒取樣的 CPU 忙碌百分比，不是遊戲 CPU 或 GPU 佔用率。

[原始圈速和幀距](road/laps.json) · [開局階段](road/startup.json) · [首十秒和著色器檢查](road/start.json)

|瀏覽器及次序|版別|至起步 s|全程 s|平均 FPS|最慢 1% FPS|P95 ms|P99 ms|最長 ms|>50 ms 幀數|主機忙碌 %|畫質維持|門檻|
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
|WebKit 晴天 1|[A1](road/webkit/a1/twisk.json)|6.76|454.748|59.99|42.28|21|22|74|2|62.65|是|PASS|
|WebKit 晴天 2|[B1](road/webkit/b1/twisk.json)|6.532|454.751|59.95|41.55|21|22|94|7|38.35|是|PASS|
|WebKit 晴天 3|[B2](road/webkit/b2/twisk.json)|7.111|454.733|60.0|44.75|21|22|29|0|35.33|是|PASS|
|WebKit 晴天 4|[A2](road/webkit/a2/twisk.json)|5.98|454.737|60.0|45.12|21|22|29|0|38.74|是|PASS|
|Chromium 雨夜 1|[B1](road/chromium/b1/twiskWet.json)|7.094|456.206|60.0|48.5|18.9|19.9|31.3|0|63.91|是|PASS|
|Chromium 雨夜 2|[A1](road/chromium/a1/twiskWet.json)|7.221|456.198|60.0|50.16|18.5|19.4|27.4|0|50.25|是|PASS|
|Chromium 雨夜 3|[A2](road/chromium/a2/twiskWet.json)|7.499|456.198|60.0|49.25|18.7|19.7|26.6|0|28.36|是|PASS|
|Chromium 雨夜 4|[B2](road/chromium/b2/twiskWet.json)|7.476|456.183|60.0|48.28|18.9|20|30.1|0|26.04|是|PASS|

候選版共 4 圈， 4 圈維持畫質並達到預設幀距要求。全圈平均至少 57 FPS，最慢 1% 至少 40 FPS，P95 不高於 21 ms，P99 不高於 25 ms。
行駛期間記錄到的著色器連結次數為 0 。以上量度瀏覽器繪圖回調間隔，不能推算實體手機的螢幕輸出、觸控延時或發熱。

### 點樣解讀

- [同畫質配對](road/paired.json)有兩組晴天同兩組雨夜，每版本同一組都全程保持 3D 比例 1、4× MSAA 和特效。車款、方向、天氣、路線一致，無碰撞，無寫入排名。兩輪新版四程都冇行車中編譯或連結，[完整原始檢查](recipe/check_release.py)亦會列出舊版未通過嘅項目。
- 晴天最慢 1% 中位數從 43.70 降至 43.15 FPS，P99 均為 22 ms。雨夜從 49.70 降至 48.39 FPS，P99 由 19.55 至 19.95 ms。兩版本均符合預先訂下嘅門檻。未能證明新版更快。
- 晴天 B1 有 7 幀超過 50 ms，分佈由約 2.08 到 10.44 公里。B2 最長 29 ms。與[全機記憶體取樣](road/host_windows.json)對齊，B1 七次都有壓縮或解壓活動，未見同幀新增 WebGL 連結。單憑一秒取樣不能判斷邊個程序或工序引起。[開局及主機負載紀錄](road/preflight.json)顯示晴天 A1 同雨夜 B1 有全機壓力，晴天第一對平均忙碌比例相差 24.30 個百分點。呢兩程及所有停頓都計入。
- 比較針對本機瀏覽器嘅完整駕駛。WebKit 使用手機視窗模擬。唔代表實體 iPhone、外網速度或全部機種。主觀質感同玩家評分維持 UNVERIFIED。

## R41　GitHub Pages 公開驗收

[GitHub Pages 部署](https://github.com/penny323mo/touge-run/actions/runs/53201134085)已完成。[提交記錄](pages/remote-refs.txt)顯示 main 為 5f046325，gh-pages 為 71ce54bd。[遊戲清單](pages/manifest.json)對應 f6b8f12a。重新下載 [全部 514 個公開檔案](pages/http.json)，每項 SHA-256 同已驗收匯出一致。

[舊分頁換版實測](pages/handoff/handoff.json) · [換版後行車畫面](pages/handoff/moving-phone.png)　改版前已經打開嘅分頁喺部署後揀 TRK-17，保留上版引擎及內容包，入賽後實際開到 42.15 km/h。

|[新版由連結入賽](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-17&car=gt&time=day&weather=clear)|控制|開局秒數|油門後 km/h|煞車後 km/h|
|---|---|---:|---:|---:|
|[WebKit 晴天](pages/drive/webkit-day/result.json)|keyboard|12.639|[48.81](pages/drive/webkit-day/driving.png)|[2.93](pages/drive/webkit-day/braked.png)|
|[Chromium 晴天](pages/drive/chromium-day/result.json)|touch|10.371|[47.95](pages/drive/chromium-day/driving.png)|[0.01](pages/drive/chromium-day/braked.png)|
|[Chromium 雨夜](pages/drive/chromium-rain/result.json)|touch|10.604|[44.67](pages/drive/chromium-rain/driving.png)|[0.04](pages/drive/chromium-rain/braked.png)|
|[WebKit 雨夜](pages/drive/webkit-rain/result.json)|keyboard|12.705|[45.65](pages/drive/webkit-rain/driving.png)|[0](pages/drive/webkit-rain/braked.png)|

每場用隔離瀏覽器設定檔。開局時間包括網絡、載入與倒數，只量該次。數字只描述抽樣時刻，唔係最高車速。[從主頁揀賽道](pages/home/)四站均超過 40 km/h。[TRK-17 三次重開](pages/restart/results.json)由按掣到正式起步分別係 3.271、3.062、3.048 秒，包含倒數。[四站設定回歸](pages/touch/)各自驗證暫停、更改輔助線、繼續、再開、入賽和恢復原設定。公開站驗收由作者執行，實體 iPhone、發熱及主觀評分未驗。

獨立 Sol 審核另行讀取 5f046325 內嘅原始數據，重跑本機 [release gate](recipe/check_release.py)。確認四個候選圈共 109,279 個駕駛幀樣本，冇遺漏晴天停頓或起步前後嘅著色器記錄。核對 23 對固定視角原圖、945 對影片姿態記錄。原片封存每段一對PNG 來源圖，其餘片格保留姿態及雜湊記錄，無法事後逐格重新計算像素。獨立審核範圍不包括今次公開站操控。
