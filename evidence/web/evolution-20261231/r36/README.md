# R36　CONCEPT GT

[設計和驗收準則](../../../../docs/specs/garage/CONCEPT.md) · [可拖動前後對照](https://penny323mo.github.io/touge-run/concept.html#nose) · [12 秒行車影片](compare/GT.mp4) · [展廳](https://penny323mo.github.io/touge-run/?lang=zh&garage=gt)

## 睇邊度

用同一輛車、相機、車色、光線、輸入和賽道位置對照。左邊的連結是 R35 遊戲 `6c88e360`，右邊是 R36 遊戲 `3ae301ad`。網頁工具和實拍照片的提交為 `10d174f2`。相片是遊戲原生版的實際畫面。瀏覽器另行走完相簿、展廳及實際駕駛流程。

|場面|改動前|改動後|正常觀看時的差異及限制|
|---|---|---|---|
|正面|[舊](views/before/nose.png)|[新](views/after/nose.png)|頭燈下面有可見的進氣口內壁、導流片和前唇。車頭的改變在展廳最明顯。|
|斜前|[舊](views/before/lip.png)|[新](views/after/lip.png)|從側面查看唇邊的厚度、擋風玻璃遇光方向和輪拱間隙。玻璃仍然遮蔽車內。|
|車尾|[舊](views/before/tail.png)|[新](views/after/tail.png)|回折燈帶分出左右，各自沿車尾弧度收窄。|
|斜後|[舊](views/before/wing.png)|[新](views/after/wing.png)|比較側面、尾翼受光的上沿及下方的空隙。|
|澳門晴天|[舊](views/before/straight.png)|[新](views/after/straight.png)|以遊戲跟車距離看尾燈和尾翼。正面進氣口在此角度看不見。|
|同段制動|[舊](views/before/brake.png)|[新](views/after/brake.png)|檢查燈帶亮起的形狀和車身俯仰。|
|香港黃昏|[舊](views/before/harbour.png)|[新](views/after/harbour.png)|比較另一種車色與天空反光下的尾翼輪廓。|
|東京雨夜|[舊](views/before/c1.png)|[新](views/after/c1.png)|確認雨中仍能分開光導與後窗，遠處精細結構仍會縮成幾個像素。|

[三個額外轉角](angles/after/) · [原始選圖對照及圖檔雜湊](views/selection.json) · [舊版攝影機記錄](views/before/views.json) · [新版攝影機記錄](views/after/views.json)

影片上舊下新，順序為澳門晴天 135–168 km/h、香港黃昏 86–132 km/h、東京雨夜 59–111 km/h，各四秒。實際 Godot 畫面保留完整 HUD。每組輸入和相機逐幀比對，煞車與放開位置一致。用固定步長記錄，無聲，H.264、1584 × 1464、30 fps、360 幀，31,388,774 bytes。影片不可用來量度即時幀率。SHA-256 `7cacf27d9594c28674aa2babe6e07d4c4e7cee36f0bd6c9249a93361fc30f97c`。

## 行駛和離地間隙

[原車實驗](clearance/sweep-before.txt)及[新件懸掛行程掃描](clearance/sweep.txt)採用同一局部平面，以 23 m/s、正反 1.25 rad/s、制動或加速做壓力測試。原車殼最低 −10.14 mm。新前唇加上原本的視覺行程只餘 8.35 mm。將 GT 車殼的視覺行程係數從 1 降至 0.65 後，原車殼及新件最低分別為 32.15 及 49.17 mm，過 30 mm 門檻。車輪懸掛、碰撞和操控未改。

[五段完整駕駛](clearance/summary.json)用 60 Hz 的固定模擬，澳門正反向及 TRK-16、17、18。每六個 tick，以 18 cm 方格裡最低的實際頂點對賽道路面抽查。每版 13,343 個時刻，車殼各查 1,601,160 次，飾件因拓撲不同各查 186,802 及 366,847 次。無漏判路面、零樣本低於路面。車殼最低由 12.54 升至 39.54 mm，新飾件最低由 91.39 降至 69.81 mm。全部樣本的 tick、里程、時間、速度、制動和車架變換一致。兩版對應完成時間同為 204,033、203,616、110,183、454,449、361,833 ms。沒有連續掃描每一個頂點，亦未涵蓋手動撞車。

`tools/vehicles/build.sh --concept --check` 重建 30,341 bytes 的兩表面飾件，前 388、後 780，合共 1,168 三角形，舊件為 1,170。主 PCK 由 25,680,456 增至 25,707,592 bytes，增加 27,136 bytes。相簿 16 份 WebP 共 3,733,260 bytes，獨立於賽車主包。未引入外部遊戲的模型或貼圖。詳見[素材紀錄](../../../../licenses/LICENSE_LEDGER.md)。

## 發佈前驗收

- [乾淨匯入後的原生測試](test/summary.txt)涵蓋 308 項單元、17 項場景、50 項賽道、模式、24 個護欄及 48 個出彎案例。第一次使用舊編輯器快取無法解析三個既有類別，隔離重新匯入後重跑。最初失敗未算入通過。
- [相簿](site/concept/)在五種視窗檢查橫直向、拖動、鍵盤、放大、網址、遮擋和圖檔失敗重試。首版在窄橫屏藏起入口，320 × 568 高度亦有溢出，已調整並重測。[重新產生的 36 個檔案](site/check-render.json)逐一核對。歷史車庫照片仍顯示原有樣本。
- [實際連結](site/concept_drive/)用 WebKit 844 × 390 進出展廳、轉動車身及進入賽道，澳門、香港、東京起步後分別錄得 52.26、52.18、49.18 km/h，無撞欄。首次檢查把展廳預取相鄰車款誤判為駕駛下載，[保留當時記錄](site/early-showroom.json)。直接進入三段駕駛分開驗證，沒有載入其他車款。
- 獨立覆核曾提出極端俯仰淨空、行駛入口和乾淨打包疑點。補上動態測試、實際連結及檔案重建核對。第二次發佈覆核結果為 Approved with minor notes。真機螢幕、玩家主觀評價和長時熱降頻仍屬 UNVERIFIED。

## 首次進入 GT 展廳

[分開計時和回讀的原始記錄](entry/entry.json)。每個入口、每個瀏覽器各做舊、新、新、舊四次獨立啟動。表列每版兩次的中位數，單位 ms。選單從開啟按鍵前計，直接網址從網頁導航起計，包含載入遊戲主包。車身欄是第一個完整尺寸車漆或玻璃繪製指令，回調欄是該次繪製的任務結束後首次 requestAnimationFrame。這是瀏覽器可以觀察到的時點，並非面板顯示時刻或觸控延遲。另行回讀地台、車身、車漆和玻璃的測試沒有混入計時樣本。

|入口|瀏覽器|車身提交 舊 → 新|下一幀回調 舊 → 新|開啟後最長幀距 舊 → 新|
|---|---|---:|---:|---:|
|選單|WebKit|101.0 → 109.0|106.0 → 114.0|93.5 → 103.5|
|直接網址|WebKit|1874.0 → 1857.5|1883.5 → 1990.5|23.0 → 25.0|
|選單|Chromium|139.95 → 142.35|142.4 → 144.15|101.0 → 104.9|
|直接網址|Chromium|2069.7 → 2141.8|2079.85 → 2150.85|28.35 → 29.1|

四組回調中位數均較舊版遲，選單增加 8.0 及 1.75 ms，直接網址增加 107 及 71 ms。各組每版僅兩次，啟動及背景負載亦有差異。不能判定長期幅度或將差別歸因於幾何，更不能宣稱載入提速。另做的回讀四項標記在同一次繪製任務完成，故檔名包含 floor 的畫面已見整部車。對照 [WebKit 舊](entry/capture/a1/webkit-direct-gt-floor.png)及[新](entry/capture/b1/webkit-direct-gt-floor.png)、[Chromium 舊](entry/capture/a1/chromium-menu-gt-floor.png)及[新](entry/capture/b1/chromium-menu-gt-floor.png)。首次點擊開車庫仍可能停頓約十分一秒。

[乾淨封裝重驗](site/check-package.json)以舊版正式站及 3ae301ad 遊戲匯出為輸入。核對 513 項內容的 SHA-256、兩份清單及整個目錄的檔名集合，均相同。附帶上一版 6c88e360 的遊戲資源供已開啟的分頁繼續行駛。未保留更舊的 R34 執行檔。

## 即時瀏覽器完整圈

所有圈都由 GO 量到 FINISHED，Mac 上的瀏覽器模擬，非實體 iPhone。WebKit 27.2 跑澳門晴天，畫布 2532 × 1170。Chromium 159.0.8154.6 跑澳門雨夜，畫布 1688 × 780。只在同一瀏覽器及相同情境內比較。兩版均用 GT、正向、輔助駕駛、無幽靈，使用同一主機、回環站和同一頁面腳本，分開重開瀏覽器。主機另有其他負載。採用原有門檻，平均至少 57、最慢 1% 所有幀的平均幀距換算至少 40 FPS、P95 不高於 21 ms、P99 不高於 25 ms。未以平均值抵消超過 50 ms 的幀。

|條件|版本|平均 FPS|1% low|P95 ms|P99 ms|最慢 ms|超過 50 ms|主機忙碌平均 %|主機換出 MiB|門檻|
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
|晴|[舊1](road/webkit/a1/summary.json)|60.0|44.75|20|22|24|0|21.09|112.62|PASS|
|晴|[新1](road/webkit/b1/summary.json)|59.99|43.7|20|22|48|0|46.11|632.38|PASS|
|晴|[新2](road/webkit/b2/summary.json)|60.0|43.93|20|21|33|0|97.48|1124.19|PASS|
|晴|[舊2](road/webkit/a2/summary.json)|59.99|44.4|20|21|35|0|99.25|0.0|PASS|
|雨夜|[新1](road/chromium/b1/summary.json)|59.99|44.64|19.4|21|53|1|99.31|1569.55|PASS|
|雨夜|[舊1](road/chromium/a1/summary.json)|60.0|48.59|18.8|19.9|26.3|0|94.92|30.69|PASS|
|雨夜|[舊2](road/chromium/a2/summary.json)|59.99|44.2|19.4|21.3|55.7|1|100.0|3310.55|PASS|
|雨夜|[新2](road/chromium/b2/summary.json)|59.93|42.02|19|20.5|170.4|3|83.6|1221.92|PASS|
|雨夜|[新3](road/chromium/b3/summary.json)|60.0|48.81|18.6|19.8|30.6|0|72.83|0.0|PASS|
|雨夜|[舊3](road/chromium/a3/summary.json)|60.0|48.4|18.8|19.9|38.6|0|84.41|1078.31|PASS|

[十圈完整輸出](road/laps.json)全部達到上述門檻，畫質取樣無改變、零撞欄、零錯誤、起步後沒有重新連結 shader。起步時間並無穩定改善，WebKit 舊版 7.41、7.99 秒，新版 6.76、7.89 秒。Chromium 舊版 13.77、14.68、13.14 秒，新版 13.14、50.26、13.88 秒。第二輪新版雨夜起步異常慢，進入賽事後在進度約 2.9%、17.9% 和 41.5% 錄到 85.5、170.4 和 84.7 ms 幀距。兩版總共五個超過 50 ms 的間隔都與主機高負載或換出記憶體時段重疊。追加一組相同負載設定的完整雨夜駕駛，新舊兩版都沒有超過 50 ms 的間隔。沒有證明長幀的唯一成因，也沒有證明已消除卡頓。自動駕駛不記有效成績。顯示器實際呈現時間、個別分頁 GPU 負載、實體 iPhone 及熱降頻未量度。

**R36 判斷為 PARTIAL PASS。** 車身外形、動態淨空、對照頁、現有比賽及本機封裝達標。首次載入和最差幀距仍有變化，未提升主觀評分。乾淨目錄第一次探測引擎時未有中文字型匯入快取，其後的匯入、正式編譯及匯出記錄均無錯誤，最終主包確認包含字型。

## GitHub Pages 回讀

2027-01-01 05:16:50 UTC，[Pages 發佈](https://github.com/penny323mo/touge-run/actions/runs/53093210389)完成。發佈時主分支 6e391bec，遊戲 3ae301ad，比較頁 10d174f2，靜態分支 bbfd9956。[實際版本](pages/manifest.json)與驗收包一致。[514 個公開檔案](pages/http.json)逐檔核對 SHA-256，全數相同，包含清單本身與 SHA256SUMS，排除只供部署的 .nojekyll。公開下載的 [GT 對照片](compare/GT.mp4)亦與原檔一致。

- [開住舊版的分頁](pages/handoff/handoff.json)在更新後繼續用 6c88e360，舊引擎、主包、城市及澳門賽道均回應 200，澳門起步達 44.05 km/h。
- WebKit 27.2 在 [GT 展廳](pages/concept_drive/nose.json)及對照頁連結試駕。以 GT 分別在[澳門晴天](pages/concept_drive/brake.json)、[香港黃昏](pages/concept_drive/harbour.json)、[首都高雨夜](pages/concept_drive/c1.json)讀到新版本，三次取樣速度 52.26、52.18、49.18 km/h，無撞欄。另確認[澳門單座車](pages/test_drives/grandprix-panel.json)及[東京方程式](pages/test_drives/formula-tokyo.json)起步。
- [四條特別路線](pages/special_launch/)起步、[暫停、輔助線、行駛、重開及設定還原](pages/touch/)通過。核對[五個視窗尺寸的八組照片](pages/concept/)、[車庫](pages/garage_day/)、[東京相簿](pages/tokyo_stills/)及[網頁導覽](pages/gallery/)。
- 線上版本和入口核對 PASS。線上只確認起步和互動，完整圈數據來自前述本機匯出。實體 iPhone、散熱及玩家評分維持 UNVERIFIED。
