# 荃錦公路　日照、樹線同濕地夜行

[下載 31.5 秒行車對照片](film/Twisk.mp4)　·　[52 組相同位置嘅原圖](gallery.md)　·　[原定問題同驗收標準](../../../../docs/specs/hong-kong/TWISK_VERGES.md)

影片上半係 R39 **f3e70d88**，下半係 R40 **cf132e1c**。建議先睇第 6 秒嘅右坡，然後睇第 24 秒濕地上山，最後睇第 29 秒下山樹線。按下面連結可睇未經影片壓縮嘅原圖。

|行車時段|路段同觀察重點|前|後|
|---|---|---|---|
|0–4.5 秒|荃灣出發，護欄後面有實體石坡，留意草皮同岩面之間嘅直線|[R39](before/TRK-17-day-clear-fwd-51.png)|[R40](after/TRK-17-day-clear-fwd-51.png)|
|4.5–9 秒|大橋村前，右方護土牆上嘅三角接縫同左手邊樹冠形狀|[R39](before/TRK-17-day-clear-fwd-2885.png)|[R40](after/TRK-17-day-clear-fwd-2885.png)|
|9–13.5 秒|山坳，出彎路面陰影同車頂天空反光|[R39](before/TRK-17-day-clear-fwd-6511.png)|[R40](after/TRK-17-day-clear-fwd-6511.png)|
|13.5–18 秒|落石崗，近樹、對面山谷同遠處山脊|[R39](before/TRK-17-day-clear-fwd-8642.png)|[R40](after/TRK-17-day-clear-fwd-8642.png)|
|18–22.5 秒|雨夜起步，右側石面同彎道指示|[R39](before/TRK-17-night-rain-fwd-55.png)|[R40](after/TRK-17-night-rain-fwd-55.png)|
|22.5–27 秒|雨夜山坳，車燈掃過灌木，路燈照住左邊樹冠|[R39](before/TRK-17-night-rain-fwd-6511.png)|[R40](after/TRK-17-night-rain-fwd-6511.png)|
|27–31.5 秒|下山左側樹線，路標同路肩亮度須保持可辨|[R39](before/TRK-17-night-rain-fwd-8630.png)|[R40](after/TRK-17-night-rain-fwd-8630.png)|

**BEFORE · R39 · 大橋村前**

![右方混合草岩嘅三角接縫](before/TRK-17-day-clear-fwd-2885.png)

**AFTER · R40 · 大橋村前**

![石面同植物沿坡度過渡](after/TRK-17-day-clear-fwd-2885.png)

**BEFORE · R39 · 雨夜山坳**

![遠近樹冠融合成一片](before/TRK-17-night-rain-fwd-6511.png)

**AFTER · R40 · 雨夜山坳**

![樹冠同路燈之間有受光差異](after/TRK-17-night-rain-fwd-6511.png)

## 做法同限制

