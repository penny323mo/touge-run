# R39　澳門、香港與東京開局

**[最新交付版 f3e70d88 及驗收紀錄](second/README.md) · [下載交付版首都高對照片段](second/film/C1.mp4)**

舊版在 Chromium 收齊檔案後仍會超時。以下保留基線、失敗樣本和第一輪試版 d8abf655 的診斷。首版改善了檔案交付，但在[共用頻寬測試](lab/shared/summary.json)會重複下載東京，故沒有發布。交付版等引擎檔案到齊後再開賽道連線。[修正後三次均只下載一次](second/lab/shared/summary.json)。

## 第一輪本機試版 d8abf655

[下載第一輪試版實錄](film/C1.mp4) · [直接開雨夜首都高](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-18&car=gt&time=night&weather=rain) · [尖東雨夜](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-16&car=gt&time=night&weather=rain) · [澳門](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-15&car=gt&time=day&weather=clear)

本節的片段上面是 R38，下面是第一輪試版。兩個版本都由開頁開始播。約第 10 秒，下面已進入倒數。第 26 秒，上面已顯示下載失敗，下面已經離開起點行駛。錄影用相同的雨夜、車輛和自動駕駛，在本機先後錄製，再按網頁導覽起點對齊。上下標題在遊戲畫面以外。沒有變速、合成遊戲畫面或加入音樂。[第一輪兩局的測試數據及定格截圖](film/)和[錄影程式](recipe/film.cjs)供重查。正式計時關閉錄影，另用油門和剎車驗收。

|同樣由冷啟動進入雨夜，用戶端可見的結果|R38 舊版|R39 候選版|
|---|---|---|
|東京首都高 C1|[30 秒時仍顯示失敗](lab/old/a1-chromium-18-link/phase.png)|[起步後行車](lab/courses/n1-chromium-18-link/driving.png) · [剎停](lab/courses/n1-chromium-18-link/braked.png)|
|澳門東望洋|[30 秒時仍顯示失敗](lab/old/a1-chromium-15-link/phase.png)|[起步後行車](lab/courses/n1-chromium-15-link/driving.png) · [剎停](lab/courses/n1-chromium-15-link/braked.png)|
|尖東海旁|[起步後](lab/pairs/a1-chromium-16-link/driving.png) · [剎車](lab/pairs/a1-chromium-16-link/braked.png)|[起步後](lab/pairs/n1-chromium-16-link/driving.png) · [剎車](lab/pairs/n1-chromium-16-link/braked.png)|

## 故障及驗收邊界

[改動前定下的要求](../../../../docs/specs/evolution/LAUNCH.md)沿用原本的 20 秒、檔頭、解壓後長度、64 MiB、掛載、取消及儲存規則。起點是公開的 R38 遊戲 `2eae8149`，來源分支基線 `27a52e11`，Pages 基線 `4cc65eb1`。R39 首個完整候選遊戲是 `d8abf655`。

- [公開版初測](reference/harbour/result.json)和[重測](reference/direct/chromium/result.json)在尖東分別等了 22.734 和 23.076 秒。第二次，瀏覽器在 9.139 秒收齊賽道，遊戲在 17.454 秒才完成掛載。另一次 [WebKit](reference/direct/webkit/result.json) 收齊至掛載只相隔 80 毫秒。公開站網絡和主機負載會變，這些數字只描述當次經歷。
- [舊版本機重現](lab/old/)沒有換掉瀏覽器的讀取程式。澳門的完整檔案在 6.947 和 7.180 秒到齊，東京是 7.118 和 7.361 秒。四次均有 HTTP 200，四次都顯示下載失敗。這是有指定傳輸條件的 Chromium 重現，不能推論所有玩家都會撞到。
- [獨立診斷](lab/sample/)才記錄遊戲讀取端。公開尖東 15,441,184 bytes 在 Chromium 要讀 533 塊，WebKit 只要 15 塊。舊版引擎逐次處理非同步讀取，很多細塊會將等候拖長至超時。[其餘三線](lab/survey39/)確認荃錦 693 塊，東京和澳門在遊戲停止前分別讀到 22,050,705 和 21,809,068 bytes。
- [只改讀取方式](lab/read39/)後，與[同一份舊檔案](lab/prep39/)比較，本機 Chromium 尖東由 833 塊變成 39 塊。WebKit 原本每塊較大，因此保留大塊直接交付。每次只向前讀一批，細塊使用最多 512 KiB 的工作區。80 毫秒是收到新資料時的檢查點，傳輸停頓時由取消和逾時處理。
- 一般的預載提示在 WebKit [重複下載了完整賽道](lab/preload/exception.json)，已淘汰。[同版逐步比較](lab/handover39/)中，WebKit 的內容包等候中位數由 1.779 秒降到 1.122 秒，Chromium 由 1.650 秒降到 1.186 秒。兩者各跑兩次一組，只改已選路線的下載時機。這些診斷試版沿用舊遊戲識別碼，並非已發布的獨立版本。

