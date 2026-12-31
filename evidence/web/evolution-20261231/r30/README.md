# 澳門東望洋　葡京彎

[正跑一圈](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-15&car=gt&time=day&weather=clear&v=5d1b26fa)　[反跑夜雨](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-15&car=gt&dir=rev&time=night&weather=rain&v=5d1b26fa)　[上輪看台與車燈](../../evolution-20261230/r29/README.md)

**正跑轉右上山，反跑落斜轉左。** 去到看台先留意高位雙箭嘴，再望向彎外成排黃黑箭嘴。衝過龍可以直入緩衝區煞停，之後倒車，或者按原有救援鍵。直行去唔到下一段賽道。

## 由車上睇

以下是 WebKit 追車鏡頭。左邊係上一輪未上線嘅封口版本，右邊係 `5d1b26fa`，同一部紅色 GT、同一里程、時間、天氣及畫質。點相可放大。

| 路段 | 之前 | 改動後 |
| --- | --- | --- |
| 前方約 60 米開始見右轉預告 | ![舊看台](base/early-phone.png) | ![右轉預告](release/early-phone.png) |
| 煞車後入彎 | ![舊彎口](base/fork-phone.png) | ![右轉指示](release/fork-phone.png) |
| 葡京酒店前 | ![封閉外欄](base/open-phone.png) | ![主線轉右，直行可煞停](release/open-phone.png) |
| 夜雨正跑 | ![夜雨舊位](base/downpour-phone.png) | ![酒店前右箭嘴](release/downpour-phone.png) |
| 反跑落斜 | ![反跑舊位](base/returnLisboa-phone.png) | ![對面公園欄左箭嘴](release/returnLisboa-phone.png) |
| 夜雨反跑 | ![夜雨反跑舊位](base/returnWet-phone.png) | ![夜雨左轉](release/returnWet-phone.png) |

車手由相反方向望過來，原本只看到葡京前告示的側邊。反跑場次把連續左箭嘴移到正對來車的公園欄。沒有新增畫面中央彈窗。路牌獨立於動態輔助線、彎位提示及駕駛輔助。另看[低畫質](release/budget-phone.png)、[入夜預告](release/nightEntry-phone.png)及[夜雨反跑起步](lean/reverse/off-line.png)。

### 關閉輔助線後實際行車

以遊戲物理、測試車手及原有控制輸入經過彎位。正跑日間、反跑夜間分別取三張，對應[里程和車速](test/moving-final.log)。兩個方向的輔助線權重都為 0。相片保留從指定位置起步的遊戲 HUD，並非圈速示範。

| 方向 | 提前預告 | 入彎 | 彎心 |
| --- | --- | --- | --- |
| 向右 | ![前](onRoad/forward-0.png) | ![進](onRoad/forward-1.png) | ![彎](onRoad/forward-2.png) |
| 向左 | ![前](onRoad/reverse-0.png) | ![進](onRoad/reverse-1.png) | ![彎](onRoad/reverse-2.png) |

## 由上面睇

同一部 Godot 固定相機，移除 HUD，在遊戲實際場景擷取。手機圖同固定相機圖分開核對。

**第一個開口試版**　酒店台階旁留低尖角，即係車主圈出嘅窄位。

![初次打開路口的三角形](green/day-over.png)

**定案**　沿酒店前地轉弧，還原可用路面，未改內彎吊車位置。

![弧形前地及開放緩衝區](final/day-over.png)

[原本封口](old/day-over.png)　[首次放闊仍有折角](wider/day-radius.png)　[最終圓弧近照](final/day-radius.png)　[正跑越過舊欄](onRoad/outside-forward.png)　[反跑越過舊欄](onRoad/outside-reverse.png)

原來收口截面由 9.57 米增至 15.79 米，斑馬線附近由 9.50 米增至 15.74 米。外弧接近 1,864 米處總寬 18.44 米，上山約 1,892 米回到原有路寬。這是遊戲內量度。酒店平台、賽車線、現場比賽相片及可用淨空共同決定邊界，沒有賽會當屆精確圍欄放樣，不能視作官方 1 比 1 數據。

[日間封口](old/day-mouth.png)　[日間開放](final/day-mouth.png)　[晚上封口](old/night-mouth.png)　[晚上開放](final/night-mouth.png)

## 衝過龍點算

![直駛煞停的第一個位置](onRoad/straight-1.png)

[通過路口](onRoad/straight-0.png)　[進入緩衝區](onRoad/straight-2.png)　[130 km/h 測試煞停](onRoad/stop-130.png)　[181 km/h 測試煞停](onRoad/stop-181.png)

測試在同一位置放置車輛，以 90、130、160、181 km/h 初速沿直線駛入，到同一位置才踩煞車。這些是遊戲測試初速。原版本[頭三組撞牆](test/old-wall.log)。新版本四組均無撞牆、無離地、無自動重置，緩衝區內時間繼續，賽道進度凍結。另驗證倒車返回、兩側護欄、撞上末端、正反向恢復及實際繼續行車。救援沿用本來罰時，回到入口前約 12 米。進入後停止車手引導、彎位評分及比較車顯示，自己的回放保留實際繞路用時與位置。

陽光離開酒店陰影後，車身和路面一齊讀取該處光照。比較[修正前](strip/stop-130.png)及[修正後](onRoad/stop-130.png)同一處停車位置。兩處停車投影由 0.855 變為 0。另有[日出光線測試](test/dawn-new.log)，新增賽事牌在上山 1,887 米處投下部分陰影。相鄰 1,883 米仍能曬到太陽。

