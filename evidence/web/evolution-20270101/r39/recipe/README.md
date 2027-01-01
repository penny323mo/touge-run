# R39 重測

這些程式只接受本機或本專案指定站點。沿用 repo 的外置磁碟規則，先設定 TMPDIR、Playwright 設定檔位置和 WK。WK 指向已安裝的 WebKit 啟動程式。請使用全新的輸出資料夾，別在已發佈的證據上重寫。測試使用 Node、Playwright、Python 3、Godot 4.7.2、FFmpeg。錄影需要 Playwright 自帶的錄影程式，沒有聲軌。

## 對照網站

將舊版 Pages 提交 `4cc65eb1` 匯出至外置暫存的 `old/touge-run/`。新版也用成功發佈的 Pages 提交，或在乾淨檢出執行 `bash tools/build_web.sh release` 和 `python3 -B tools/package_update.py`，在 `new/touge-run/` 組合同一舊版與新遊戲。重建時輸出檔名與建置時間會不同。分別啟動 `python3 -B recipe/serve.py <site> <port> <compression-folder> 12288`，兩邊都使用 `/touge-run/` 子路徑。服務只在 loopback 聆聽。壓縮資料夾必須在 TMPDIR 內。保留原本資料及 HTTP gzip，僅為診斷版提供靜態 shell 覆寫功能。

- 在 repo 根目錄執行 `python3 -B <recipe>/base.py <old> <new> <out.json>`，核對兩版主包目錄、引擎、獨立分包和清單。
- 逐次獨立執行 `node recipe/trace.cjs <site-url/> <game-commit> <output-folder> chromium 16 link pedals`。每次先按實際載入標記進入 RUNNING，再以瀏覽器傳送的踏板事件加速和剎車。WebKit 把 chromium 改成 webkit，鍵盤取代踏板。計時時不要錄影、覆寫遊戲的請求或一起執行其他圖形測試。以舊新新舊與新舊舊新兩個次序對調，各組中位數只描述該機實際場次。檔名 a 代表 R38，n 代表候選版，l 是完成發佈的網上版本。
- `STOP_AT_PACKS=1` 用於重現 R38 的澳門和東京失敗，等待內容包標記或 30 秒後拍攝前景。到達時間上限時由圖片覆核，無內容包標記亦會留下樣本。只有 `READ_SIZES=1` 會加上讀取端診斷，合用時等候上限 36 秒。診斷場次與計時場次分開。荃錦左彎用 Chromium 和 `TURN_PX=21`。不傳此環境變數就是直行控制組。
- `node recipe/film.cjs <old-url/> <new-url/> <raw>` 分別在 Chromium 真實錄影。兩個網址都必須在 loopback。接着 `bash recipe/stack.sh <raw> <target.mp4>` 按兩段錄影的綠色引導畫面對位，截去導引並加上上下標題，保留每段的實際速度。錄影採樣 25 fps，和遊戲本身幀率分開。
- `node tests/web/pack_inflight.cjs <site-url/> <output>` 只接本機 HTTP。測試伺服器觀察對端實際關閉，四個情境是下載中返回、共用包失敗、改選和 20 秒沒有回應。新版本快速改選在發出舊請求之前完成。另跑 node recipe/swap.cjs <site-url/> <output>，暫時扣起 WebAssembly 及觸發下載進度事件，讓改選發生在澳門賽道已開始傳送之後。待本機 HTTP 連線關閉，再放行引擎，核對東京起步。這一項只測競態，不作計時依據。另跑 `course_recovery.cjs` 測試 503、截短和錯誤後取消，`special_launch.cjs` 驗證四個入口及畫面邊界。WebKit 觸控沿用 [R32](../../../evolution-20261231/r32/recipe/touch.cjs)。連續重開沿用 [R38](../../../evolution-20261231/r38/recipe/restart.cjs)，在本機測試時只替換 URL 常數。
- 首次運行 [R35 全圈程式](../../../evolution-20261231/r35/recipe/web_lap.sh) 前，設定 REPLAY_CAR 為 gt。晴天用 LAP_DEVICE=webkit、場景 harbour，雨夜用 LAP_DEVICE=chromium、場景 harbourWet。以 `bash <web_lap.sh> <site-url/> <out> <scene>` 逐圈收集，從紅燈後的 GO 取樣至真正衝線。跑圈用自動駕駛，記錄的 valid 必須為 false。畫面更新間隔是瀏覽器的 requestAnimationFrame，無法測量面板掃描或手指到畫面延時。

## 覆核已保存的結果

請在 R39 證據目錄下執行以下四項。省略 --release 可重查被淘汰的首個試版。只有最後版本使用 --online，它會額外檢查已保存的公開站實測資料，不會重新連線。發布前覆核請省略首兩行的 --online。

    python3 -B recipe/launch.py --release --online
    python3 -B recipe/review.py --release --online
    python3 -B recipe/shared.py --release
    python3 -B recipe/race.py --release

race.py 從每圈原檔重算瀏覽器幀距、畫質、預熱、著色器、路線及完賽結果，並用 ffprobe 核對成片格式、原局記錄和版本。原始事件和原圖均保留，成片內容和實體裝置表現另行驗收。

[交付版上下兩局的原始錄影](../second/film/)連同兩條標題、裁切時間及雜湊保存。對齊檢查可在專案指定的外置批次建立空白資料夾，只複製 before.webm 和 after.webm 至該處，再用上述 stack.sh 產出新檔及比較兩個 .off 檔。舊試版只保留成片、遙測及定格。

## 共用傳輸測試

用同一個伺服器，設定 SHARED_GZIP=1、數值 2720。WebAssembly、主包、賽道及共用包共用 2,720 KiB/s 上限，16 KiB 一次排隊。伺服器另記錄每次回應的開始、最後送出時間和位元組數。瀏覽器按原本的內容驗證決定能否比賽，不會由測試器代按重試。以 `node recipe/bandwidth.cjs <site-url/> <out> 18 direct` 比較冷啟動，也可把 direct 改成 button 直接在首頁按東京。這個測試是受控的傳輸上限，不包含行動網絡的丟包、漫遊和無線電延時。
