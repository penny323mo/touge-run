# 東望洋髮夾彎｜落差與輪胎接地

**R31.1 · 遊戲 `e383d18` · 對照 `c78f6f84`**　[原來的闊度修正與實景依據](../melco/README.md) · [今輪規格](SPEC.md) · [下載慢鏡對照](compare/Melco-GT.mp4)

同一架紅 GT 由起點正跑。留意左方的後輪、車底和黃線的距離。影片上半是改動前，下半是改動後。車經過 4,591 米，原本後輪突然升起再落地。改完車身順着路面過彎。

| 改動前 | 改動後 |
|---|---|
| [![原版車尾升起](before/contact.png)](before/contact.png) | [![修正後車架貼近路面](after/contact.png)](after/contact.png) |
| [29.23 km/h，離路 257.7 mm](before/contact.json) | [29.28 km/h，離路 7.5 mm](after/contact.json) |

[實機拍攝](recipe/chassis.gd)由同一格起步，60 Hz 物理、轉向及煞車 5、去除 HUD、固定路邊機位、47° 視角。兩段各錄 113 幅，前 62 幅以五分一速度[同步播放](recipe/pair.sh)，在同一幀停一秒，不含聲音。渲染回讀取上一幅畫面，故存檔 0026 對應遙測 0025。遙測量車架原點到正下方路面，並非輪胎胎壁空隙。影片用於觀察動作，不能用於量度幀率。

## 問題在彎的內緣

入彎斷面維持 10.62 米，離彎 9.28 米，最窄 7 米，中央分隔 1.48 米。這些是參照賽日影像得出的遊戲尺寸，沒有現場測量的精度。轉得最急的位置，中線前進約 2 米，內緣只前進 13 至 15 厘米。兩邊沿用相同升幅，令一小片內側路面達 25.2°。修正橫坡、同步路面和鋼欄高程後，實測最陡 6.71°。保留中線高度、彎形、兩側欄位和車輛動力。

- [正逆向幾何檢查](test/geometry.log)共 1,088 條橫向及 336 條垂直射線。鋼欄水平接觸偏差最多 0.14 mm，地面畫面與碰撞面垂直誤差最多 0.046 mm。這是模型內部一致性。
- [關閉兩項輔助實跑](test/drive_melco.log)，整車正向越過舊欄位置行駛 9.47 米，逆向 5.67 米。兩向在舊欄以外仍有 31.29、31.24 km/h。高度單格差 28.82、46.59 mm。沒有撞牆、離地或重置。
- [兩部舊車同設定逐格核對](test/compared.json)用[實際遊戲及控制器](recipe/ground.gd)按晴天正逆跑。測量 4,500 至 4,630 米，將其他位置分開計算。共八圈均有效，沒有撞牆、離地或重設。彎外最高單格差亦由 197.2 減至 37.7 mm。最大圈時差 0.20 秒，低於 0.10%。

| 車與方向 | 單格最大高度差，mm | 原圈時，秒 | 更新後，秒 |
|---|---:|---:|---:|
| GT 正向 | 232.3 → 25.4 | 208.483 | 208.683 |
| GT 逆向 | 325.8 → 40.1 | 208.283 | 208.266 |
| tofu 正向 | 214.2 → 39.8 | 211.533 | 211.550 |
| tofu 逆向 | 372.7 → 38.6 | 211.100 | 211.133 |

## 為何還要改車架接地

[另一組壓力試驗](test/prototypes.json)使用[另一個車手設定](recipe/prototype_driver.gd)，在隔離車庫放入八部原型車，連現有八架共 16 架。正向日晴，逆向夜雨。此試驗用於找出舊問題及驗證接地極限，原型車並未加入今次發布。原版 Grand Prix 正向離地 23 個物理步。單改路面，限制內緣偏移 115 mm 或 220 mm，四款測試車最差單格差仍分別有 189.2、84.1 mm。只改車架取向，舊兩車四圈可通過高度門檻，但無法消除 25.2° 的碎斜面。

保留較小的路面修正，另在澳門全圈接地法線與車身方向差異大於 1.5° 時才用四個輪位估算車底平面。失去合適樣本便沿用碰撞法線。這也處理了 4,023 米附近的跳動。合併後 16 架共 32 圈有效，撞牆、離地和重置全為零。彎內最大間隙 79.5 mm，全圈單格差上限 57.6 mm。全圈最大間隙 91.9 mm 位於彎外，90 mm 規格只適用髮夾彎。