## 賽事期間嘅街道

| 路段 | 之前 | 改動後 |
| --- | --- | --- |
| 兩座行車橋 | ![橋一舊](base/flyOver-phone.png) | ![橋一新](release/flyOver-phone.png) |
| 第二幅封板 | ![橋二舊](base/guia-phone.png) | ![橋二新](release/guia-phone.png) |
| 髮夾彎出口 | ![出口舊](base/exit-phone.png) | ![出口新](release/exit-phone.png) |

兩橋正反向及坡段分開做封板。[最低淨空](test/check_guia_screens-5d1b26fa.log) 5.616 米及 5.639 米。五段街道共 [36 幅低身廣告](test/check_guia_track_boards-5d1b26fa.log)，按煞車牌、救援區、車道方向留位。所有印刷圖案自行繪製。參考[賽事相片及街道研究](STREETS.md)、[橋身封板](SCREENS.md)、[沿街廣告](BANNERS.md)及[驗收規格](SPEC.md)。

## 驗證範圍

* [固定鏡位](test/ground.json)及[手機鏡位](test/frames.json)另記有原圖雜湊。21 組固定相機通過。首次匯出 34a3b94d 的首輪手機 38 組只有 33 組完全同位，未過 34 組下限。另加夜雨 1,818 米、出彎 1,890 米、上斜 2,022 米，共 41 組中 36 組完全同位。其餘 5 組停車落點相差 1 至 6.4 厘米，[另列](test/offsets.json)，不計入同位置像素統計。網頁比較使用相同 844 × 390 視窗、3 倍像素、2532 × 1170 畫布，標準畫質 4× MSAA。低畫質另拍。本機保留原圖，公開頁保留精選照片同數據。
* [賽道路面與碰撞抽查](test/check_guia_apron-5d1b26fa.log)以及[方向、速度、回復](test/check_guia_runoff-5d1b26fa.log)。道路及護欄沿同一組頂點打開。公園通道退後，酒店石壆保留低位鋪面。[一般建築的 85 厘米範圍、繫在網上的布牌](test/check_guia_rescue-5d1b26fa.log)分開做連續三角面檢查。
* R28 與新版全圈時間逐字比較未通過。[只換回舊碰撞網的試驗](test/collision-trace.json)重現 12,688 幀，開放版從起步處第 5 幀已有 0.0043 毫米高度差。兩組同步位置最遠相差 0.714 米，包含時間差。保留原路面另加窄肩的[試驗](test/rejected-shoulder.log)令豆腐車時間相差 183 毫秒，已棄用。定案[四圈結果](test/line-matching.json)相對舊版每個分段及全圈最多相差 17 毫秒。GT、豆腐車正反跑均有效，無碰撞或重置，與候選版相同。
* [整體回歸](test/regression-5d1b26fa.log)及[賽道包核對](test/packs-final.json)。獨立 reviewer 閱讀差異、行車相片、碰撞及光線數據，先後提出比較車顯示及照明資源核對問題。前者已修正並加入帶比較車的測試，後者核實為圖片資源後撤回。彎位幾何及碰撞的獨立覆核通過。預載修正另作審核。[預載與兩個方向驗證](test/verified-preload.json)將各次記錄連到匯出版本。實際執行及量測由主工作階段完成。真 iPhone 手感、溫度和螢幕輸出未驗證。

## 開賽後的短暫停頓

第一個候選版 `34a3b94d` 的新路牌在遠景以外，車手到葡京前才觸發 WebGL 程式連結。晴天 1,528 米附近有 55 毫秒長幀，夜雨同一位置附近長達 162 毫秒。因而暫停發布。[原始結果](warm/laps.json) · [停頓記錄](warm/stalls.json) · [處理及驗收](warm/SPEC.md)

定案在載入時先畫一次同一組實體轉向牌，進入比賽前恢復原有 335 米顯示距離。晴天、夜雨和反跑另設獨立檢查，完整圈不讀取著色器原始碼。

## 同一部 Mac，全圈幀時間

WebKit 27.2，844 × 390 點，2532 × 1170 畫布，維持 4× MSAA。每種情況從起步到完成，取首個符合負載條件的完整圈。兩版皆以紅色 GT 及同一測試車手行駛。各時間欄以毫秒計。

| 情況 | 平均 FPS | 最慢 1% FPS | P95 | P99 | 最慢一幀 | 超過 50 ms 幀數 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 晴天 R28 | 60.00 | 46.96 | 19 | 21 | 25 | 0 |
| 晴天 R30 | 60.00 | 45.77 | 20 | 21 | 37 | 0 |
| 夜雨 R28 | 59.96 | 43.18 | 19 | 21 | 102 | 3 |
| 夜雨 R30 | 60.00 | 46.68 | 19 | 21 | 25 | 0 |

[逐圈設定、畫質與結果](test/laps.json) · [長幀位置及附近的負載](test/stalls.json)

兩種天氣均在設定預算內。單次比較無法判斷有穩定效能增益。數據屬 Mac 上模擬手機視窗的瀏覽器回呼時間。沒有量度實體 iPhone 的顯示輸出、指令延遲、電量或溫度。

[兩個候選版同一段時間](test/approach.json)由開跑後第 40 秒量至 54 秒，涵蓋路牌初次進入畫面的時刻。預載後晴天和夜雨最慢一幀均是 23 ms。兩個完整圈都沒有途中編譯或連結。夜雨首次測試中斷，沒有完賽資料，另見[負載樣本及重新量度](warm/SPEC.md)。
