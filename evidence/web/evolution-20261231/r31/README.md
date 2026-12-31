# 尖東海旁、荃錦公路與澳門髮夾彎

R31 · `c78f6f84` · [澳門髮夾彎 8 組對照](../melco/README.md) · [兩條香港實景路書](../../../../docs/specs/hong-kong/README.md) · [規格及驗收](../../../../docs/specs/hong-kong/PLAYABLE.md)

[晴天尖東](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-16&car=gt&time=day&weather=clear&v=c78f6f84) · [荃錦上山](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-17&car=gt&time=day&weather=clear&v=c78f6f84) · [石崗反跑](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-17&dir=rev&car=gt&time=day&weather=clear&v=c78f6f84) · [澳門](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-15&car=gt&time=day&weather=clear&v=c78f6f84)

## 同一部 GT，同一機位

上版正式遊戲未有香港路線。左欄係開發過程中第一批可以駕駛的場景，右欄是修訂版。另保留未加景物的[海旁](layout/TRK-16-day-clear-fwd-729.png)及[山路](layout/TRK-17-day-clear-fwd-2885.png)。以下是 Godot 4.7.2 原生賽事場景的實際定點截圖，隱藏介面，1584 × 732、4× MSAA。點圖可查看原檔與同名 JSON。[拍攝程式](recipe/views.gd) · [像素檔雜湊與相機等值檢查](recipe/match.py)。

