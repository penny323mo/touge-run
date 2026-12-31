# 十六車實跑及公開版核對

[直接玩](https://penny323mo.github.io/touge-run/?v=5f1cae8) · [揀車及比較](https://penny323mo.github.io/touge-run/garage.html#grandprix) · [澳門同步起步影片](https://raw.githubusercontent.com/penny323mo/touge-run/9d68c7083569510e663ed46f12bd1368fd09658b/evidence/web/evolution-20261231/r33/compare/GT-GP-Guia.mp4)

[東京版 b84efc53](../r32/README.md)有八架車。車主遇到的問題是紅色 CONCEPT GT 跑到 181 km/h 左右後，澳門直路還有一段距離，繼續踩油卻沒有反應。這次保留紅 GT 的特性和傳統八車成績基礎，加八架可直接上場的原創車，配合更高車速重做入彎提示及輔助。賽道和路邊幾何沿用東京版。

[5f1cae89](https://github.com/penny323mo/touge-run/commit/5f1cae894e28ed40218c1d45f81bd19a1136f3af) 是遊戲原始碼。[發布清單](pages/manifest.json)記錄 Godot 4.7.2，單執行緒 WebGL2。以下遊戲連結會指向網站最新版本。原圖、影片及時間序列固定在本次測試版本。

## 在相同位置看車

[八車選單](web/r32-menu/gt-selected.jpg)及[十六車選單](web/menu/gt-selected.jpg)由兩個本機發布包開同一輛 GT，使用相同 WebKit 操作進入。右上改成「經典」和「新車」兩頁。[新車頁](web/menu/grandprix-selected.jpg)可換色、檢查車身、同場試駕。實際從公開站起步的[舊版澳門 GT](../r32/pages/special_launch/macau-moving.png)及[新版澳門 GT](pages/special_launch/macau-moving.png)用相同路線和車款，時刻會有少許差別。另有[澳門 GP](pages/test_drives/grandprix-panel.png)、[東京 FORMULA R](pages/test_drives/formula-tokyo.png)、[澳門 MOTO R](pages/test_drives/moto-panel.png)、[卡丁車](pages/test_drives/kart-panel.png)和[APEX GT](pages/test_drives/apex-panel.png)。

[車庫日間照片](gallery/photos.json)在東望洋實跑約 324 米拍攝，晴天、1280 × 720、4× MSAA、原尺寸。每款車分兩次起步，使用相同輸入。一張保留儀表和原跟車視角，一張用額外追拍鏡頭按車長構圖。兩張在同一個物理步取樣，車身位置、姿態、里程和時速一致。不同車種到達時間各異。[擷取](recipe/pit.gd)及[核對](recipe/pairs.py)保留原始資料及檔案摘要。FORMULA R 追拍右側可見較後位置的淺藍色鬼車。這批相片沒有修圖。

下表的速度來自另一組完整黃昏晴天圈，單位 km/h。5 級的循跡車手也會主動煞車，10 級的測試車手全程踩油和轉向，沒有主動煞車。兩組是不同駕駛策略，不能據此推算單獨把輔助由 5 改為 10 的增益。「制動」是 5 級車手在葡京前直路首次制動的賽道里程，從起點起計。極速是該圈錄得的最高時速。

| 車款 | 乘駕視角 | 追拍 | 5 級 0–100 秒 | 5 級極速 | 10 級極速 | 制動 m |
|---|---|---|---:|---:|---:|---:|
| CONCEPT GT | [車尾](gallery/gt-chase.webp) | [車頭](gallery/gt-trackside.webp) | 3.40 | 180.7 | 180.7 | 1678 |
| SPRINT RS | [車尾](gallery/sprint-chase.webp) | [車頭](gallery/sprint-trackside.webp) | 6.68 | 172.7 | 175.5 | 1694 |
| ROADSTER S | [車尾](gallery/roadster-chase.webp) | [車頭](gallery/roadster-trackside.webp) | 4.25 | 201.0 | 207.5 | 1634 |
| APEX GT | [車尾](gallery/apex-chase.webp) | [車頭](gallery/apex-trackside.webp) | 3.40 | 227.5 | 239.6 | 1574 |
| VECTOR GT | [車尾](gallery/vector-chase.webp) | [車頭](gallery/vector-trackside.webp) | 3.32 | 224.8 | 235.7 | 1580 |
| KART 125 | [車尾](gallery/kart-chase.webp) | [車頭](gallery/kart-trackside.webp) | 6.25 | 126.5 | 126.3 | 1774 |
| FORMULA R | [車尾](gallery/formula-chase.webp) | [車頭](gallery/formula-trackside.webp) | 3.07 | 240.7 | 258.6 | 1538 |
| GRAND PRIX | [車尾](gallery/grandprix-chase.webp) | [車頭](gallery/grandprix-trackside.webp) | 2.38 | 278.9 | 320.9 | 1428 |
| MOTO R | [車尾](gallery/moto-chase.webp) | [車頭](gallery/moto-trackside.webp) | 2.72 | 254.3 | 263.2 | 1512 |

紅色 CONCEPT GT 同 APEX GT 由起步至 100 km/h 同為 3.40 秒。葡京前最後約 100 米連續全油路段，紅 GT 增速約為零，APEX GT 仍增加 12.30 km/h。後者要早約 104 米開始減速。GRAND PRIX 在東京全油測試達 335.25，雨天 325.07。[同步影片](compare/README.md)保留兩部車自己的儀表和引擎聲。第 14.8 秒上方紅 GT 顯示 180，下方 GRAND PRIX 顯示 320。影片用原生固定時間步進錄製，沒有用影片幀率評估網頁效能。

## 入彎調校及反例

[設計和驗收門檻](../../../../docs/specs/garage/RELEASE.md) · [彎速及制動曲線](advice/results.json) · [完整圈及失敗紀錄](test/laps.json) · [原生重算](test/native.json)

1. 最初四架有下壓力的新車在澳門乾地全油測試合共撞牆 11 次。第一版按照速度增加入彎抓地力，卻高估轉向時的剩餘煞車力。相同四車增至 15 次，其中 GRAND PRIX 由 3 次增至 7 次。保留 `flat0` 和 `flat1` 的失敗項。
2. 入彎預算改為隨車速減少下壓力，並按轉彎用掉的抓地力估算還能減速多少。地面線、彎速提示和制動共用判斷。保留玩家主動煞車和甩尾。第二輪曾令經典車過早減速，最後收窄了經典車在高輔助下的介入範圍。六個關閉自動漂移的乾濕測試曾在約 4,599 米碰牆，最終六個同樣輸入都沒有牆碰撞事件。
3. 六組彎道條件涵蓋 35、120、250 米半徑及乾濕地。48 項新車最高輔助的估算入彎負荷最高約 0.9567。96 項零級入彎值不變，經典車在 0 和 5 級的 96 項測試輸出不變。經典八車三種抓地力的[舊版回放](test/legacy-replay.json)及[新版回放](test/q7-replay.json)相同。[升級測試](test/q7-save.json)在隔離資料夾保留原有八車紀錄、鬼車及 7/4 輔助設定。沒有讀寫玩家的真實存檔。
4. 原生實跑覆蓋澳門 36 圈循跡控制及 16 圈全油、東京 18 圈循跡及 12 圈全油，尖東和荃錦各 9 圈循跡。100 圈有效，另有上述六圈，所有最終測試都沒有碰撞或重置。髮夾彎 4,500 至 4,630 米按四角及兩側中點估算，最緊的一次是全油 GRAND PRIX 約 0.26 米。澳門約 4,023 米另一處彎道，FORMULA R 的車寬近似量曾得 −0.006 米，沒有觸發物理碰撞。不能由零碰撞推斷所有車身外緣逐幀都沒擦過護欄。
5. [回歸結果](test/regression.txt)含起步、觸控、分組、甩尾、追逐、路線、護欄及出彎。[對手試跑](test/rivals)用 TRK-02、澳門和東京共 40 組。玩家停車觀察，可驗證單車跟線，未驗證混戰超車公平性。

## 公開版及相容性

- [GitHub Pages](pages/workflow.json) 對應 `447a4df8`。[發布當刻分支](pages/remote-refs.txt)及[逐件下載核對](pages/http.json)包含 475 個可公開讀取檔案，零差異。另有部署用的 `.nojekyll`。網站後來的更新可令連結指向新內容。已開啟的[舊東京頁](pages/handoff/handoff.json)在新版本上線後仍可取得相符的舊內容包並在澳門起步，沒有把舊客戶端當成新版。
- [打包檢查](test/motors.log)核對 43 個包，包括 14 對非基礎車身及聲音。新車沒有一次過塞入主包。[主包](test/packs.json) 25,677,816 bytes，較上次增加 35,592 bytes。全站保留上次客戶端的相容資源，總容量不代表一次開遊戲要下載的大小。
- [WebKit 車庫及開賽](web/menu/results.json)由 16 車逐輛進場，另試錯誤車號、優先進入比賽、每日賽、可甩尾和不能甩尾的車。含早期切換和資源載入的[六個啟動樣本](web/first)與[展示廳](web/menu/showroom.json)分開保存。[引擎及遊戲混音](test/audio.json)在 Chromium 實際行駛取樣，16 車最高峰值 0.7456，最低 100 ms 音量約 −24.4 dBFS。取樣窗內未發現削波或中斷。沒有用這個量測替代聽感或手機揚聲器驗收。
- [公開站主選單](pages/home/launcher.json)及[四條特別路線](pages/special_launch)均可開賽。另由[五個新車入口](pages/test_drives)起步。九次有效起步均超過 40 km/h，零碰撞。每條路線經[六步觸控](pages/touch)驗證暫停、關線、繼續、重開、再次起跑及恢復輔助線。
- [比較頁](pages/garage_day)用手機、橫屏、320 × 568 和電腦視窗核對九架車各兩組控制及相片切換。[舊八車對照](pages/studies)、[賽道相簿](pages/tokyo_stills)及[舊版影片頁入口](pages/gallery)仍可用。畫面取自運行中的發布包。手機尺寸及 WebKit 測試沒有使用實體 iPhone。

## 車庫及整圈幀距

[上線後的重新計算](recipe/web_results.py)使用與公開網站內容相同的本機副本。WebKit 27.2，手機橫屏 844 × 390、DPR 3、畫布 2532 × 1170、4× MSAA、畫面比例 1、特效開啟、動態陰影及光暈關閉。每圈記錄起步至 FINISHED 的瀏覽器回呼間隔。1000 除以最慢 1% 間隔的平均值為 1% Low。逐秒檢查畫質。全部使用自動車手，不載入鬼車，不登記成績。瀏覽器巡航控制限制車速，與上述全油實跑用途不同。無法以回呼間隔確認實體屏幕、觸控至畫面延遲或 GPU 時間。

車庫開啟、首次選車和已看過的車分開量度。[同一測試程式](../../../../tests/e2e/evolution/garage-pacing.cjs)各轉過十六車兩次。時間為操作視窗內最長一個 rAF 間隔（ms），未扣除正常一幀。

| 入口 | 首次揀 COUPE | 開展示廳 | 轉十六車第一輪 | 第二輪 | 第二輪程式連結 |
|---|---:|---:|---:|---:|---:|
| [WebKit，主選單](pace/garage-menu/webkit-menu.json) | 120 | 155 | 53 | 41 | 0 |
| [Chromium，主選單](pace/garage-menu/chromium-menu.json) | 144.2 | 186.8 | 64 | 32.6 | 0 |
| [WebKit，直入 GT](pace/garage-pacing/webkit-gt.json) | 114 | 已開啟 | 114 | 48 | 0 |
| [Chromium，直入 GT](pace/garage-pacing/chromium-gt.json) | 125.3 | 已開啟 | 125.3 | 34.4 | 0 |

直入 GT 的首輪數字包含第一次揀 COUPE。主選單途徑兩個引擎在首次揀 COUPE 及開展示廳時分別有 11 和 16 次着色器連結。轉車第二輪沒有新連結。這項關聯未能解釋所有停頓，首次開車庫仍然有可見延遲。

**完整自動駕駛圈和交錯重測**　[逐圈結果及逐次長幀](test/browser.json) · [測試入口](recipe/web_lap.sh) · [交錯次序](recipe/recheck.sh)。平均及最慢 1% 為 fps，其餘時間為 ms。門檻依次是 ≥57、≥40、≤21、≤25。最長間隔及超過 50 ms 的次數另外呈報。所有圈都跑至 FINISHED，畫質未降級，零碰撞和罰時。

| 車及路段 | 平均 | 最慢 1% | P95 | P99 | 最長 | 逾 50 | 判定 |
|---|---:|---:|---:|---:|---:|---:|---|
| [R32 GT 東京晴天](../r32/pace/final/shuto) | 59.96 | 42.12 | 21 | 22 | 202 | 2 | PASS |
| [R33 GT 東京晴天](pace/gt/shuto) | 59.99 | 43.47 | 21 | 22 | 111 | 1 | PASS |
| [R32 GT 東京雨夜](../r32/pace/final/shutoWet) | 60.00 | 43.95 | 21 | 22 | 32 | 0 | PASS |
| [R33 GT 東京雨夜](pace/gt/shutoWet) | 60.00 | 44.35 | 20 | 22 | 30 | 0 | PASS |
| [R32 GT 東京逆向](../r32/pace/final/shutoRev) | 59.97 | 42.63 | 21 | 22 | 135 | 2 | PASS |
| [R33 GT 東京逆向](pace/gt/shutoRev) | 59.87 | 38.40 | 21 | 22 | 388 | 4 | FAIL |
| [R33 GRAND PRIX 澳門](pace/grandprix/macau) | 59.98 | 45.86 | 19 | 21 | 79 | 1 | PASS |
| [R33 MOTO 澳門](pace/moto/macau) | 59.98 | 45.07 | 19 | 21 | 79 | 1 | PASS |
| [A1 東京逆向 R32](pace/order/a1) | 59.95 | 42.26 | 21 | 22 | 158 | 3 | PASS |
| [B1 東京逆向 R33](pace/order/b1) | 59.95 | 43.65 | 20 | 21 | 99 | 4 | PASS |
| [B2 東京逆向 R33](pace/order/b2) | 59.70 | 32.04 | 20 | 22 | 213 | 22 | FAIL |
| [A2 東京逆向 R32](pace/order/a2) | 59.96 | 42.10 | 20 | 22 | 116 | 3 | PASS |

東京晴天 64.15% 的 111 ms、逆向 8.44% 的 388 ms 及 57.06% 的 207 ms 均沒有在前後 750 ms 內發現着色器連結或紋理上傳。兩款新車在澳門終點前 99.22% 和 99.45% 各有一次 79 ms，鄰近各見兩次紋理上傳。尚未確認因果，不能由平均幀率推斷沒有卡頓。

交錯四圈每次重開 WebKit，用同一部 Mac、同一個查詢和同一輛 GT 跑東京逆向。舊版兩次達到門檻，新版一圈未達標。B2 在 29.6–29.9% 及 75.0–75.6% 集中了 17 次超過 50 ms 的幀距，22 次中 18 次遇到主機高負載或換頁。全機換出量 A1、B1、B2、A2 依次為 829.81、188.12、3694.83、1522.02 MiB。這些是全機計數，沒有按遊戲程序拆分。四圈未能排除回歸，亦未能確認哪個系統導致。需在可比較的主機負載和記憶體用量下複測，也要量度遊戲本身的常駐資源。

## 驗收結論

| 項目 | 結果 |
|---|---|
| ROUND · CURRENT PHASE | R33 · VERIFY / REVIEW，SELF-REVIEW |
| CURRENT COMMIT / VERSION | 遊戲 5f1cae89，GitHub Pages 447a4df8，證據對應本輪發佈時內容。 |
| OBJECTIVE | 同一條澳門直路可選擇持續加速的車種，並保留街車的入彎樂趣。 |
| ACTUAL IMPROVEMENTS | 八種新車及各自的操控、引擎聲、試駕及計時條件。新車組制動配合速度和轉向餘量。 |
| BEFORE / AFTER EVIDENCE | [舊車庫](web/r32-menu/gt-selected.jpg)、[新車庫](web/menu/grandprix-selected.jpg)、[同場起步影片](compare/GT-GP-Guia.mp4)和上方實跑表。 |
| TEST RESULTS | 四條特別路線 100 圈主測及 6 圈關閉自動漂移。公開站啟動、舊用戶交接及手機尺寸操作通過。 |
| PERFORMANCE COMPARISON | 東京逆向三圈新版有兩圈低於既定最慢 1% 門檻，首次開車庫仍有停頓。沒有證據支持整體效能提升。 |
| QUALITY SCORE CHANGES | 主觀分數 UNVERIFIED。量得車速和制動位置差異，玩家喜好尚無新樣本。 |
| REGRESSIONS | 東京逆向流暢度有風險。澳門另一處車身寬度估算略越界，未觸發遊戲碰撞。 |
| REMAINING ISSUES | 記憶體歸因、實機 iPhone、長時間溫度、觸控和揚聲器體驗待驗。 |
| NEXT PRIORITY | 隔離長幀和容量問題，驗證東京街景在同設定和移動下的表現。 |
| VERDICT | PARTIAL PASS |