[賽事與夜間回歸](test/run_guia.log) · [原生完整測試](test/regressions.txt) · [兩向領跑車重錄](test/ghosts.log) · [乾淨匯出](test/build.json) · [賽道包及領跑車核對](test/packs.json)

獨立覆核接受修正範圍，要求補驗彎外和舊欄外路線。兩項已補，數字見上。保留使用者紀錄與鬼車，更新的是內置參考圈。排位和真人駕駛感受待玩家實測。

## 完整網頁圈

Mac WebKit 27.2，844 × 390 視窗、2532 × 1170 畫布、渲染比例 1.0、4× MSAA。使用 Pages 目錄的本機伺服器及原版網頁，[記錄](recipe/drive.sh)由出發至完賽的瀏覽器動畫幀間隔。慢 1% 按最慢百分之一畫格的平均間隔換算。這項測試涵蓋完整比賽，並非實際螢幕掃描、觸控延遲或 iPhone 熱測。

| 版本與場景 | 平均 FPS | 慢 1% FPS | P95 ms | P99 ms | 最長 ms | >50 ms | 途中連結 shader |
|---|---:|---:|---:|---:|---:|---:|---:|
| [R31 日晴](../r31/pace/final/macau/summary.json) | 59.96 | 44.13 | 19 | 21 | 178 | 1 | 0 |
| [R31 日晴覆測](../r31/pace/repeat/macau/summary.json) | 60.0 | 46.58 | 19 | 21 | 34 | 0 | 0 |
| [R31.1 日晴](pace/final/macau/summary.json) | 59.95 | 42.37 | 20 | 21 | 105 | 4 | 0 |
| [R31.1 日晴覆測](pace/repeat/macau/summary.json) | 59.98 | 43.69 | 20 | 22 | 89 | 1 | 0 |
| [R31 夜雨](../r31/pace/repeat/guiaWet/summary.json) | 59.98 | 46.04 | 19 | 20 | 85 | 1 | 0 |
| [R31.1 夜雨](pace/final/guiaWet/summary.json) | 59.88 | 36.85 | 20 | 22 | 226 | 4 | 0 |
| [R31.1 夜雨覆測](pace/repeat/guiaWet/summary.json) | 60.0 | 43.9 | 21 | 22 | 30 | 0 | 0 |
| [R31.1 逆向日晴](pace/final/melcoRev/summary.json) | 60.0 | 44.74 | 20 | 22 | 28 | 0 | 0 |

[全部長幀及系統樣本](test/laps.json) · [從原始逐格記錄重算](recipe/results.py) · [正向完賽](pace/final/macau/macau-finish.jpg) · [逆向完賽](pace/final/melcoRev/melcoRev-finish.jpg) · [夜雨完賽](pace/final/guiaWet/guiaWet-finish.jpg)

另外三次執行期間工作階段中斷，保留[正向](pace/interrupted/macau-host.csv)、[逆向](pace/interrupted/melcoRev-host.csv)和[夜雨覆測](pace/interrupted/wet-host.csv)主機採樣。這三次沒有完賽數據，不計入任何 FPS 統計。首次冷匯入曾缺字型快取，第二次匯入及匯出再核對。

**R31.1　PARTIAL PASS**。首場夜雨在 42.087 秒附近有一格 226 ms，慢 1% 未達 40 FPS。其餘四圈達到幀時間門檻。沒有一格超過 50 ms 發生在髮夾彎附近。主機同時有記憶體壓縮，缺乏足夠證據把長幀歸因於特定繪圖。

### 下一輪的驗證起點

[診斷程式](recipe/entry.cjs)按實際圖元數及頂點陣列辨認葡京緩衝區的路面、鋼欄和鐵網。在 R31.1 [白天](test/entry/day-before.json)及[夜雨](test/entry/night-before.json)分別於開跑後 41.999 秒和 42.589 秒首次一起繪製。試驗時把這三項加入原有的開場暖機，[日晴](test/entry/day-trial.json)和[夜雨](test/entry/night-trial.json)均在起步前已有三項，進入葡京時不再首次提交。單獨數 444 個頂點會誤認其他物件，重算需同時檢查頂點陣列和繪製方式。診斷會影響時間，這幾份記錄不用於 FPS 比較，亦未證明消除卡頓。