| 位置與問題 | 調整前 | 調整後 |
|---|---|---|
| 25 m 玻璃幕牆。日間仍亮着夜景的房間，改用連續天空及對街反光。 | ![亮格](before/TRK-16-day-clear-fwd-25.png) | ![日光](after/TRK-16-day-clear-fwd-25.png) |
| 171 m 入口。按[實景相](https://fpf.ccidahk.gov.hk/en/location/detail.php?id=1901)分出牆頂、滲水痕及伸縮縫。 | ![白牆](before/TRK-16-day-clear-fwd-171.png) | ![入口](after/TRK-16-day-clear-fwd-171.png) |
| 242 m 下通道。遮擋太陽、暖燈光區跟隨彎位，車尾玻璃反映白燈槽。 | ![舊壁](before/TRK-16-day-clear-fwd-242.png) | ![燈槽](after/TRK-16-day-clear-fwd-242.png) |
| 同一位置夜雨。用實際遊戲邏輯更新遮雨和車燈，再定住鏡頭。 | ![原夜景](before/TRK-16-night-rain-fwd-242.png) | ![夜間燈帶](after/TRK-16-night-rain-fwd-242.png) |
| 729 m 海旁黃格。油漆取樣由每像素 10 × 11.9 cm 收細至 5 × 5 cm，只保留有標線的區域。 | ![舊黃格](before/TRK-16-day-clear-fwd-729.png) | ![海旁](after/TRK-16-day-clear-fwd-729.png) |
| 2,010 m 商業街。保留背光陰影，同時分出窗框、櫥窗同貨架。 | ![背光](before/TRK-16-day-clear-fwd-2010.png) | ![舖面](after/TRK-16-day-clear-fwd-2010.png) |
| 2,885 m 山路低坡。保留灌木及谷底輪廓，露出擋牆腳。 | ![原坡](before/TRK-17-day-clear-fwd-2885.png) | ![谷底](after/TRK-17-day-clear-fwd-2885.png) |
| 6,511 m 山坳。左邊坡面及擋土牆從背光黑位分出來，近邊有可辨識的實體防護。 | ![黑位](before/TRK-17-day-clear-fwd-6511.png) | ![天光](after/TRK-17-day-clear-fwd-6511.png) |
| 8,870 m 下坡。矮壆與護欄沿兩側實體邊界交替。 | ![路緣](before/TRK-17-day-clear-fwd-8870.png) | ![防護](after/TRK-17-day-clear-fwd-8870.png) |

另見[黃昏維港反跑](after/TRK-16-sunset-clear-rev-735.png)、[山路夜雨](after/TRK-17-night-rain-rev-6511.png)及[露天斜道夜雨](after/TRK-16-night-rain-fwd-170.png)。固定車位圖片只供畫面驗收。以下行車證據來自獨立跑完整段的測試。

## 轉彎、行車空間及路線辨識

| 路線 | 遊戲路面及實質改動 | 無頭模式完整賽事，GT 正跑／反跑 |
|---|---|---|
| 尖東海旁 | 2,678.94 m 的一圈。出發後從彌敦道轉入梳士巴利道，下通道由 225 至 354 m，最低約 −5.96 mPD，之後重返海旁。保留五條行人橋、隧道斜道和街口。 | [110.616 / 110.683 s](test/run_hong_kong-c78f6f84.log)，夜雨另跑 [110.666 / 110.999 s](test/run_hong_kong_rain-c78f6f84.log) |
| 荃錦公路 | 11,384.38 m 點到點。五處過水路面獨立處理。6,566.68 m 附近升至 478.58 mPD，之後落石崗。 | [454.766 / 455.016 s](test/run_hong_kong-c78f6f84.log) |
| 澳門東望洋 | 收窄髮夾彎中間的分隔島，新增實際可行車空間。保留原有賽道長度、轉向及車速模型。 | [208.616 / 208.316 s，豆腐車兩次均 211.183 s](test/run_guia-c78f6f84.log) |

上述各場都在賽道內完賽，分段有效，零撞牆、零重設。計時由遊戲自動車手產生，無法代表真人難度。香港兩線由政府[道路線形與高程](road/geometry.json)修整，與原道路線形長度分別相差約 1.92% 及 0.45%。尖東首彎修圓，最大橫向差約 10.38 m，計時區另包括起步引道。山路實際防護、城市櫥窗和遠樓有簡化。實景依據及兩款遊戲的觀察見[參照筆記](../../../../docs/specs/hong-kong/DRIVING_REFERENCES.md)，沒有使用其他遊戲的模型或貼圖。

### 有沒有撞到看不見的東西

- 荃錦山頂附近原有 16.5 cm 石壆配 2.2 m 隱形牆。獨立覆核指出問題後，以矮混凝土防護及鋼欄的實際位置和高度重建碰撞。[舊版](test/edge-before.log)兩方向合共 1,232 次高位誤擋。[新版](test/drive_twisk-c78f6f84.log)合共 2,464 次射線，近車身位置全部命中，1 m 高全部淨空。四次 GT 沿舊邊界行駛，車身越過原邊線期間前行 4.80 至 4.87 m，最低 40.93 km/h，沒有碰撞。另八次直接駛向護欄，每次均有一次接觸，沒有穿牆或重設。
- 澳門[前後實跑](../melco/README.md)使用相同方向、油門及制動策略，關閉輔助。新增路面可完整容納一部 GT 從舊護欄位置轉過去。抽樣寬度是模型斷面，不能代替賽會的實測尺寸。

### 燈光和畫面

- 尖東[第一輪夜雨](test/portal-before.log)四項失敗。兩項是把日照條件用於夜間的測試錯誤，另兩項是實際車窗燈光反射對位錯誤。順向偏 0.78 m，反向偏 116.78 m。改以同一個地面方向計算後，[雙向誤差均低於 1 mm](test/portal-after.log)。每次 167 個有上蓋的樣本，改前改後都沒有雨穿頂。另有[實際渲染燈位](test/rendered-lamps.log)及[道路淨空](road/clearance.json)記錄。
- 尖東黃線和斑馬線用 [5 cm 取樣](road/markings.json)，以稀疏切片控制成本。玻璃的白天反光與夜間室內光分開。荃錦近坡在背光時保留擋牆、岩層、植物的層次。評價屬人工比圖，沒有新增主觀分數。
- [封裝清單](test/packs.json)逐檔記錄雜湊。澳門、尖東、荃錦分開載入，分別 26,825,940、15,057,456、11,980,448 bytes，主包沒有夾帶香港場景。[建置身份](test/build.json)及[整套回歸](test/regression-c78f6f84.log)來自乾淨的 c78f6f84。選單進入[尖東](preview/launch/harbour-moving.png)、[荃錦](preview/launch/twisk-moving.png)及[澳門](preview/launch/macau-moving.png)，以 [WebKit 觸控](recipe/touch.cjs)逐一暫停、關閉及再開輔助線、重開和回到選單。[尖東](preview/touch/harbour.json) · [荃錦](preview/touch/twisk.json) · [澳門](preview/touch/macau.json)。

## 同一部 Mac 上的完整 WebKit 場次

WebKit 27.2、iPhone 13 模擬視窗 844 × 390，3 倍像素、畫布 2532 × 1170、4× MSAA，GT 自動車手，GO 至 FINISHED。計瀏覽器畫格回調，1% 低值用最慢 1% 幀時間嘅平均值換算。渲染比例全程 1.0。這是本機提供的正式網頁包，不代表手機、網上載入時間或顯示器實際掃描。車手可正常通過的路線仍可能對真人有難度。

| 地點及版本 | 平均 FPS | 最慢 1% FPS | P95 / P99 ms | 最長 ms | >50 ms | 開跑後連結 |
|---|---:|---:|---:|---:|---:|---:|
| [尖東首版](pace/base/harbour/summary.json) | 59.99 | 49.37 | 18 / 19 | 33 | 0 | 0 |
| [尖東最終版](pace/final/harbour/summary.json) | 59.99 | 44.76 | 19 / 21 | 40 | 0 | 0 |
| [尖東反跑](pace/final/harbourRev/summary.json) | 60.00 | 46.85 | 19 / 20 | 23 | 0 | 0 |
| [荃錦首版](pace/base/twisk/summary.json) | 59.96 | 45.04 | 19 / 20 | 227 | 1 | 0 |
| [荃錦最終版](pace/final/twisk/summary.json) | 60.00 | 47.65 | 19 / 20 | 27 | 0 | 0 |
| [荃錦反跑](pace/final/twiskRev/summary.json) | 60.00 | 46.73 | 19 / 20 | 26 | 0 | 0 |
| [澳門上一版晴天](../r30/dry30signs/summary.json) | 60.00 | 45.77 | 20 / 21 | 37 | 0 | 0 |
| [澳門晴天](pace/final/macau/summary.json) | 59.96 | 44.13 | 19 / 21 | 178 | 1 | 0 |
| [澳門晴天覆測](pace/repeat/macau/summary.json) | 60.00 | 46.58 | 19 / 21 | 34 | 0 | 0 |
| [澳門上一版夜雨](../r30/wet30signsb/summary.json) | 60.00 | 46.68 | 19 / 21 | 25 | 0 | 0 |
| [澳門夜雨](pace/repeat/guiaWet/summary.json) | 59.98 | 46.04 | 19 / 20 | 85 | 1 | 0 |

[逐場明細和所有長幀](test/laps.json) · [記錄方法](recipe/drive.sh) · [重新核算](recipe/results.py)

尖東畫面增加細節後，正跑最慢 1% 由 49.37 降至 44.76 FPS，仍在原來門檻以內。荃錦首版在 45.36% 有一幀 227 ms，同一時段主機有換頁。最終兩向沒有 >50 ms 幀。主機負載有分別，不據此推斷幀時間改善的原因。

澳門第一次晴天在第 42.225 秒出現一幀 178 ms，前後 750 ms 沒有新 WebGL 編譯、連結或貼圖傳送，鄰近主機樣本亦無換出。再跑同一圈，在 42.101 秒有一幀 34 ms。保留兩次結果。兩場長幀在葡京前方接近 25% 進度，和約 4,590 m 的髮夾彎位相距超過 3 km。

澳門夜雨在 177.705 秒、進度 82.14% 出現一幀 85 ms。鄰近的系統樣本有記憶體壓縮及解壓縮，沒有換出，不能單憑這點斷定原因。[分開載入葡京前一段的測試](test/day.json)錄得起跑前 208 次連結，21.30% 至 33.57% 期間零連結。首輪七場的平均、最慢 1%、P95 及 P99 均在預算內，所有場次保留同一畫質。沒有證明所有裝置均不會停頓。

再在[重點診斷場次](test/diagnostic/daylight.json)記錄第 36 至 54.5 秒內的首次繪圖狀況。沒有首次使用的 WebGL 程式、途中連結或單次超過 6 ms 的已監測呼叫，這一段最長一幀 19 ms。診斷有額外記錄開銷，與完整圈數據分開。未能重現或排除先前的 178 ms 停頓。仍須在實體 iPhone 留意發熱和長時間幀率。

## 驗收範圍

玩法及模型屬本機通過。自動車手、關輔助進彎、正反向、觸控和七場 WebKit 記錄分開列出。客觀效能門檻通過，對偶發停頓的診斷為 PARTIAL PASS，真人操作及 AAA 畫質等值為 UNVERIFIED。以 GitHub Pages 正常讀回和仍開着的舊頁切換作最後的發行驗收。

## GitHub Pages 實際讀回

[發布記錄](pages/workflow.json)對應 [分支](pages/remote-refs.txt)的 `85efd81c`，遊戲源碼為 `c78f6f84`。從公開網址逐個讀回 [430 個檔案](pages/http.json)，沒有雜湊或下載錯誤。測試在沒有改寫網址或替代封包的情況下進行。

- WebKit 27.2，844 × 390 視窗。由活動選單分別進入[尖東](pages/special_launch/harbour.json)、[荃錦](pages/special_launch/twisk.json)及[東望洋](pages/special_launch/macau.json)。三次分別載入相應的單一賽道封包，讀到 43.98、42.15 及 44.05 km/h。[尖東出發](pages/special_launch/harbour-moving.png) · [荃錦出發](pages/special_launch/twisk-moving.png) · [澳門出發](pages/special_launch/macau-moving.png)
- 三條路線驗證暫停、輔助線選項、繼續及重新開始。[香港海旁](pages/touch/harbour.json) · [荃錦公路](pages/touch/twisk.json) · [澳門](pages/touch/macau.json)。換版前開啟的[舊頁](pages/handoff/handoff.json)於新版本發布後仍能載入原有內容包，跑到 44.05 km/h。
- [主頁](pages/home/launcher.json)、[晴天](pages/day/direct-lap.json)及[夜間](pages/night/direct-lap.json)均留有操作紀錄。[WebKit](pages/studies/webkit.json)和[Chromium](pages/studies/chromium.json)核對研究頁，包括 130 幅相片。這些是頁面及短程操作檢查，完整圈速度數據見上方，實體手機仍未驗收。