- [切坡同樹群原始數據](geometry/twisk.json)有 3,481 項相關樹木登記，其中 1,035 個落點用登記位置，731 個保留登記嘅高度同冠幅。總共 9,783 棵樹同 13,919 叢灌木。其餘分佈包含按地形重建嘅植被。加闊路界檢查有 359 個橫跨上空嘅高冠，最低淨高估算 5.587 m。矮冠保守外沿同檢查界最少相距 0.014 m，唔等於真實街道量度誤差。
- [重建資料、路政署樹木登記、斜坡紀錄、用料同授權](../../../../tools/hk/twisk/README.md)。起步段採用工程紀錄作形狀參考，坡腳、平台、植物同風化有藝術估算。呢次重點係用路面、近樹同山勢辨認位置，未作逐株、逐戶同期測繪。
- 車頂同路面讀取相同樹冠遮蔽場。斜坡沿世界座標連續投影，保留砌石牆同岩層差異。車燈依實際燈位、方向同高度影響林緣。雨夜路燈用已安裝嘅燈位，唔直接用原始候選數目。
- [幾何、日照、引擎讀回及駕駛](geometry/verified.json)用提交前同一組改動。實際載入荃錦路燈數目因行駛方向同天氣而變。正反向晴天、雨夜全程冇碰撞或重置。另有故意撞欄測試，兩者分開計。[乾淨版本測試](tests/native/summary.json)包括 458 個原生測試、內容包載入同更新流程。
- [影片來源](recipe/drive.gd)由起步格用紅色 CONCEPT GT 自動行車，到指定位置再逐幀錄製，物理每秒 60 次，影片每秒 30 格。四段日景同三段雨夜各 4.5 秒，無聲、隱藏計時 HUD。兩邊每格均為 1584 × 732，未裁剪、未加光或調色。標題列放喺兩個畫面外。全段共 [945 對相符遊戲狀態](compare.json)。錄影用固定時間步，唔量實時效能。
- [第一輪山體](iterations/sky01-8642.png)、[另一次植被試驗](iterations/sky02-8642.png)、[反向近坡試版](iterations/diag4-day-clear-rev-131.png)及[雨夜試版](iterations/evening03-night-rain-fwd-8630.png)只供比較。獨立覆核提出清晨燈位未接通、下山左側雨夜受光重疊、反向近坡硬陰影。修正後再覆核程式同指定靜態截圖，未見阻塞，8,630 m 左側樹冠仍偏亮。實際連續駕駛、影片同幀距由作者另查。山景主觀自評 54 → 72/100，邊坡、樹冠距離層次同低光認路改善。枝葉輪廓仍然有重複，反向 131 m 右邊嘅高樓窗格規律，另列建築工作。此分數只適用於山景。

## 荃錦公路全程駕駛

A 為 R39，B 為候選版。先後次序在兩組內對調。自動駕駛不寫入排名。每次從 GO 到 FINISHED 逐幀記錄，場景建立和預熱時間分開計。負載為整台測試機一秒取樣的 CPU 忙碌百分比，不是遊戲 CPU 或 GPU 佔用率。

[原始圈速和幀距](road/laps.json) · [開局階段](road/startup.json) · [首十秒和著色器檢查](road/start.json)

|瀏覽器及次序|版別|至起步 s|全程 s|平均 FPS|最慢 1% FPS|P95 ms|P99 ms|最長 ms|>50 ms 幀數|主機忙碌 %|畫質維持|門檻|
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
|WebKit 晴天 1|[A1](road/webkit/a1/twisk.json)|6.617|454.734|59.95|41.51|20|22|199|2|83.67|是|PASS|
|WebKit 晴天 2|[B1](road/webkit/b1/twisk.json)|9.056|454.732|59.85|36.27|20|22|336|8|63.94|是|FAIL|
|WebKit 晴天 3|[B2](road/webkit/b2/twisk.json)|7.486|454.734|59.93|39.62|21|22|141|5|67.08|是|FAIL|
|WebKit 晴天 4|[A2](road/webkit/a2/twisk.json)|6.116|454.759|60.02|41.5|21|23|31|0|31.86|是|PASS|
|WebKit 晴天 5|[A3](road/webkit/a3/twisk.json)|7.164|454.757|49.93|2.8|20|24|12515|125|57.89|否|FAIL|
|WebKit 晴天 6|[B3](road/webkit/b3/twisk.json)|6.716|454.757|60.0|45.43|19|21|33|0|45.33|是|PASS|
|WebKit 晴天 7|[B4](road/webkit/b4/twisk.json)|6.682|454.76|56.18|7.4|19|22|7765|59|68.17|否|FAIL|
|WebKit 晴天 8|[A4](road/webkit/a4/twisk.json)|12.091|454.734|58.76|17.4|19|21|2991|17|71.99|是|FAIL|
|Chromium 雨夜 1|[B1](road/chromium/b1/twiskWet.json)|9.614|456.201|60.0|48.24|18.8|19.9|45.6|0|32.74|是|PASS|
|Chromium 雨夜 2|[A1](road/chromium/a1/twiskWet.json)|6.858|456.2|59.61|29.77|19|20.3|147.3|52|66.52|是|FAIL|
|Chromium 雨夜 3|[A2](road/chromium/a2/twiskWet.json)|8.692|456.203|56.99|12.82|20.8|59|151.3|358|65.5|是|FAIL|
|Chromium 雨夜 4|[B2](road/chromium/b2/twiskWet.json)|7.672|456.208|60.0|47.38|19.2|20.4|41|0|67.45|是|PASS|
|Chromium 雨夜 5|[B3](road/chromium/b3/twiskWet.json)|29.943|456.188|58.08|12.9|19.1|20.5|3230.9|34|48.64|否|FAIL|
|Chromium 雨夜 6|[A3](road/chromium/a3/twiskWet.json)|7.405|456.198|59.99|47.31|18.9|20.1|126.8|1|38.26|是|PASS|
|Chromium 雨夜 7|[A4](road/chromium/a4/twiskWet.json)|7.195|456.206|60.0|48.48|18.9|20|32.4|0|68.47|是|PASS|
|Chromium 雨夜 8|[B4](road/chromium/b4/twiskWet.json)|7.204|456.202|59.66|28.06|19.1|21.9|106.8|32|54.3|是|FAIL|