## 葡京載入檢查與香港回歸

**R31.2 · d924875 · FAIL，沒有發布**。乾淨匯出和[分包](test/verified-packs.json)、[領跑圈](test/verified-ghosts.json)都核對成功。獨立於計時圈，在 [日晴](test/entry/day-verified.json)、[夜雨](test/entry/night-verified.json)及[反向](test/entry/reverse-verified.json)均確認三個路面組件在起步前已繪製。沒有拉長賽事視距，亦沒有增加暖機畫格。

| 同設定完整網頁圈 | 平均 FPS | 慢 1% FPS | P95 / P99 ms | 最長 ms | >50 ms | 第 40 至 54 秒最長 ms |
|---|---:|---:|---:|---:|---:|---:|
| [正向晴天](pace/approved/macau/summary.json) | 59.98 | 43.48 | 20 / 22 | 76 | 1 | 24 |
| [正向夜雨](pace/approved/guiaWet/summary.json) | 59.98 | 42.68 | 20 / 22 | 74 | 1 | 25 |
| [反向晴天](pace/approved/melcoRev/summary.json) | 59.57 | 29.61 | 20 / 23 | 219 | 16 | 22 |

「approved」是測試資料夾名稱。反向未過慢 1% 門檻，[系統記錄](pace/approved/melcoRev/system.csv)同時有 6,248.52 MiB 記憶體換出。16 格裡有 15 格在主機繁忙或換出記憶體時出現，沒有一格在髮夾彎範圍。反向在 40 至 54 秒不經葡京。雖可確認首次繪製提早，未能證明停頓的唯一成因或整體效能改善。

### 跨賽道覆核

獨立覆核指出荃錦公路與東望洋共用支承面，兩條路的第 2,285 至 2,311 個取樣誤用了同一組橫坡。直接讀回兩側生成的頂點，[原版](test/support/red.log)正跑誤差最大 88.505 mm、反跑 80.632 mm。把橫坡限定於東望洋後，[兩側逐點重驗](test/support/green.log)香港兩條路、兩個方向都小於 0.005 mm。澳門仍跟隨原來的彎面。支承在護欄外，不影響香港的碰撞或車速。

[原生拍攝方法](recipe/edges.sh)固定紅 GT、日晴、同一主鏡頭，[六個機位配對](test/support/views.json)均相符。[正向前](test/support/before-forward.png)及[後](test/support/after-forward.png)、[反向前](test/support/before-reverse.png)及[後](test/support/after-reverse.png)顯示正常追車視角。鏡頭主要看見車道和上方護欄，修正位置大部分被遮擋，亦有樹葉動態差異。數值取自網格，不以截圖差異量度高度。[香港原生四場](test/support/hk.log)與[澳門四場](test/support/run_guia.log)全數完賽、無撞欄或重置。[髮夾彎外線](test/support/drive_melco.log)與[葡京緩衝區](test/support/check_guia_runoff.log)另測。

## R31.3　髮夾彎可以用盡幾多路面

[正反向的追車及欄邊實拍](slide/README.md) · [發行版逐格覆核](test/release-drift.json) · [實測腳本與判準](slide/recipe/verify.py)

使用最後的 `eab29f1` 匯出前原始碼測試紅 GT，一組完全關閉輔助，另一組轉向及煞車輔助各 5。每組分開跑內線、外線和主動撞欄。四次外線的車心都可以越過舊欄位，連續 13 個物理步仍有飄移分數，時速 54.36–59.70 km/h。車身外框八個採樣點全部在舊欄外的時間，正向為 13 步，反向為 7 步。四次刻意撞上現時鋼欄都中斷連段。測試只涵蓋指定路線的入彎或出彎，沒有證明可以在整段七米彎心貼外欄橫滑。

兩輪各 12 組重播的遙測相同。數值來自實際物理與計分流程，與上面慢鏡中的固定攝影機、網頁整圈的幀率分開採集。舊存檔、賽道識別碼及排名資料沒有遷移。

## 發行候選版　遊戲 eab29f1

