# 澳門髮夾彎　收窄中央分隔帶

改前為 58b7d08e 嘅遊戲內容（5d1b26fa），改後對應 c78f6f84。兩邊都由 Godot 載入賽事，使用同一套[攝影程式](recipe/hero.gd)、同一部紅色 GT、各組相同時間天氣、相同座標與焦距。八組 1584 × 880 圖都經雜湊及相機參數配對。例外角度的來源與暫時封路安排見[參照及尺寸假設](SPEC.md)。

|角度|之前|之後|
|---|---|---|
|從回頭位望入彎|![舊分隔島](before/TRK-15-day-clear-fwd-approach.png)|![較窄分隔帶](after/TRK-15-day-clear-fwd-approach.png)|
|正上方|![原回頭位](before/TRK-15-day-clear-fwd-plan.png)|![新回頭位](after/TRK-15-day-clear-fwd-plan.png)|
|4,584 米|![原入彎](before/TRK-15-day-clear-fwd-4584.png)|![入彎留有可行駛空間](after/TRK-15-day-clear-fwd-4584.png)|
|4,594 米|![原彎心](before/TRK-15-day-clear-fwd-4594.png)|![同一車位的黃線及欄頭](after/TRK-15-day-clear-fwd-4594.png)|
|逆跑，4,603 米|![逆跑原路](before/TRK-15-day-clear-rev-4603.png)|![逆跑新彎](after/TRK-15-day-clear-rev-4603.png)|
|逆跑夜雨，4,603 米|![夜雨舊彎](before/TRK-15-night-rain-rev-4603.png)|![夜雨新彎](after/TRK-15-night-rain-rev-4603.png)|

兩臂間嘅空隙由 7.35 收到 1.48 米。入口斷面 7.00 → 10.62 米，出口 7.01 → 9.28 米，彎前仍有 7 米窄位。外側行車線及賽道原有長度不變。黃線在同一個地面平面按圓弧繪畫，鋼欄、網架、路面同物理碰撞一起移。燈柱不佔用中央路面。反向可看[晴天](after/TRK-15-day-clear-rev-4603.png)及[夜雨](after/TRK-15-night-rain-rev-4603.png)。圖中窄位尺寸按賽日照片估計，周邊建築和臨時設施仍有簡化，沒有毫米級測繪。

## 驗收

- [舊斷面](before/geometry.log)及[新斷面](after/geometry.log)有兩邊護欄、正反向重合、路幅、投影及彎位回折檢查。新碰撞網格另測 1,088 條射線，每方向 38 個切面可穿過舊欄位。
- [入彎實跑測試](../../../../tests/integration/drive_melco.gd)關閉轉向及減速輔助，放車到指定入彎位置及初速後只提供方向及油門制動輸入。用車身尺寸計算矩形四角及邊中點相對兩邊護欄的有向距離。相同控制策略在[舊版](before/entry.log)撞欄，正反均無法踏出原來路幅。舊版的 inf 即沒有合資格速度樣本。[新版](after/entry.log)正跑約 9.33 米、逆跑 5.53 米整車超出舊欄，兩次最低 31.3 km/h，車身最少各有約 0.62 米、0.99 米空隙，均回到主線，零碰撞、零重設。數字屬固定步長遊戲測試。
- [完整圈](after/lap.log)兩部車正反各行一圈，賽果有效，保留分段，零碰撞及重設。以上不代替實體手機測試。

[正跑實際駕駛畫面](after/melco-fwd.png)　[逆跑夜間畫面](after/melco-rev.png)　[渲染實測](after/entry-gl.log)

這兩幅是有 HUD 的分段試車。為測試入彎，車輛直接擺到約 4.5 公里處，計時器由零開始。畫面上的配速差沒有全圈意義。攝影時暫停一幀，量距與固定步長相差約 0.15 米，以無截圖的固定步長結果判定。


[乾淨版本碰撞檢查](../r31/test/check_guia_melco-c78f6f84.log) · [正逆向貼彎試駕](../r31/test/drive_melco-c78f6f84.log) · [兩車四圈](../r31/test/run_guia-c78f6f84.log) · [完整相機及雜湊核對](pairs.json)

實際改動係將行車面伸向原本過闊嘅分隔島。最窄處仍然保留 7 米，原來中線、彎頂位置、高程和總圈長不變。現場照只作比例參考，分隔帶同兩側數字係遊戲量度值，並非官方逐點測繪。