## 同機對照

兩邊用相同格式的 Pages 匯出，冷啟動為全新瀏覽器程序和設定檔，未清作業系統及顯示驅動快取。伺服器按原檔 gzip，額外分包以每連線 12 MiB/s、16 KiB 一批傳送。模擬手機可視區 844 × 390，Chromium 159 用 1688 × 780 畫布及觸控，WebKit 27.2 用 2532 × 1170 及鍵盤踏板。主指標由開頁至遊戲進入 RUNNING，包括預熱和三秒倒數。內容包等候由引擎就緒至完成掛載，部分傳輸可與啟動同時進行。

|紅色 GT 尖東雨夜，秒|舊版兩次|候選版兩次|中位數變化|
|---|---|---|---|
|Chromium 開頁至起步|24.074、24.148|7.334、7.758|24.111 → 7.546，縮短 68.7%|
|Chromium 內容包等候|17.829、17.829|1.162、1.223|縮短 93.3%|
|WebKit 開頁至起步|7.973、8.222|7.445、6.960|8.098 → 7.203，縮短 11.1%|
|WebKit 內容包等候|1.763、1.758|1.104、1.093|縮短 37.6%|

[八次輸入和時間記錄](lab/pairs/)依 Chromium 舊新新舊、WebKit 新舊舊新排序。全數能夠加速、剎車、維持有效狀態和零碰撞。[數據摘要](lab/summary.json)保留預熱時間和各次測量，樣本不足以估算所有裝置的改善。Chromium 的預熱中位數由 1.800 秒到 1.819 秒。

[澳門及東京](lab/courses/)用同樣的伺服器覆測。兩次澳門分別用 11.007 和 8.511 秒起步，兩次東京用 11.276 和 7.974 秒。四次均有有效駕駛及剎車記錄。荃錦起步是左彎。[舊版](lab/twisk/a0/)和[候選版](lab/twisk/b0/)不轉向直行至 45 km/h 再剎車都撞欄一次，保留這兩次失敗。[舊版](lab/twisk/a1/)和[候選版](lab/twisk/b1/)同樣用雙指向左推 21 像素配合油門和剎車，均零碰撞。

## 回歸及獨立審核

