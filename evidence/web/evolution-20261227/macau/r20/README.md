# R20　澳門站起終點
R19 af47b1a9 為改動前基線。SELF-REVIEW。沿用賽道線位、護欄、碰撞及車輛，集中處理水塘看台之後至起點直路。 [規格](SPEC.md) · [同機位前後](街景對照.html) · [試車片](drive.mp4)

## 對照來源
- [FIA 直路相片](https://www.fia.com/news/slater-storms-fia-fr-world-cup-qualification-race-victory)　看台黃色簷帶、支架同維修站兩層立面。R19 水塘觀眾席去到有蓋看台變成空排，起步時尤其明顯。新觀眾按區段分批顯示，近景仍然係簡化靜態模型。
- [澳門賽會維修區照片](https://www.macau.grandprix.gov.mo/zh-hans/promotion/68th_macau_grand_prix_photography_competition)　車庫門、平台及窗框以原創幾何重組。
- [力報相片](https://www.exmoo.com/article/227872.html)　水塘看台近主看台嘅黃底歡迎天橋。只參考構圖，無植入相片或贊助商圖樣。
- 起步燈以遊戲倒數為準。以正、反向各自嘅起步線為基準放置，實際賽事燈位、燈數、亮燈時間及座位數並未測繪。

## 驗收
- 起步燈第一版被倒數 HUD 遮擋。最終用沿行駛方向 76 米位置，正反各自放置。只喺開始、重開同倒數事件更新顯示數量。頭版無圖形環境直接讀取 MultiMesh 每盞燈世界座標測試失敗，改為用燈架節點放置，驗證節點同路徑定位，另外檢視 WebKit 真實畫面。 [3 秒](local/light3-phone.png) · [2 秒](local/light2-phone.png) · [1 秒](local/light1-phone.png) · [起步](local/go-phone.png)
- 閉合路線首尾高差為零，現改用遊戲路面最大值減最小值。澳門站簡報顯示 [30 米](local/briefing-phone.png)，屬遊戲數據，並非實地量度。其他賽道保持原有算法。
- [隔離試車](test/run_guia.log) GT 及 tofu 正反向四次有效完賽，零撞欄、零重置。倒數逐段驗證 2、4、6、0 盞紅燈。重開復位，暫停 65 個處理幀後燈號及時間保持。單元 272、場景 17、選單、比賽流程及拉力各一項通過。WebKit 390 CSS px 查看對照頁，28 張圖全部載入。
- [封裝](test/pack.log) R19 → 906c7bf0。原有 31 個內容包及 WASM 相同。主包增加 5,632 bytes，只更新三個編譯腳本及構建記錄。隔離構建副本從 6cbd5a0 加入 R19 資源及本輪變更，顯示 dirty。以發行雜湊對應實際發布檔案。

## 全圈比較

[量度](test/perf.log) · [R19](orig/macau.json) · [R20](new/macau.json)。WebKit 模擬 iPhone 13，2532×1170，晴天 GT，倍率 1，自動駕駛，由起步到完賽量度瀏覽器 rAF 間距，期間不錄影。此前另行錄製三段 9 秒無聲遊戲片段。第一次錄影因起點太近終點未錄滿時間，已從水塘彎前重新錄製。

| 版本 | 平均 FPS | 最慢 1% FPS | 平均 / P95 / P99 / 最長幀距 ms | >50 ms |
|---|---:|---:|---|---:|
| af47b1a9 | 59.97 | 44.4 | 16.67 / 19 / 21 / 44 | 0 |
| 906c7bf0 | 59.99 | 48.13 | 16.67 / 18 / 19 / 47 | 0 |

兩版各一次，最長幀距增加 3 ms。數據不足以推斷全面提速。實體 iPhone、發熱、主觀評分及全線實測均 UNVERIFIED。

## 正式站驗證
[版本](test/alias.log) · [公開下載逐檔核對](live.json) · [首頁起步](public/launcher.json) · [機位](test/public.log) · [最後一秒](public/light1-phone.png)。129 項雜湊一致，伺服器設定不公開，一條舊影片只核長度。正式入口切換輔助線，加速至 44.05 km/h，重開進度 0。起點、終點前、夜雨機位版本及位置相符。R20 指定驗收 PASS。全線 1:1 及真機未驗證。
