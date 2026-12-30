# R21　葡京彎
[規格](SPEC.md) · [同機位對照](街景對照.html) · [實際試車合輯](drive.mp4)

R20 906c7bf0 基線。舊版追車鏡頭 1,665 米位置，150 米牌原本夾喺天橋同左邊鐵網後面。1,750 米綠色看台無人，1,810 米至彎心缺少接近實地嘅內外彎分別。

- 參照[葡京彎內側及看台視角](https://upload.wikimedia.org/wikipedia/commons/0/0d/Curva_do_Hotel_Lisboa.JPG)及[彎外實景](https://commons.wikimedia.org/wiki/File:Macau_Grand_Prix_-_entry_into_the_Lisboa_corner,_Guia_Circuit.jpg)。相片只供參考。採用紅白交替路肩、內彎黃線及紅白斜紋外牆。位置跟遊戲護欄兩端插值，無更改碰撞或輪胎摩擦。
- 看台用現有座位高度及方向配置簡化靜態觀眾。密度、斜紋長度及顏色為估算。標牌放大屬手機可讀性調整，無宣稱符合現場尺寸。
- 按賽道曲率計算入彎點。正向 150、100、50 米。反向只有約 134 米緩彎及直路，保留 100、50 米，避免 150 米標記錯放到上一個彎。距離係到遊戲判定嘅入彎點，唔係建議必須踏煞車嘅位置。

## 驗收結果　PARTIAL PASS

R21 5fb86770，SELF-REVIEW。正反向 GT 同 tofu 四圈有效，無撞車或重置。272 單元、17 場景、選單、拉力及賽事流程通過。WebKit 手機模擬由選單開車、暫停及重開成功。31 個內容包未改，主包增加 3,104 bytes。

同一部 Mac WebKit 模擬 iPhone 13，2532×1170 日間 GT 各跑一圈。見 [完整數據](test/perf.log)。

|版本|平均 FPS|1% low FPS|P95 / P99 ms|最長 ms|>50 ms|
|---|---:|---:|---:|---:|---:|
|R20|60|44.70|20 / 22|29|0|
|R21|60|47.49|19 / 20|23|0|

符合本機預算。單次結果無法證明提速。真機表現、主觀評分變化及街景測量精度 UNVERIFIED。抽查未發現回歸。正式站發布前後均為 HTTP 402，Vercel 拒絕團隊部署，見 [回應](test/deploy.log)。待解除限制後發布並驗證正式版本。

## R21 GitHub Pages　PASS · 2026-12-30

[開始遊戲](https://penny323mo.github.io/touge-run/?lang=zh) · [線上行車實拍](pages-final/moving-phone.png) · [測試紀錄](pages-final/launcher.json) · [版本檔](pages-final/manifest.json)

按 Owner 最新指示改用 GitHub Pages。上面嘅 Vercel 402 係先前發布記錄。程式 3711bc1，Pages 1e363d8，[建站結果](https://github.com/penny323mo/touge-run/actions/runs/52519390891)成功。版本 171962f4。GitHub 壓縮內容包，Godot 讀取瀏覽器已解壓嘅資料時再解壓失敗。第一輪修補無識別指定 :443 嘅網址，實測仍然未能落場。改為先標準化網址，依家只處理同站同目錄已壓縮嘅 PCK。

129 個公開檔案以解壓後 SHA-256 逐一核對，零差異。全新 WebKit 手機模擬由首頁揀澳門，無注入腳本，確認 city 同 course_trk15 載入、倒數、暫停、輔助線開轉關、加速至 50.23 km/h、重開保留輔助線設定。另以 shots.cjs 觀察 WebGL，核對 [1750 米](pages-final/second-phone.png)、[1810 米](pages-final/turn-phone.png)、[雨夜](pages-final/rain-phone.png) 嘅位置、車速、畫質、時間版本及畫布同本機 R21 一致。無實體 iPhone 驗收。可用 python3 recipe/readback.py 重查紀錄。