- [原生 458 個案例](tests/native/summary.json)包括 308 個單元、17 個場景、50 個賽道與其他車款案例、24 個護欄及 48 個出彎情境。首次匯入出現已知字體建立次序訊息，按原測試流程再次匯入，檢查為零錯誤。第一次隔離副本沒有帶入香港資料清單，補齊 repo 原有文件後 10 個打包測試都通過。
- [前後匯出逐檔比較](lab/base.json)涵蓋全部 42 個分包與大小清單，內容雜湊一致。WebAssembly 相同，主包由 25,720,568 增至 25,720,648 bytes。兩邊各有 414 項，9 項位元內容不同，含生成快取、重新匯入的場景、版本資料和載入腳本。沒有新增主包素材。首個候選版本僅有上述五個壓縮包改變讀取粒度。
- [下載中取消及改選](tests/inflight/)以真實本機 HTTP 連線觀察關閉。改選、下載途中按選單、共用包先失敗分別在請求開始後 37、921 和 769 毫秒斷線。測試故意不送標頭，20.009 秒時確認連線關閉。重試後車速達 44.4 km/h。初版自動測試點錯了單一按鈕的位置，改用遊戲截圖中按鈕中心後重跑。這組經過本機錯誤注入，不屬公開站結果。
- [503、截斷與返回選單](tests/recovery/) · [四個首頁入口](tests/home/) · [暫停與輔助線](tests/touch/) · [連續三次重開](tests/restart/)。東京重開至可駕駛用 3.266、3.027、3.026 秒，六張真實截圖都有畫面。之前偶發黑屏未重現，根因仍未查明。
- **Standards**　獨立 Sol 靜態審核為 Approved with minor notes。沒有發現架構阻塞。新增測試直接讀取選單的四條路線對照表，防止兩處對照不同步，取消了傳輸層對首頁大小表的依賴。
- **Spec**　另一位 Sol 初審要求修正分包範圍、20 秒上限與一般 Request 取用。修改後的靜態二審為 Approved with minor notes。最後補上空白 RequestInit 的測試和修正。版本查詢字串、執行結果和證據由主執行者覆核。

## 尖東全圈駕駛

A 為 R38，B 為首個候選版。此表「至起步」取首個 RUNNING 狀態取樣，較遊戲內部起步標記遲約一至兩成秒。先後次序在兩組內對調。自動駕駛不寫入排名。每次從 GO 到 FINISHED 逐幀記錄，場景建立和預熱時間分開計。負載為整台測試機一秒取樣的 CPU 忙碌百分比，無法分辨遊戲 CPU 或 GPU 佔用率。

[原始圈速和幀距](road/laps.json) · [開局階段](road/startup.json) · [首十秒和著色器檢查](road/start.json)

|瀏覽器及次序|版別|至起步 s|全圈 s|平均 FPS|最慢 1% FPS|P95 ms|P99 ms|最長 ms|>50 ms 幀數|主機忙碌 %|畫質維持|門檻|
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
|WebKit 晴天 1|[A1](road/webkit/a1/harbour.json)|8.798|110.589|60.0|43.68|21|22|27|0|71.53|是|PASS|
|WebKit 晴天 2|[B1](road/webkit/b1/harbour.json)|6.985|110.596|60.0|43.39|21|22|24|0|39.35|是|PASS|
|WebKit 晴天 3|[B2](road/webkit/b2/harbour.json)|6.902|110.596|60.0|43.09|21|22|29|0|26.85|是|PASS|
|WebKit 晴天 4|[A2](road/webkit/a2/harbour.json)|7.274|110.597|60.0|43.37|21|22|25|0|32.43|是|PASS|
|Chromium 雨夜 1|[B1](road/chromium/b1/harbourWet.json)|8.028|110.712|60.0|50.47|18.4|19.3|22.1|0|99.68|是|PASS|
|Chromium 雨夜 2|[A1](road/chromium/a1/harbourWet.json)|24.89|110.683|60.0|48.69|18.8|19.9|22.8|0|46.66|是|PASS|
|Chromium 雨夜 3|[A2](road/chromium/a2/harbourWet.json)|24.958|110.683|60.0|48.51|18.9|19.9|27.3|0|28.73|是|PASS|
|Chromium 雨夜 4|[B2](road/chromium/b2/harbourWet.json)|7.875|110.696|60.0|48.62|18.7|19.8|24|0|29.27|是|PASS|

候選版共 4 圈，4 圈維持畫質並達到預設幀距要求。全圈平均至少 57 FPS，最慢 1% 至少 40 FPS，P95 不高於 21 ms，P99 不高於 25 ms。
行駛期間記錄到的著色器連結次數為 0。以上只量到瀏覽器繪圖請求間隔，不能推算實體手機的螢幕輸出、觸控延時或發熱。
