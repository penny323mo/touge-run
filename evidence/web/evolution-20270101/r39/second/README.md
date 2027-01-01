# R39　解決已下載賽道卻無法起步的問題

[首都高實錄，28 秒 MP4](film/C1.mp4) · [首都高雨夜](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-18&car=gt&time=night&weather=rain) · [澳門東望洋雨夜](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-15&car=gt&time=night&weather=rain) · [尖東雨夜](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-16&car=gt&time=night&weather=rain)

上方是 R38 `2eae8149`，下方是 R39 `f3e70d88`。這輪修正賽道下載、取消和進場。沒有改動車輛、光影或賽道模型。兩版的 [42 個分包、大小清單和引擎](lab/base.json)內容一致。主包各有 414 項，相差 80 bytes。載入器用獨立的檔案版本識別碼，讓舊頁面仍可開到自己那一版的內容。

## 起步、油門和剎車

舊版能夠收齊澳門和東京分包，遊戲卻未能在原有時限內接收數以千計的片段。本機以同一個 HTTP 服務逐個傳輸已發行的 gzip 檔，每個選配分包上限 12 MiB/s。以下用 Chromium、紅色 CONCEPT GT、雨夜、844 × 390 CSS 像素和全新瀏覽器。兩輪計時都沒有開錄影。

|地點|R38 兩次冷啟動|R39 兩次開頁至起步|實際操作|
|---|---|---|---|
|澳門東望洋|[失敗](../lab/old/a1-chromium-15-link/phase.png) · [失敗](../lab/old/a2-chromium-15-link/phase.png)|[11.142 秒](lab/courses/n1-chromium-15-link/result.json) · [8.731 秒](lab/courses/n2-chromium-15-link/result.json)|[加速至 47.33](lab/courses/n1-chromium-15-link/driving.png) → [剎至 3.22 km/h](lab/courses/n1-chromium-15-link/braked.png)|
|東京首都高|[失敗](../lab/old/a1-chromium-18-link/phase.png) · [失敗](../lab/old/a2-chromium-18-link/phase.png)|[8.859 秒](lab/courses/n1-chromium-18-link/result.json) · [8.091 秒](lab/courses/n2-chromium-18-link/result.json)|[加速至 47.74](lab/courses/n1-chromium-18-link/driving.png) → [剎停](lab/courses/n1-chromium-18-link/braked.png)|
|荃錦公路|[左轉控制組](../lab/twisk/a1/result.json)|[7.463 秒，單次](lab/twisk/b1/result.json)|[左轉通過起點彎](lab/twisk/b1/driving.png) → [剎停](lab/twisk/b1/braked.png)|

油門及剎車採遊戲遙測值。截圖在讀數之後拍攝，HUD 可能相差數幀。澳門首次預熱 4.613 秒，第二次 2.121 秒，兩次均保留。荃錦的攝影位置已在左彎前，要配合轉向，沒有把直行撞欄當作下載失敗。[完整診斷過程](../README.md)另列出失敗畫面和被否決的試版。

## 慢線上避免重複下載

實際用一條 2,720 KiB/s 的本機限速通道供 WebAssembly、主包、城市和東京共用。WebKit 27.2 分兩組跑 R38 與候選版，各兩次由網址直入。下表顯示每組實際樣本。另測一次從首頁按東京，該次用了預設晴天，不計入雨夜中位數。

|組別|版本|雨夜起步，秒|每局賽道請求|每局中途棄用的傳輸量|
|---|---|---|---:|---|
|首次|[R38](../lab/shared/summary.json)|35.067、34.231|1|0|
|首次|[試版 d8abf655](../lab/shared/server.json)|41.284、40.859|2|23,412,736、23,199,744 bytes|
|覆測|[R38](lab/shared/summary.json)|33.556、33.558|1|0|
|覆測|[交付版 f3e70d88](lab/shared/server.json)|32.347、32.364|1|0|

首次試版搶先開了賽道連線，與引擎及主包爭頻寬，兩次都要中斷後重來。該試版沒有上線。交付版等必要檔案到齊才開始讀所選賽道。引擎可直接接管同一份回應。覆測三次共十二個回應全部完成，每次總傳輸約 61.40 MB。另一次[由首頁出發](lab/shared/b3/result.json)用了 31.713 秒，[加速到 46.5 km/h](lab/shared/b3/driving.png)。兩個直接開局組別都按舊、新、新、舊次序交替測試。覆測的時間只反映該次等候，主要驗收是避免重複傳輸。冷啟動等候仍然偏長。20 秒上限按單次分包請求計算，並非整個開局時限。限速服務沒有模擬行動網絡切換、丟包或漫遊。

## 尖東雨夜開局

每次開新瀏覽器，兩邊各兩次冷啟動，各組對調先後。起步時間由網頁導覽開始計至遊戲標記可駕駛，包含三秒倒數。內容包階段由引擎就緒計至掛載完成。每次都由測試程式向瀏覽器送出踏板或鍵盤事件，駕駛遊戲中的車輛加速和剎車。全組 [8 次原始數據和遊戲截圖](lab/pairs/)及[中位數](lab/summary.json)可重查。

