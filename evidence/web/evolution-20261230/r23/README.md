# R23　東方彎、全圈影片及兩份實測研究

**PARTIAL PASS**　對照 R22 遊戲 09b47da0、首輪 ec8fa74e 及收窄夜間調光範圍後嘅 cc6d4adb。比較頁[東方彎](https://penny323mo.github.io/touge-run/mandarin.html)可切換九個位置及兩段行車影片。完整[規格及來源](SPEC.md)同[原始畫面資料表](recipe/sites.json)列出方向與時間。地圖位置同照片約束建築輪廓，立面細節係原創推算。

|角度|原公開版|修訂版|實際觀察|
|---|---|---|---|
|918 m|[舊](published/sweep-phone.png)|[新](final/sweep-phone.png)|酒店門廊、轉角店舖及斜向窗帶，路面前方強光面積收窄|
|彎心|[舊](published/mandarin-phone.png)|[新](final/mandarin-phone.png)|兩邊沿街比例有別，近處退台同樹池有空間|
|夜雨|[舊](published/rain-phone.png)|[新](final/rain-phone.png)|酒店亮區像素 2,860 → 298，住宅 2,222 → 121，固定窗口 RGB 三通道均 ≥180|
|髮夾夜景|[舊](published/hairpinNight-phone.png)|[新](final/hairpinNight-phone.png)|獨立審核發現初版誤傷全區。固定窗平均色值 108.55 → [48.94](release/hairpinNight-phone.png) → 108.57|

[36 組配對](test/compare-final.json)及[亮度覆核](test/night-mean.json)只量度影像差異。第二次獨立檢視確認髮夾回復，轉角調光保留，再由主作者覆驗乾淨包。其他 30 個內容包相同，澳門包由 8,854,560 增至 10,064,944 bytes，核心多 3,920 bytes。無新增隨機路況，沿用車身、速度、輔助、物理、選車、計分及存檔。

|WebKit 高畫質自動行車全圈|平均 FPS|1% low FPS|P95 / P99 ms|最慢 ms|超過 50 ms|
|---|---:|---:|---:|---:|---:|
|R22 晴|60|45.80|19 / 21|28|0|
|R23 晴|60|46.87|20 / 21|25|0|
|R22 夜雨|60|44.48|20 / 22|27|0|
|R23 夜雨|60|44.55|20 / 22|27|0|

[全圈](test/performance-final.log)、[幾何提交](test/terrain-final.json)、[起步](test/startup-final.json)同[連續影片](test/frames-final.json)分開驗證。第一次候選曾有單幀 52 ms，重測同修訂版均無再次出現。無足夠證據宣稱加速。原生[正逆跑](test/drives-night23.log)、[隔離重測](test/fresh-night23.log)、[回歸](test/regression-night23.log)、[玩家輸入試跑](player/updated-finish.json)及[重開讀檔](player/restored.json)保留各自範圍。玩家輸入試跑用初版，並非零碰撞。WebKit 電話模擬無法核實實體 iPhone 掃描、發熱、輸入延遲、音質同真人辨識。主觀分數 UNVERIFIED。

[原始全圈下載](https://penny323mo.github.io/touge-run/macau-gt.mp4)配[分段頁](https://penny323mo.github.io/touge-run/lap.html)。晴天黃昏，紅色 CONCEPT GT，ec8fa74e 連續瀏覽器錄影。計時 3:28.433，包含倒數及結算，全長 215.73 秒。自動示範，零碰撞，不入榜。保留[來源版本](film/capture-build.json)、[遙測](film/telemetry.json)、[編碼資料](film/media.json)及[下載驗證](test/download.json)。與現行遊戲版號分開標記。首版站點曾先行供下載。

[香港選線](../../../../docs/specs/hong-kong/README.md)與[八車及 GT 動力試驗](../../../../docs/specs/garage/README.md)獨立載入，無新增可玩路線或變更車速。WebKit、Chromium 驗證八線、130 幅圖含標誌、兩段直路各 4 組情況嘅速度、手機操作同八段影片跳播。見 [WebKit](bridge/studies/webkit.json)、[Chromium](bridge/studies/chromium.json) 及[播放結果](bridge/lap/webkit.json)。下一步係修正提示遮擋同追車視角下無法辨識嘅街廓。
