# R28 · 從總統酒店到葡京入彎

**PARTIAL PASS**　Web 遊戲 R27 `e2cf9685` → R28 `26f0a3a3`。驗收範圍係總統酒店塔身、四金閣、廣州街、藝園及永利外圍。鏡頭冇拉近，唔改操控、輔助、計時、存檔或碰撞。未驗實體 iPhone，未校對嘅後座、停車場內部和店面均屬推算。

## 從車手座位認路

[相同位置、方向、畫質與車輛](test/frames.json)的 35 組追車圖來自手機橫向 WebKit，停車校對用，時間及風吹樹葉會有差異。連結指向遊戲畫布原圖或 844 × 390 瀏覽器截圖，無事後重新打燈。以下選取最容易喺手機睇出差異嘅位置。

| 行車位置 | R27 | R28 | 要睇嘅地方 |
|---|---|---|---|
| 1,650 米夜間 | [之前](base/copperNight-phone.png) | [之後](release/copperNight-phone.png) | 天橋前左方的弧形酒店及名店街 |
| 1,690 米 | [之前](base/goldDay.png) | [之後](release/goldDay.png) | 右上住宅實牆和左邊園路、樹冠 |
| 1,718 米 | [之前](base/kamDay.png) | [之後](release/kamDay.png) | 100 米牌後公園與行車道路邊的分隔，右側住宅窗台 |
| 1,738 米 | [之前](base/courtDay.png) | [之後](release/courtDay.png) | 護欄後入口及行人路。對照[被淘汰的路緣](park-b/courtDay.png) |
| 1,836 米 | [之前](base/turnDay.png) | [之後](release/turnDay.png) | 左邊最後一組看台後方，原有假樓改成廣告屏及正確尺度的遠景 |
| 反向 4,334 米 | [之前](base/backDay.png) | [之後](release/backDay.png) | 反向看住宅盡頭、藝園及總統酒店 |
| 夜雨 | [之前](base/rain-phone.png) | [之後](release/rain-phone.png) | 看台前的照明及路寬 |
| 低畫質 | [之前](base/low-phone.png) | [之後](release/low-phone.png) | 相同低畫質等級，檢查窗格及標牌辨認度 |

[兩次相同資源重拍](test/recheck.json)用來分開樹葉和時鐘造成的變化。在左方 180 × 80 CSS 像素的固定區域，以任何通道相差至少 12 為界，扣除重拍也改變的像素。四個預先選定位置（1,690、1,718、1,836、反向 4,334 米）分別仍有 34.46%、38.44%、41.46%、19.18% 不同。反向另一個重拍點 backEntry 的 Y 差 0.01 米，已排除。此量度只證明正常視角有可見差異，無法判斷美感。

## 建築校對

下列是固定的引擎校對鏡頭，與追車圖分開。保留 [11 組建築配對](test/ground.json) 及 [24 組公園配對](test/garden.json) 的相機資料和影像摘要。

| 地點 | R27 | R28 | 校對結果 |
|---|---|---|---|
| 總統酒店西向 | [之前](old/day-plaza.png) | [之後](final/day-plaza.png) | 金色簷帶、塔冠高度及文字大小 |
| 從另一側望總統酒店 | [之前](old/day-wide.png) | [之後](final/day-wide.png) | 柱列、窗格和屋頂關係 |
| 四金閣 | [之前](old/day-kam.png) | [之後](final/day-kam.png) | 窗台、側牆、露台及冷氣機佈局 |
| 廣州街夜間 | [之前](old/night-grid.png) | [之後](final/night-grid.png) | 財神酒店與興富閣有各自的樓型和亮窗 |
| 藝園 | [之前](park/base/day-layout.png) | [之後](park/final/day-layout.png) | 彎曲步道、地道入口及樹列 |
| 永利弧面 | [之前](park/base/day-curve.png) | [之後](park/final/day-curve.png) | 窗列隨地腳轉彎，弧形簷線繞過圓廳 |
| 夜間 | [之前](park/base/night-wynn.png) | [之後](park/final/night-wynn.png) | 建築輪廓、玻璃和夜間燈帶 |
| 看台後文字 | [早期遮擋](park/park-b/day-script.png) | [修正後](park/final/day-script.png) | 確認文字及樹冠位置 |

* [照片量度](measure/FACADE.md)、[固定機位塔冠重測](test/tower-final.json)、[實際幾何及投影誤差](test/geometry.json)。兩個角度的塔冠佔可見塔身比例由約 13.5–13.8% 和 14.8–15.1% 改至 18.7–18.8% 和 20.3–20.5%，接近原相約 18.8–19.4% 和 20.6–20.7%。模型投影均方根誤差由 14.20、8.90 像素降至 11.14、7.46。相機配準時剔除塔樓控制點的另一組由 12.76 降至 8.96。這是相片上的偏差，不能換算為測繪精度。
* [實景與模型取捨](SPEC.md)、[財神及興富閣](streets/SURVEY.md)、[公園](park/SPEC.md)、[永利](park/WYNN.md)、[門前大牌](park/MARQUEE.md)。現場資料用於比對位置、比例和可見部位，沒有複製實景相片入遊戲。樹木遮擋、標牌高度、住宅背面及賽日臨時設施仍有不確定性。
* 獨立審核發現一版路緣跨入欄內，最深達 1.45 米。相同的 25,456 個點由 [246 個侵入](test/arts-c.log) 降至 [66 個仍在緩衝帶](test/arts-park-d.log)，最後[零個](test/check_guia_arts-26f0a3a3.log)。其中一棵跨分區棕櫚的幹和冠分配仍會在 R29 統一。R28 不改護欄或物理界線。