|瀏覽器、輸入與畫布|R38 內容包|R39 內容包|R38 起步|R39 起步|起步時間變化|
|---|---:|---:|---:|---:|---:|
|Chromium 159 觸控踏板，1688 × 780|17.882 秒|1.146 秒|24.135 秒|7.657 秒|−68.27%|
|WebKit 27.2 鍵盤，2532 × 1170|1.754 秒|1.134 秒|8.420 秒|7.442 秒|−11.61%|

兩組的 CSS 視窗同為 844 × 390。車、天氣、輔助設定、繪圖比例 1 和 2× MSAA 在每組內相同。兩版均使用原有流動畫質，保留特效，關閉投影和輝光。Chromium 預熱中位數由 1.710 增至 1.926 秒，WebKit 由 2.378 降至 2.024 秒。主要收益來自處理分包。這些小樣本不適合推算整體用戶分佈。

|Chromium 舊版|Chromium 交付版|
|---|---|
|[![尖東 R38](lab/pairs/a1-chromium-16-link/driving.png)](lab/pairs/a1-chromium-16-link/result.json)|[![尖東 R39](lab/pairs/n1-chromium-16-link/driving.png)](lab/pairs/n1-chromium-16-link/result.json)|

圖片用於檢查兩版能走到同一地點和維持顯示設定。車速取樣附近的實際幀不同，不能用來宣稱材質、畫質或流暢度提升。

## 影像、控制和恢復

[28 秒錄影](film/C1.mp4)的上下兩局先後在 Chromium 錄下，按網頁導覽起點對齊。自動駕駛、紅色 GT、東京雨夜，沒有變速或加配樂。第 10 秒，舊版仍在交付賽道，新版已行駛。第 26 秒，上方顯示下載失敗，下方已離開起點。[舊版原片](film/before.webm) · [交付版原片](film/after.webm) · [上方實測](film/before.json) · [下方實測](film/after.json) · [影片格式](film/format.json)。影片每秒 25 格，不用作幀率量度。在另一個空白目錄由兩份原片重新產生標題、計算兩段起點並合併，兩個時間偏移均為 0.640 秒，重組的 MP4 與[交付影片雜湊](film/checksums.json)相同。

- 由 WebKit 點擊[東京](tests/home/tokyo.json)、[尖東](tests/home/harbour.json)、[荃錦](tests/home/twisk.json)及[澳門](tests/home/macau.json)，各線只下載一次選定的賽道包。四次均以原來的 GT 有效起步並加速超過 40 km/h。另查[直度](tests/home/menu-tall-menu.png)、[細橫屏](tests/home/menu-compact-menu.png)、[短屏英文](tests/home/menu-short-en-menu.png)按鍵邊界及點擊位置。
- [東京](tests/touch/tokyo.json)和[尖東](tests/touch/harbour.json)實際觸控暫停、更改輔助線、繼續、重開、確認保留、還原。[同一頁東京連續重開](tests/restart/results.json)連倒數為 3.050、3.067、3.061 秒，三次都能重新加速。[R38 對照](../reference/tokyo/results.json)的重開同樣正常，早前黑屏沒有重現，原因仍未能驗證。
- 改選分兩種情況。[下載前改選](tests/inflight/swap.json)只發東京和城市包請求。[開始傳送後改選](tests/late/swap.json)刻意延遲 WebAssembly 並模擬下載進度到達上限，讓測試有時間按第二次。傳送中改選後，本機伺服器在 35 ms 後觀察到舊回應關閉。放行後在東京開至 43.88 km/h。這是故障注入，時間只用於檢查取消，不能代表真實網絡延遲。
- [途中返回選單](tests/inflight/stop.json)和[城市包先失敗](tests/inflight/city.json)都關閉原連線。[沒有回應時](tests/inflight/deadline.json)在 20.008 秒關閉，按重試後行至 44.4 km/h。[503](tests/recovery/retry.json)及[截斷檔案](tests/recovery/truncated.json)均先拒絕，再經玩家重試行駛，[取消](tests/recovery/cancel.json)沒有額外請求。
- [乾淨匯出及回歸檢查](tests/native/summary.json)包含 458 項原生檢查、10 個套件測試及 Web 載入器檢查。首次建立字型快取後重做完整匯入，正式檢查為零解析錯誤。這些檢查與上述實際駕駛分開。

## 尖東全圈駕駛

A 為 R38，B 為交付版。表中「至起步」取第一個 RUNNING 取樣，稍遲於遊戲的起步標記。先後次序在兩組內對調。自動駕駛不寫入排名。每次從 GO 到 FINISHED 逐幀記錄，場景建立和預熱時間分開計。負載為整台測試機一秒取樣的 CPU 忙碌百分比，無法分辨遊戲 CPU 或 GPU 佔用率。

[原始圈速和幀距](road/laps.json) · [開局階段](road/startup.json) · [首十秒和著色器檢查](road/start.json)