webkit 需另看未達標場次。
chromium 需另看未達標場次。
候選版共 8 圈， 3 圈維持畫質並達到預設幀距要求。全圈平均至少 57 FPS，最慢 1% 至少 40 FPS，P95 不高於 21 ms，P99 不高於 25 ms。
行駛期間記錄到的著色器連結次數為 0 。以上量度瀏覽器繪圖回調間隔，不能推算實體手機的螢幕輸出、觸控延時或發熱。

### 測試判讀

**FAIL**。原定兩組同追加兩組均有未過項目。[首輪資料](performance-first/paired.json)及[合併檢查](road/recheck.json)一併保留。另一次 Chromium A1 中斷，剩低 [428 個全機取樣](interrupted/a1-chromium/system.csv)，唔計作完整行車。16 次完成皆無撞欄或遊戲錯誤。

- WebKit 27.2，晴天 844 × 390 CSS，3 倍畫布。首輪 A1/2 最慢 1% 為 41.51/41.50 FPS，B1/2 為 36.27/39.62。B1/2 共 13 幀超過 50 ms，其中 11 次附近有全機忙碌逾 90% 或一秒換出至少 1,024 頁。另作[八次短程診斷](diagnosis/summary.json)，起步段及終點未重現相同長停頓。短測唔參與全程比較。
- WebKit A3 喺 14.708 至 27.223 秒間冇任何繪圖回調。舊分析器要求 17.5 至 19.9 秒內至少有一個回調，遇到呢個例子會中止報表。[修正後](recipe/stalls.py)記錄完整 12,515 ms。B3 全程最大間距 33 ms，B4 最大間距達 7,765 ms 同時出現降畫質。呢幾次無法用相同畫質配對。
- Chromium 雨夜，同一 CSS 大小，2 倍畫布。B1/2 維持畫質，無超過 50 ms。B3 降畫質，B4 有 32 幀超過 50 ms，26 次附近有全機負載或換頁壓力。各次[停頓、位置同附近渲染事件](road/stalls.json)保留原始取樣。全機指標無法區分遊戲同其他程序，無法證明因果或效能提升。
- [觸控駕駛](tests/drive)、[主頁選線](tests/home)、[設定讀回](tests/touch)同[靜態場景](gallery.md)另行驗收。呢版只保留作比較，無單獨換上公開站。下一版要防止一兩段突發停頓永久降低日後重試嘅解像度，另測持續低幀時原有保護仍然有效。
