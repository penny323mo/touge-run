# R22　東望洋街道光影、圍網同換版

[試跑全圈](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-15&car=gt) · [八個實際機位及兩段行車片](https://penny323mo.github.io/touge-run/guia.html#turn) · [規格及實景來源](SPEC.md)

## 今輪改咗乜

由 R21（GitHub Pages 171962f4）到 R22（遊戲 7b7d55a / 09b47da0）。同一部 Mac WebKit 27.2 模擬 iPhone 13，GT 追車位。下表係遊戲直接擷取嘅 844 × 390 畫面。對照頁可開 2532 × 1170 原圖、拖動分隔線、切換原片或由同一位置試跑。自動行車錄影無聲，實際玩家手動完賽另驗。

|位置|R21|R22|睇邊度|
|---|---|---|---|
|葡京入彎|[之前](baseline/turn-phone.png)|[之後](release/turn-phone.png)|右側弧形玻璃、店面、門廊同入口，左側橙色頂篷、桁架同觀眾|
|起終點|[之前](baseline/start-phone.png)|[之後](release/start-phone.png)|格紋沿住路面受光，有磨損同瀝青粒面。兩旁維修站、看台分開受光|
|雨中落斜|[之前](baseline/wet-phone.png)|[之後](release/wet-phone.png)|路邊樹枝、黑黃鋼欄、彎頂實體柱同距離牌|
|夜雨直路|[之前](baseline/rain-phone.png)|[之後](release/rain-phone.png)|濕地及尾窗依同一街廓反射，樹冠下有燈光|
|水塘上方|[之前](baseline/crest-phone.png)|[之後](release/crest-phone.png)|近處護欄見立柱截面。遠處水面仍然簡化|

日間、日出、黃昏按遊戲太陽角度烘焙遮擋，光照圖取自現有街區網格、看台、坡地同樹木。夜間依路燈處理。車窗同濕地係高度圖近似反射。無新增每幀鏡頭。新增 C++17 離線工具，未更改玩家車輛物理、操控設定、存檔格式或賽道座標。[投影測試](test/projection.log) · [重烘焙檢查](test/terrain.log)

## 迭代同驗收

- [改前缺少街區反射資料](test/pre-light.log)。第一輪實景檢查見到[站牌文字及尾部色塊](prototype/turn-phone.png)同[起點格紋](prototype/start-phone.png)仍然生硬。其後加粗字形、改成貼地磨損格紋，收淡彎心積膠。兩次由獨立 Sol reviewer 覆核程式與指定截圖，均為 Approved with minor notes。第一輪提示彎心積膠，第二輪提醒上一版大堂圖片嘅保留條件。已處理。兩位均無負責執行測試，以下係作者實跑。
- [樹冠檢查之前](test/tree-before.log)有 248 棵命中道路淨空取樣，[之後](test/tree-after.log)為 0。保留全部 2,225 棵原有樹木位置。呢個係按頂點取樣，唔涵蓋所有連續三角面。圍網柱曾經[遮住 100 米牌](screen/k-wet.png)。修正後正反向各 35 塊距離牌、48 塊方向牌同網頂至少相距約 17 cm，核對 3,037 支柱同髮夾缺口。[前](test/boards-k.log) · [後](test/boards-l.log)
- [同機位對照檢查](test/compare.json)涵蓋 21 組，含逆向、低畫質、tofu 同其他賽道。相同車、位置、瀏覽器、畫質、控制鍵透明度。雨點、觀眾動作同擷取時間唔會逐像素一致。澳門包 7,345,124 → 8,854,560 bytes，包括 1,242,099 bytes 光照圖。主包多 24,268 bytes。其餘 30 個延遲載入包內容雜湊不變。
- [完整回歸](test/regression-final.log)包括 272 單元、17 場景、50 路線、24 護欄情境同 48 出彎情境。首次匯出核對同早前總時間差 383 ms。追查到 run_online 測試會保存轉向 8 同自動煞車 3。另開四個隔離資料夾作配對。全新設定 [R21](test/fresh-r21.log) / [R22](test/fresh-r22.log) 同設定 8/3 [R21](test/configured-r21.log) / [R22](test/configured-r22.log)，每種設定正反向 GT、tofu 嘅結算時間、分段同離牆距離逐項相同。16 圈全有效，零碰撞、零重置。
- Chromium 獨立網站資料，普通計時起步，無開發起點、車輛瞬移、內建自動駕駛或修改存檔。測試程式按畫面公開遙測，經觸控轉向同鍵盤油門、煞車真實跑完舊版，喺同一來源換新版，再跑完同重載。兩圈各 4 次碰欄，零重置。4 分 07.691 秒嘅舊紀錄快過新圈 4 分 09.147 秒。重載後仍有 247,691 ms、2,477 個幽靈車取樣及同一組操控設定。[舊圈](player/original-finish.json) · [升級](player/reload.json) · [新圈](player/updated-finish.json) · [再開](player/restored.json)
- 另外試過大堂開住先換網站版本，R21 可照常下載澳門、開車、切換輔助線、重開。[跨版測試](bridge/launcher.json) · [保留清單](test/runtime.log) · [壓縮讀包回歸](test/pages_packs.log)。只保留緊接上一版遊戲檔，另有四個歷史相簿。正常玩家唔會同時下載兩套遊戲。
- 試跑入口初測在開局 250 ms 後取樣，彎心同較遲擷取嘅截圖[差約 2 cm](test/entry-first.log)。改用與原圖一致嘅 1,250 ms 後取樣，保留完全相等嘅位置比對。[八個試跑同一個計時入口](test/entry-final.log)均可開車，只計時入口為有效圈。

## 全圈流暢度

同一部 Mac、WebKit、GT、2532 × 1170、渲染比例 1、實測 2× MSAA。由 GO 到 FINISHED，唔錄影，按瀏覽器畫面回調量間隔，最慢 1% 係該批間隔平均值嘅倒數。自動駕駛完整跑至終點，唔寫有效紀錄。每圈零碰撞。以下為 R21 重測同最終 R22，另列原始失敗結果。唔等於面板顯示時間或輸入延遲。

|版本|天氣|平均 FPS|最慢 1% FPS|P95 / P99 ms|最長 ms|>50 ms|行車時連結程式|
|---|---|---:|---:|---:|---:|---:|---:|
|[R21](r21-repeat/macau.json)|日間|60|46.73|19 / 21|23|0|0|
|[R22](release/macau.json)|日間|60|45.80|19 / 21|28|0|0|
|[R21](r21-repeat/guiaWet.json)|夜雨|59.97|43.24|20 / 21|76|2|2|
|[R22](release/guiaWet.json)|夜雨|60|44.48|20 / 22|27|0|0|

- R21 [首輪夜雨](baseline/guiaWet.json) 有 5 個長幀，最長 228 ms。兩輪都約喺第 9 秒同第 31 秒建立程式。[候選 H](candidate-h/guiaWet.json) 第 42 秒仍見新程式同 147 ms 長幀。之後改為預先繪製實際帶觀眾動作資料嘅批次再還原距離。[程式診斷](test/warm-i.log) · [最終同機比較](test/performance-release.log)
- [候選 I 日間](candidate-i/macau.json) 跑出 8 個長幀，最長 86 ms，未見新程式，原因未確認。[同版重測](i-repeat/macau.json) 最長 25 ms。未以重測取代失敗樣本。新版日間最慢 1% 輕微下降，夜雨 P99 增加 1 ms。兩圈通過預設預算，無證據證明整體 FPS 提高。
- 24 區地形保留 237,424 個三角面及法線，分區後可剔除視野外地面。與分區前 I 重測比較，加入立體護網後，日間及夜雨提交圖元中位數減少 15.65% 同 15.10%，繪製呼叫中位數多 12 同 11 次。[原始量測](test/terrain-release.log)

### 開局及限制

[本機交錯試跑](test/startup-release.json)，兩種次序、兩個時段、兩版各開兩次。每次新網站資料，唔清作業系統或顯示驅動快取，時間包括引擎、載入、預熱及倒數。日間平均 9.26 → 9.78 秒，夜雨 10.24 → 10.89 秒。今版入場分別多等約 0.52 同 0.65 秒。樣本少，唔將差距全歸因於預熱，亦唔代表流動網絡下載速度。

## 2026-12-30 公開驗收

**發布 PASS · 產品 PARTIAL PASS**。來源 7b7d55a，測試及換版保護 f2a5fb9。[GitHub Pages 075018a](https://github.com/penny323mo/touge-run/actions/runs/52680549487) 完成。只發布至 GitHub Pages。網站 37082163，[188 個公開檔案](pages/http.json)逐一解碼後同本機版本比較，全部匹配。[公開版 WebKit 起步](pages/launcher.json)實際由大堂選澳門，倒數、關線、加速至 43 km/h 同重開正確。[開車截圖](pages/moving-phone.png)。[葡京](pages/entry/turn.json)、[髮夾前](pages/entry/wet.json)係指定位置試跑，[全圈](pages/entry/race.json)可計時。再由公開網址擷取[葡京日間](pages/turn-phone.png)、[髮夾前雨天](pages/wet-phone.png)、[直路夜雨](pages/rain-phone.png)，車、畫質、機位、版本同本機對得上。

[直向](pages/gallery/viewer-390.json) · [橫向](pages/gallery/viewer-844.json) · [桌面](pages/gallery/viewer-1366.json)。八組圖片拖曳、鍵盤、觸控，兩段實錄播放、分章及切換時間通過。完整原圖及片放喺 Pages。主分支只收錄主要機位嘅手機尺寸、輸出摘要、原圖雜湊、測試方法同必要失敗樣本。

未量度實體 iPhone 熱降頻、CPU/GPU 佔用同輸入延遲，亦未做玩家盲評，品質評分變化為 UNVERIFIED。遊戲平面中心線 6,097.0062 米，縱坡控制點及部分外形係估算，未達 1:1。下一項係東方彎附近重複樓面、缺少入口同夜間白框發光。