|瀏覽器及次序|版別|至起步 s|全圈 s|平均 FPS|最慢 1% FPS|P95 ms|P99 ms|最長 ms|>50 ms 幀數|主機忙碌 %|畫質維持|門檻|
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
|WebKit 晴天 1|[A1](road/webkit/a1/harbour.json)|7.361|110.599|60.0|43.17|21|22|25|0|24.5|是|PASS|
|WebKit 晴天 2|[B1](road/webkit/b1/harbour.json)|7.902|110.597|60.0|44.73|20|22|27|0|99.25|是|PASS|
|WebKit 晴天 3|[B2](road/webkit/b2/harbour.json)|6.728|110.597|60.0|43.62|21|22|27|0|24.43|是|PASS|
|WebKit 晴天 4|[A2](road/webkit/a2/harbour.json)|7.213|110.597|59.99|43.93|21|22|37|0|26.63|是|PASS|
|Chromium 雨夜 1|[B1](road/chromium/b1/harbourWet.json)|8.119|110.712|60.0|49.78|18.6|19.5|21.8|0|52.04|是|PASS|
|Chromium 雨夜 2|[A1](road/chromium/a1/harbourWet.json)|23.767|110.699|60.0|49.44|18.4|19.4|29.8|0|25.59|是|PASS|
|Chromium 雨夜 3|[A2](road/chromium/a2/harbourWet.json)|24.701|110.706|60.0|49.53|18.6|19.7|24.2|0|62.37|是|PASS|
|Chromium 雨夜 4|[B2](road/chromium/b2/harbourWet.json)|8.326|110.699|60.0|48.13|18.9|20|31.6|0|99.74|是|PASS|

候選版共 4 圈， 4 圈維持畫質並達到預設幀距要求。全圈平均至少 57 FPS，最慢 1% 至少 40 FPS，P95 不高於 21 ms，P99 不高於 25 ms。
行駛期間記錄到的著色器連結次數為 0 。以上只量到瀏覽器繪圖請求間隔，不能推算實體手機的螢幕輸出、觸控延時或發熱。

WebKit 晴天的兩局起步由 7.361、7.213 秒變成 7.902、6.728 秒。第一局交付版行駛期間整機平均忙碌 99.25%，第二局 24.43%，故保留全部結果。這組晴天數據未能確認穩定加快。Chromium 雨夜則由 23.767、24.701 秒變成 8.119、8.326 秒。各瀏覽器在組內比較，不跨解像度及天氣作高低排名。

## 覆核範圍

Sol 獨立檢查載入時機、取消及超時保護，另一位獨立審核員核對本機開局報告、首都高重複傳送、錄影、澳門與東京的行車讀數，沒有發現上述範圍的阻擋項。按建議補測下載開始後改選，並保存交付版原片。傳輸次序由瀏覽器請求時間重新核對。整圈、故障注入、影片重組及網上版的實際執行屬 SELF-REVIEW。[重算步驟](../recipe/README.md)與[驗收門檻](../../../../../docs/specs/evolution/LAUNCH.md)已分開記錄。

## GitHub Pages 公開版

[建置與部署](https://github.com/penny323mo/touge-run/actions/runs/53139742774)成功。發布所用 [main 與 gh-pages](pages/remote-refs.txt) 分別為 `624bb7a8` 及 `3dcf5455`，對應遊戲 [f3e70d88](pages/manifest.json)。原有分頁在切換前已載入舊版，切換後用舊包開澳門，達 [44.05 km/h](pages/handoff/moving-phone.png)，[無載入錯誤](pages/handoff/handoff.json)。

[原始首輪](pages/first-attempt/http.json)有一個舊版 TRK-07L 回應接收中斷，curl 回傳 56。[重取](pages/first-attempt/retry.txt)得 HTTP 200，內容一致。再由頭取得公開站所有檔案，[514 項全數符合 SHA-256](pages/http.json)。未觀察到持續缺檔，無法單憑一次成功重試確定中斷原因。

[尖東 GT 雨夜直入](pages/launch.json)，從導覽到 GO，秒。每次使用獨立瀏覽器環境，沒有攔截檔案。

|引擎及操作|上輪一次|今輪第一次|今輪第二次|
|---|---:|---:|---:|
|Chromium 觸控|23.076|13.575|13.173|
|WebKit 鍵盤|17.327|13.496|15.390|

網絡、邊緣節點同時間唔受控，以上只記個別觀察。四次均有加速到 47 km/h 以上及煞至 4 km/h 以下。另一次[由公開網址直接進入](pages/harbour/result.json)見相同版本。[澳門](pages/routes/l1-chromium-15-link/driving.png)同[東京](pages/routes/l1-chromium-18-link/driving.png)亦通過起步、行車及煞停。

[主頁選賽道](pages/home)四條均達 40 km/h 以上。東京連續重開三次，由觸控至 RUNNING 為 [3.033、3.064、3.065 秒](pages/restart/results.json)，包括倒數。[觸控](pages/touch)四條均成功暫停、更改輔助線、繼續、重開、驗證新局及復原。全程只用測試儲存區。公開站檢查為 SELF-REVIEW，唔涵蓋實體 iPhone、長時間熱負荷或其他網絡。
