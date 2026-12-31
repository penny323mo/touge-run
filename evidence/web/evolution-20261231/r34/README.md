# 東京 C1　從常盤橋開到江戶橋

[晴天開賽](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-18&car=gt&time=day&weather=clear&v=073ae1ed) · [雨夜開賽](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-18&car=gt&time=night&weather=rain&v=073ae1ed) · [手機拉圖](https://penny323mo.github.io/touge-run/tokyo.html#9020) · [下載 30 秒實跑對比，46.3 MB](https://raw.githubusercontent.com/penny323mo/touge-run/a02c5364ac82f836520b718e06ee19e3d0048180/evidence/web/evolution-20261231/r34/compare/Nihonbashi.mp4)

由東京起點開出，順向約 62% 至 67% 是本輪的路段。遊戲主線里程和實地交通標示有別。影片上面是舊版，下面是新版。第 3 秒看右邊塔樓露出的玻璃轉角，第 14 秒看右邊紅磚大樓、白色門架和天際線的距離。第 20 秒切換雨夜，重跑日本橋。天空、車、路面和相機設定維持一致。這些連結開啟網站當下版本，固定版本的完整證據保存在本目錄。

## 從車裡看見了甚麼

| 路段 | 舊版 R33 | 新版 R34 | 手機對比 |
|---|---|---|---|
| 常盤橋 8,640 m | [原圖](before/TRK-18-day-clear-fwd-8640.png) | [原圖](after/TRK-18-day-clear-fwd-8640.png) | [沿河視野](https://penny323mo.github.io/touge-run/tokyo.html#8640) |
| 呉服橋 8,960 m | [原圖](before/TRK-18-day-clear-fwd-8960.png) | [原圖](after/TRK-18-day-clear-fwd-8960.png) | [街道轉角](https://penny323mo.github.io/touge-run/tokyo.html#8960) |
| 日本橋 9,011 m | [原圖](before/TRK-18-day-clear-fwd-9011.png) | [原圖](after/TRK-18-day-clear-fwd-9011.png) | [道路元標](https://penny323mo.github.io/touge-run/tokyo.html#9011) |
| 日本橋 9,020 m | [原圖](before/TRK-18-day-clear-fwd-9020.png) | [原圖](after/TRK-18-day-clear-fwd-9020.png) | [野村舊館](https://penny323mo.github.io/touge-run/tokyo.html#9020) |
| 日本橋 9,050 m | [原圖](before/TRK-18-day-clear-fwd-9050.png) | [原圖](after/TRK-18-day-clear-fwd-9050.png) | [本線門架](https://penny323mo.github.io/touge-run/tokyo.html#9050) |
| 江戶橋 9,180 m | [原圖](before/TRK-18-night-rain-fwd-9180.png) | [原圖](after/TRK-18-night-rain-fwd-9180.png) | [雨夜玻璃](https://penny323mo.github.io/touge-run/tokyo.html#9180) |
| 江戶橋 9,230 m | [原圖](before/TRK-18-day-clear-fwd-9230.png) | [原圖](after/TRK-18-day-clear-fwd-9230.png) | [倉庫拱窗](https://penny323mo.github.io/touge-run/tokyo.html#9230) |

![9,020 米前](before/TRK-18-day-clear-fwd-9020.png)
![9,020 米後](after/TRK-18-day-clear-fwd-9020.png)

- 8,554–8,700 m 及 8,956–9,078 m 原本的 3.45 m 高實心板擋住右邊街景。降低視線以上的遮擋，保留防撞基座、鋼扶手和碰撞邊界。日本銀行屋簷、常盤橋玻璃轉角、野村舊館的磚面、江戶橋倉庫的拱窗及陽台按駕駛角度調整。夜間按房間劃分亮窗。資料、照片出處與取捨見[設計及實景對照](../../../../docs/specs/shuto/EDOBASHI.md)。
- 新增日本橋及道路元標地名牌，白色門架只提示本線，不把玩家引向封閉出口。順向兩個高度在 35、60、90 米都能看見新增牌面，120 米兩者都有遮擋。逆向測試最遠至 120 米。這是幾何視線檢查，文字是否讀得清楚亦受速度和螢幕大小影響。反向沿賽道逆走，現實的內回走線並不相同。
- [G1](g1/README.md)與[G3](g3/README.md)記錄當時的嘗試、獨立審核及回歸修正。最後以兩個乾淨版本再擷取[80 對紀錄](release/photos.json)。逐對核實車身、追車鏡頭、視角、方向、時段、天氣、比例及多重取樣。這裡保存七對可查看的 1584 × 732 原始 PNG，另有[900 對同步行駛幀](compare/README.md)和原始摘要。原生遊戲的固定步長擷取不代表影片所用裝置能即時跑出相同幀率。

## 網頁實跑條件

同一部 Mac、相同 WebKit 27.2、新建 iPhone 13 尺寸的模擬頁。844 × 390、DPR 3，畫布 2532 × 1170。兩版均以同一紅色 GT、無鬼車、自動駕駛由起步行至衝線。畫質門檻是全程渲染比例 1、MSAA 4×、特效開、動態陰影與泛光關。比較瀏覽器回呼間距，沒有量度實際螢幕掃描。自動駕駛不計玩家成績。

沿用平均至少 57 FPS、最慢 1% 至少 40 FPS、P95 不超過 21 ms、P99 不超過 25 ms 的條件，另列每次超過 50 ms 的時間和進度。各場都重開瀏覽器。比較包來源版本相同的場次也會有波動，單次數據不足以證明普遍提升。

|版本與條件|平均 FPS|最慢 1% FPS|P95 ms|P99 ms|最長 ms|超過 33.33 / 50 ms|幀距及畫質|
|---|---:|---:|---:|---:|---:|---:|---|
|[R33 晴天](../r33/pace/gt/shuto/summary.json)|59.99|43.47|21|22|111|2 / 1|PASS|
|[R34 晴天](pace/shuto/summary.json)|59.97|43.01|21|22|122|4 / 2|PASS|
|[R33 逆向晴天](../r33/pace/gt/shutoRev/summary.json)|59.87|38.40|21|22|388|11 / 4|FAIL|
|[R34 逆向晴天](pace/shutoRev/summary.json)|59.95|41.31|20|22|214|8 / 2|PASS|
|[R33 雨夜](../r33/pace/gt/shutoWet/summary.json)|60.00|44.35|20|22|30|0 / 0|PASS|
|[R34 雨夜](pace/shutoWet/summary.json)|60.00|44.51|21|22|29|0 / 0|PASS|

- 晴天全圈出現 41.79% 的 84 ms、62.34% 的 122 ms。在 8,500–9,300 m 一段，約 8,671 m 的 122 ms。
- 逆向晴天全圈出現 44.41% 的 58 ms、58.30% 的 214 ms。在 8,500–9,300 m 一段，沒有超過 50 ms 的幀距。
- 雨夜全圈沒有超過 50 ms 的間距。在 8,500–9,300 m 一段，沒有超過 50 ms 的幀距。

三場都全程維持畫質，沒有撞牆、罰時、遊戲錯誤或新的 WebGL 程式連結。晴天的兩個方向共有四次長幀。逐一檢查長幀前後 750 ms，沒有觀察到程式連結或紋理上傳。逆向圈全機換出量 2,809.02 MiB，正向兩圈為零。這是整部 Mac 的累計值，不能歸因於遊戲。逆向初跑雖過門檻，**不足以判定 R33 的間歇性停頓已經解決**。

- 由起步至終點每隔約一秒取樣。晴天、逆向晴天、雨夜的最高繪製呼叫數由 352、380、358 變成 352、381、358。在 8.5–9.3 km 之間，晴天的取樣三角面峰值由 422,103 增至 447,908，雨夜由 424,022 增至 451,830，逆向由 444,038 增至 459,001。這段建築確實增加繪製工作，整圈平均幀率看不出局部負擔。里程估算由遊戲進度乘上計時路徑長度，將逆向映回同一條 13,846.593 m 主線。進度本身有取整和更新延遲。
- [記憶體抽樣](pace/capacity)另開頁進東京逆向，在起步後約 28 秒量到 R32、R33、R34 的 WebAssembly 線性記憶體容量分別為 181,600,256、183,435,264、183,435,264 bytes。R34 在這個窗口沒有再次擴容。這是已配置的可用位址範圍，不包括紋理和驅動程式，也不能當作實際常駐記憶體。
- [東京內容包](release/packs.json)為 29,187,244 bytes，增加 502,656 bytes，主要用於沿河建築、護欄及指示。主包大小維持 25,677,816 bytes。澳門、香港兩線和所有車包逐一比對，大小與檔案摘要均未改。兩個網站版本都保留前一代遊戲及其分包。相簿圖片按需載入，影片留在 GitHub，不包含在網站包。

## 長幀在甚麼時候發生

[量度結果和兩輪原始幀距](pace/recheck/result.json)另存。檢查不改動的 R34 遊戲，在每次瀏覽器動畫回呼的入口和出口取時間，亦記錄遊戲以外 callback 的間距。這個探針會額外做少量工作，所以以下兩圈不併入上面三圈。各自先在同一個瀏覽器版本、同一設定下重開晴天正向。主機負載是觀察所得，沒有刻意製造壓力。

|順序|全機忙碌均值|空閒少於 10% 的每秒樣本|平均 / 最慢 1% FPS|P95 / P99 ms|長幀 / 空檔 ms|
|---|---:|---:|---:|---:|---|
|[較忙](pace/recheck/bday/phase.json)|78.69%|251 / 384|59.95 / 42.12|20 / 21|46.66% 時 129 / 119，79.48% 時 159 / 146|
|[較空閒](pace/recheck/aday/phase.json)|35.75%|1 / 383|59.98 / 43.05|21 / 22|60.51% 時 144 / 130|

這三段間隔都以回呼之間的空檔為主。前後 750 ms 內沒有 WebGL 程式連結、著色器編譯或紋理上傳。兩圈都維持原有畫質和零碰撞、零罰時，兩次經過 8,500–9,300 m 時均沒有 50 ms 以上的間隔。較空閒一圈的全機換出量達 1,532.75 MiB，仍受其他系統活動影響。這些資料不足以判定 GPU、瀏覽器排程或換頁各佔多少，也無法證明長幀已消失。

## 由點擊到開車

[八次交錯載入](pace/recheck/loading)由本機網站導航至開始駕駛，包含約三秒倒數。每次新開 WebKit 手機環境，沿用相同路徑和設定。晴天 R33 是 8,249 及 8,158 ms，R34 是 7,877 及 7,930 ms。雨夜 R33 是 8,472 及 8,626 ms，R34 是 8,658 及 8,907 ms。每次只取一個賽道內容包。雨夜兩次都稍慢，僅有兩個樣本，亦沒有計算玩家實際網路耗時。

[舊探針](pace/recheck/input/input.json)按了十次油門，但半透明按鍵透出背景，十次都沒有達到原來的純綠色門檻。轉向加油和放手狀態正確。改為檢查按鍵上沿，按下時半徑收至 94%，讀取頂部兩道弧線的實際像素，雙向核對。第一次保留 155 / 180 ms 短按間距，[畫面 20 次轉換齊全，但只對上 13 次輸入快照](pace/recheck/rim-first/input.json)。遊戲每 250 ms 才更新公開遙測。

第二次把每次踩下和鬆開都保持 370 ms，分開核對 20 次有效觸控、全新的輸入幀和畫面。時間從瀏覽器收到觸控至首次讀到弧線移動，包含讀像素本身的開銷，沒有加上等待遙測的時間。兩版都使用 Chromium 159 模擬手機，初始透明度 75%。這項測試需要讀回畫布，與全圈幀距分開執行。

|版本|踩下中位 / 最慢 ms|放開中位 / 最慢 ms|輸入狀態|瀏覽器程序 RSS 合計 MiB，操作前 / 後|
|---|---:|---:|---:|---:|
|[R33](pace/recheck/rim/r33/input.json)|23.35 / 25.30|22.35 / 26.10|20 / 20|1,483.58 / 1,598.78|
|[R34](pace/recheck/rim/r34/input.json)|19.85 / 23.80|20.70 / 26.10|20 / 20|1,459.92 / 1,156.77|

[按下油門](pace/recheck/rim/r34/pressed.jpg) · [轉向時繼續給油](pace/recheck/rim/r34/turn.jpg)。以上是瀏覽器及開啟的渲染程序與 GPU 程序的觀察值。共享記憶體可能重複計算，程序存在時間亦不同。每版只有一組測量，不以此聲稱提升速度或省記憶體。實體 iPhone 觸控至顯示、GPU 使用率、散熱及長時間降頻仍未驗證。

## 發布與回歸

[公開建置](https://github.com/penny323mo/touge-run/actions/runs/53052229851)已完成。由實際網站取回 [497 項公開內容](pages/http.json)，逐一核對摘要，全數相符。 [發布前已開啟的舊主頁](pages/handoff/handoff.json)在更新之後仍以原有遊戲及相符內容包駛入澳門，實測 43.52 km/h。此輪只發布至 GitHub Pages。

新頁用 GT 進入[東京](pages/special_launch/tokyo.json)、[尖東](pages/special_launch/harbour.json)、[荃錦](pages/special_launch/twisk.json)及[澳門](pages/special_launch/macau.json)。[暫停及重新開賽](pages/touch)在這四線都按步驟關閉輔助線、繼續、重開並還原。Grand Prix 在澳門、Formula 在東京都從[車庫試駕](pages/test_drives)正常起步。相簿和車庫頁檢查窄屏及橫向畫面，並保留其他路線及舊圖的開啟結果。

- [WebKit](pages/tokyo_stills/webkit.json)及 [Chromium](pages/tokyo_stills/chromium.json)各自解碼 28 張原圖，四個寬度均沒有橫向捲動。WebKit 其中一張取了兩次，共 29 個回應。對照的是圖片的完整路徑集合。失敗重試只在[本機](release/retry)刻意中止一張圖片再點選，公開網站沒有攔截請求。首次合併報告錯誤地假設公開版也會注入失敗，並假設每張圖只會有一次回應。已分開覆核兩種證據。
- 在正式頁面點選[晴天比較](pages/from_viewer/9020-viewer.png)後實際駛至 [52.18 km/h](pages/from_viewer/9020-driving.png)，[雨夜比較](pages/from_viewer/9180-viewer.png)進入雨夜後駛至 [48.70 km/h](pages/from_viewer/9180-driving.png)。這兩次由鍵盤加速，另有觸控測試。網站的照片標記不是起步位置。

### 如何覆核

使用 Python 3.11 的標準函式庫，從專案根目錄讀取已提交的結果。第一個命令核對發布、版本、場景、主測及網站。第二個重算附加診斷，包含未達標的早期探針。兩個命令均不會啟動遊戲或重寫報告。

```sh
python3 -B evidence/web/evolution-20261231/r34/recipe/release.py
python3 -B evidence/web/evolution-20261231/r34/recipe/diagnostics.py
```

原始測量以 [R33 的完整賽事腳本](../r33/recipe/web_lap.sh)在本機標準網站跑三種場景。額外兩圈由 [diagnose.py](recipe/diagnose.py)為相同控制器加上 [尺寸取樣](recipe/sizes.js)及[回呼時序](recipe/raf.js)。另用 [R32 進場計時](../r32/recipe/startup.cjs)、[弧線觸控測試](recipe/gas-rim.cjs)及[實際相簿開車測試](recipe/gallery_drive.cjs)。[舊觸控測試](recipe/input.cjs)只供重現第一輪探針失效。請另開隔離瀏覽器與測試資料，以免碰到現有成績。

|項目|結果|
|---|---|
| ROUND | R34 |
| CURRENT PHASE | 發布後覆核 |
| CURRENT COMMIT / VERSION | 遊戲 073ae1e · 影像 a02c536 · Pages a05ad54 |
| OBJECTIVE | 以跟車視角辨認常盤橋至江戶橋，維持路線及可操作性 |
| ACTUAL IMPROVEMENTS | 兩段沿河視窗、分層地標、橋名牌、本線指示及可直接對照的 7 對新相片 |
| BEFORE / AFTER EVIDENCE | [80 對資料](release/photos.json) · [舊版](before) · [新版](after) · [實跑影片與逐幀記錄](compare) |
| TEST RESULTS | [G3 的原生驗證及第二輪獨立審核範圍](g3/README.md) · [網站、相簿與全圈驗證](release/verification.json)。公開發布流程及數據整理屬 SELF-REVIEW。 |
| PERFORMANCE COMPARISON | 三圈達到既定門檻，晴天及逆向仍有長幀。增加沿河計算量，幀時間及進場的比較見上文，沒有判定整體加速。 |
| QUALITY SCORE CHANGES | UNVERIFIED。沒有新玩家或實體手機盲測分數。 |
| REGRESSIONS | 新版東京包較大，雨夜進場兩個樣本略慢。修正舊版驗證工具對失敗注入和按鍵顏色的假設。 |
| REMAINING ISSUES | 長幀成因、順向 120 米牌面遮擋、推定建築細節和實機熱負載尚未解決。 |
| NEXT PRIORITY | 首次選車及展廳觸控停頓，紅色 GT 的車頭、尾燈和玻璃 |
| VERDICT | PARTIAL PASS |