[乾淨匯出](test/release-build.json) · [逐檔比對三條賽道](test/release-packs.json) · [兩向領跑圈](test/release-ghosts.json) · [五場整圈及三次診斷重算](recipe/check_release.py)

同一部 Mac、WebKit 27.2、橫向 844 × 390、DPR 3。畫布 2532 × 1170，比例 1、4× MSAA、標準行動裝置特效，沿用原本的動態畫質。從起步後量至完成，各場取樣的畫質沒有調低。這裡的「完成」表示遊戲到達 FINISHED，使用 auto=1、無影子車，測試圈不能進排行榜，亦沒有更新最佳成績。

| 完整網頁圈 | 平均 FPS | 慢 1% FPS | P95 / P99 ms | 最長 ms | >50 ms | 40 至 54 秒最長 ms |
|---|---:|---:|---:|---:|---:|---:|
| [澳門日晴](pace/release-art/macau/summary.json) | 60.00 | 45.05 | 20 / 21 | 27 | 0 | 24 |
| [澳門夜雨](pace/release-art/guiaWet/summary.json) | 60.01 | 42.77 | 21 / 23 | 26 | 0 | 25 |
| [澳門日晴反跑](pace/release-art/melcoRev/summary.json) | 59.97 | 43.00 | 21 / 22 | 128 | 1 | 23 |
| [荃錦日晴](pace/release-art/twisk/summary.json) | 60.00 | 44.34 | 21 / 22 | 27 | 0 | — |
| [荃錦日晴反跑](pace/release-art/twiskRev/summary.json) | 59.94 | 40.60 | 21 / 22 | 99 | 8 | — |

澳門反向的 128 ms 位於進度 69.51%，同段主機有換出記憶體。三場澳門都在髮夾彎附近及第 40 至 54 秒內沒有超過 50 ms 的一格。荃錦反向 8 格超過 50 ms，最長 99 ms，在主機取樣中未見忙碌或換出。全部九格在前後 750 ms 內均未見本次追蹤的新程式連結或紋理上傳事件。未能據此排除 GPU 或其他系統因素。

另以有 WebGL 攔截記錄的[日晴](test/entry/day-release.json)、[夜雨](test/entry/night-release.json)及[逆向](test/entry/reverse-release.json)診斷，三個目標組件在起步前已提交，沒有在葡京首次編譯或連結。逆向診斷 165.687 秒錄得 123 ms 的一格。診斷同時執行了其他開發工作，該格不能與獨立計時結果一起計算，亦無法宣稱消除卡頓。

[荃錦反向同版再跑](pace/release-confirm/twiskRev/summary.json)為 60.00 FPS，慢 1% 為 44.21，P95 / P99 為 21 / 22 ms，最長 30 ms。這一趟未重現之前 8 格的停頓。由於前一趟實測有停頓，不能把它從結果刪去，也不能宣稱提速。

**R31.3　PARTIAL PASS · SELF-REVIEW**。五個指定條件及額外一場覆測達已定網頁門檻。履行整合前獨立覆核提出的兩項補測，保留前兩版失敗結果。最後的重算及人眼檢視由整合者執行。沒有實體 iPhone 測溫、觸控延時或真人試車驗收。

## R31.3　GitHub Pages 上線核對

[發布記錄](pages/workflow.json)對應 [main 及 gh-pages](pages/remote-refs.txt)。公開站當時回傳的[版本資料](pages/manifest.json)為引擎來源 eab29f15。[逐檔讀回](pages/http.json)核對 432 份內容，沒有差異。更新前已開啟的[舊分頁](pages/handoff/handoff.json)在切換後仍能取得上一代資源並駛至 44.05 km/h。測試屬於該次切換，下一代上線後不保證更早版本繼續保留。

以 WebKit 27.2 新頁實際按選單，分別駕駛[澳門](pages/special_launch/macau-moving.png)、[尖東](pages/special_launch/harbour-moving.png)和[荃錦](pages/special_launch/twisk-moving.png)到 44.05、43.98、42.15 km/h。另用手機觸控模擬檢查輔助線、暫停、重開、還原和返回選單，見[澳門](pages/touch/macau.json)、[尖東](pages/touch/harbour.json)和[荃錦](pages/touch/twisk.json)。這些是起步與流程覆核，完整圈測量仍見上表。