## 完整圈及穩定性

本機 WebKit 27.2，844 × 390 CSS 像素，畫布 2532 × 1170，GT 自動示範，無幽靈。從 GO 到 FINISHED 計算瀏覽器影格時間，另記頁面載入至起步的時間。主機每秒獨立取樣。下表列出所有完成的嘗試。沒有在計時圈錄影或截圖。

| 版本及條件 | 起步前秒數 | 行車秒數 | 平均 FPS | 最慢 1% | P95 / P99 ms | 最長 ms | >50 ms 次數 | 比例維持 | 主機連續高負載秒數 | 採用 |
|---|---:|---:|---:|---:|---|---:|---:|---|---:|---|
| [晴天 dry27](../r27/dry27/summary.json) | 14.991 | 208.446 | 59.98 | 45.72 | 19 / 21 | 73 | 1 | 是 | 0 | 是 |
| [晴天 dry28](dry28/summary.json) | 14.458 | 208.445 | 60.0 | 46.96 | 19 / 21 | 25 | 0 | 是 | 0 | 是 |
| [夜雨 wet27b](../r27/wet27b/summary.json) | 15.508 | 209.116 | 60.0 | 47.07 | 19 / 20 | 25 | 0 | 是 | 0 | 是 |
| [夜雨 wet28](wet28/summary.json) | 16.292 | 209.13 | 60.0 | 45.88 | 20 / 21 | 24 | 0 | 是 | 2 | 否 |
| [夜雨 wet28b](wet28b/summary.json) | 17.44 | 209.111 | 59.96 | 43.18 | 19 / 21 | 102 | 3 | 是 | 0 | 是 |

連續兩秒主機閒置不足 10%，或整圈換出超過 1 GiB 資料就獨立列出。採用各條件第一個符合預定幀時間、畫質、主機負載及零碰撞要求的完整圈，不按最快一圈挑選。首個夜雨圈遇到連續兩秒主機高負載，不用作比較。另見[所有圈數據](test/laps.json)及[超過 50 ms 的位置](test/stalls.json)。樣本數不足以推斷效能有提升。

夜雨第二圈最慢 1% 由 R27 的 47.07 降至 43.18 FPS，約 2,188、3,502、4,727 米分別錄到 102、58、61 ms。三處正負 250 ms 都沒有上載紋理或編譯、連結新著色器。原因未確認，會用日後相同路線的時序及位置再次檢查。不能以平均幀率抵銷這三次停頓。

## 回歸與交付

* [四圈物理與路標](test/drive-26f0a3a3.log)。GT 正向 208.450、逆向 208.333 秒，白車 211.366、211.166 秒，零碰撞、零重置。[全專案回歸](test/regression-26f0a3a3.log)檢查 278 個單元、17 個場景、50 條路線、24 組擦欄和 48 組出彎，未報錯。首次隔離匯入需要先準備中文字體，補齊後執行完整測試及乾淨匯出。
* [對應遊戲包](test/ready-build.json)、[實際分包內容](test/packs-final.json)、[幾何及光照](test/geometry-26f0a3a3.log)。澳門分包由 25,199,268 增至 26,145,780 bytes，增幅 946,512 bytes，未超過 1 MiB。重新烘焙環境遮光、太陽、簷下照明和反射。未改全屏效果或降低解像度。
* [交付範圍](DELIVERY.md)及[精簡清單](test/pages.json)。保留正常遊戲檔、相片及 12 個入口。原有 14 段影片連結停止提供。舊全圈頁改為[揀天氣或分段練習](lean/gallery/webkit-lap.png)，七車頁可[揀車對照](lean/gallery/webkit-drive.png)。此數字量度 Pages 樹的佔用量，不代表首次載入速度、Git 歷史或玩家用量。
* [換版](lean/update/launcher.json)、[新開](lean/home/launcher.json)、[觸控畫面](lean/home/moving-phone.png)、[晴天](lean/day/direct-lap.json)、[晴夜](lean/night/direct-lap.json)。模擬已載入 R27 主頁的標籤在站點切換後再選澳門，能載入 R27 賽道，正常起步並保留輔助線設定。新開正常計時 R28，在兩種光照下加速至 67.87 km/h 再暫停。
* [WebKit](lean/gallery/webkit.json) 及 [Chromium](lean/gallery/chromium.json) 都打開十二頁，轉換場景、操作分隔線、切換車款、核對連結與網絡。香港和車庫頁只驗開啟及版面。[輪替測試](test/rotation.log) 用極小測試檔案驗證連續兩次換版、缺件、同名異檔、禁止覆寫及拒絕第三版。正常網頁換版只需 `python3 -B tools/package_update.py PREVIOUS_SITE RAW_GAME NEW_SITE` 建立候選目錄，不會推送。發布與部署驗證分開。

獨立 Sol 發布檢查已核對前一版 40 個程式及內容檔的名稱、大小和摘要，另要求正式換版後覆核網上檔案及舊分頁實際載入。

主觀前後分數 **UNVERIFIED**。實體 iPhone 的幀率、溫度、音效、人工操作感及澳門本地玩家辨認度仍未驗收。下一步處理看台近距離、葡京入彎的救援車、地面標線及支架遮擋。
