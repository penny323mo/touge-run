# R42　尖東海旁嘅街道比例

起步、永安廣場同帝國中心外，讓玩家一眼讀到車速、路旁行人同建築物嘅比例，留出乾淨嘅賽道視線。

## 先睇行車

[25 秒原生對照影片](film/Harbour.mp4) · [15 秒網頁雨夜對照](film/HarbourNight.mp4)

|原生片位置|觀察位置|同機位對照|
|---|---|---|
|0–5 秒|起步後見到櫥窗外嘅行人。留意櫥窗模特兒同街上行人嘅分別。|[改前](before/TRK-16-day-clear-fwd-25.png) · [改後](after/TRK-16-day-clear-fwd-25.png)|
|5–10 秒|離開梳士巴利道地道，左邊係永安廣場，右邊望到巴士車頭。|[改前](before/TRK-16-day-clear-fwd-481.png) · [改後](after/TRK-16-day-clear-fwd-481.png)|
|10–15 秒|同一路段重新由起點低速行駛，控制器限約 30 km/h，睇手臂、落腳同座位。|[改前](film/kerb-a/0075.png) · [改後](film/kerb-b/0075.png)|
|15–20 秒|雨夜經過帝國中心。近路面保留行車提示，遠處人物會受路燈、樹木同防撞牆遮擋。|[改前](before/TRK-16-night-rain-fwd-728.png) · [改後](after/TRK-16-night-rain-fwd-728.png)|
|20–25 秒|反向由海旁望返地道，可見車尾同道路嘅相對位置。|[改前](before/TRK-16-day-clear-rev-529.png) · [改後](after/TRK-16-day-clear-rev-529.png)|

[站位投影](transit-views.json) · [錄影試次](iterations/web.json)。29 個定點之中 24 對 PNG 有差異。其餘五景逐個像素相同，分別係晴天正向 45 米同逆向 25、45、462、481 米。報告只按鏡頭裏面見到嘅物件判定。網頁片第一輪錄製檢查將時間變數誤用作起步位置，已訂正。第二次第一個候選定位畫面有 534 毫秒不確定性，超過 300 毫秒門檻。影片採用重新錄製並通過相同時間檢查嘅完整兩次行駛。

## 手機移動畫面

[12 秒正常車速，頭六秒晴天，後六秒雨夜](motion/Promenade.mp4) · [夜間更新前](motion/rain-a-201.png) · [夜間更新後](motion/rain-b-201.png) · [晴天更新前](motion/day-a-201.png) · [晴天更新後](motion/day-b-201.png)。

第一版原生幾何測試合格，但喺 [雨夜行駛](iterations/first/film/HarbourNight.mp4) 中，巴士駛出畫面之後，好難認出對面海旁行人。呢一版喺手機視覺覆核被退回。[第一次引擎紀錄](iterations/first/tests/native/summary.json) 與 [首輪觸控行駛](iterations/first/tests/drive/) 獨立保留。當時 WebKit 雨夜開車前等咗 15.643 秒。未確認同外置碟事件有關。

[6 秒海旁行車對照](motion/Coats.mp4) 保留兩次實跑，頂部係早期試作 `18da36cb`，底部係 `77cf8a2a`。兩者已經有雨傘。上面嗰組隔得遠，肩膀以下同身後嘅暗位幾乎連成一片。下面嗰組用防雨衣料、獨立褲腳同傘柄分清輪廓，腳下有路燈反光，兩組人沿兩條實測步道自然交接。晴天仍見背包同雙臂擺動。十人中調動兩人到海旁，沿用身高、步速同賽事鏡頭，唔會因車速而突然行快幾步。對照可睇 [早期](motion/previous-294.png) 同 [今次](motion/candidate-294.png)。

上一個乾淨匯出版 [`1fffe44c`](iterations/walkway/tandem/interval.json) 兩人清楚入鏡只有 516.646 毫秒。試過改雨衣、路燈反光同橫向距離後，單靠一組行人仍然未達標。今次獨立覆核由第 287 格睇到第 349 格，用原始畫格嘅時間戳計算，冇用影片幀率推算。

| 同時清楚見到嘅人同雨傘 | 首尾畫格 | 時間 |
|---|---|---:|
| 青色衫同粉紅色衫 | [307](motion/interval/frame0307.png) 至 [329](motion/interval/frame0329.png) | 366.652 ms |
| 紅傘同淺色傘 | [327](motion/interval/frame0327.png) 至 [344](motion/interval/frame0344.png) | 283.322 ms |
| 四人可見 | 327 至 329 | 33.332 ms |
| 至少兩人可見，中間冇斷 | 307 至 344 | **616.642 ms** |

兩對人重疊時間只計一次。每一對單獨可見時間均少過 600 毫秒，連續交接僅多出 16.642 毫秒。入鏡初段人物仍細，到 [345](motion/interval/frame0345.png) 右邊已經切到雨傘。呢次門檻只針對 [844 × 390 原始畫格](motion/interval/interval.json)，未有實體手機體感評分。

追加嘅短片用 Chromium 直接擷取 844 × 390 嘅瀏覽器合成畫格，畫布 1688 × 780，來源係正常速度嘅非排名自動駕駛。由賽道 400 米起步，每次取比賽時間約 2.25 至 8.25 秒。用遙測更新前後嘅時間中點對齊，再揀最接近嘅原始畫格。唔做補畫、局部增光或放大。輸出每秒 60 格，抽樣時可能重用同一格。配對係近似同步，細微距離差可睇原始計時器。保留來源幀雜湊、抽樣次序、同步誤差及每組八張原圖。錄影片段唔用嚟計效能。

## 改動根據

實際試過 [SF Racing](https://sf-racing-sigma.vercel.app/m/lite12/) 嘅 Baker Street 後，揀咗行人、路旁車輛兩個比例參照。尖東係封閉賽道，人物同行車路分開。活動只設喺三個行車可見區，角色、步態、衣着同車輛全部自行製作。參考遊戲嘅程式、美術同錄像均無加入。

[運輸署 HK1 通告](https://www.td.gov.hk/filemanager/tc/content_13/TOK/YTM/2024/ta_new_route_hk1_20240921_tc.pdf) 第 16 站喺梳士巴利道永安廣場對面，往尖沙咀碼頭方向。用測量路壆同地面標記定位一架停站嘅三軸開篷雙層巴士。站點係實景參考，塗裝、乘客區同停泊姿態係創作。呢度冇增加可撞車輛、行人任務或額外計分。

- 七條行走線、十個人，晴天人形連投影共 5,560 個三角面，落雨加埋雨具共 5,600 個。抽查身體中心與賽道路邊最近 2.159 米，與靜態物件最近 1.095 米。以 60 Hz 檢查兩向共 119,782 個落地鞋底頂點，貼地修正前後最大垂直誤差 15.008 → 1.866 毫米。呢個係幾何測試，視覺效果另睇影片。
- 巴士連影合共 5,869 個三角面。車身距路壆 23.7 厘米，距標記外緣 25.9 厘米。場景實測七個近處樹冠同車身嘅保守間距至少 1.50 米。[試作返工紀錄](iterations/prototypes.json) 保留倒轉嘅路線牌和過光嘅雨夜車身。[修正後逆向雨夜](after/TRK-16-night-rain-rev-542.png) 可見車燈照賽道，停車側面仍有暗部。

## 外置碟事件覆核

收到 1 月 2 日澳門時間 06:59 外置碟停止回應嘅報告。以 06:45–07:05 為覆核範圍，分開保留 [排除項目、重跑來源及結果](tests/recovery.json)。事故後先檢查工作樹及 Git 物件。09:32–09:33 完整 fsck 結束碼 0，只有 15 個 blob、14 個 commit 同 1 棵 tree 未被引用，全部保留。無法憑事後檢查推斷 06:59 當刻嘅 Git 狀態、磁碟健康或者事件成因。

- 舊有準備期 179 個主機樣本有 175 個 CPU 閒置率為零，67 個錄到換出。06:58:26–06:59:26 有 61 個場內系統讀數，但冇完賽紀錄，兩段全部排除。以相同 `f6b8f12a` 匯出重新跑 WebKit 27.2 晴天，110.599 秒到終點，平均 60.00、最慢 1% 47.22 FPS，P95/P99 為 19/20 ms，最高 24 ms。呢次係非排名自駕，唔計入下方版本比較。[重跑摘要](tests/recovery/replay/webkit/a1/summary.json) · [終點](tests/recovery/replay/webkit/a1/harbour-finish.jpg)
- 原本對照版本 `f6b8f12a` 同 `47072cc4` 獨立重跑 17 項，包括四站出發、三種主頁版面、四站設定、八次油門煞車同兩瀏覽器 16 對定點。[115 份重跑檔案](tests/recovery/replayed/)保留原圖同記錄，逐項對照新舊雜湊，另驗證操作、位置、畫質、版本同完成狀態。移動量、雨滴同時間可以有差異。
- [第二版網頁片](tests/recovery/Promenade.mp4) 重新錄製及編碼。九張取樣另行擷取，當中兩條母片喺覆核時段之前已完成，沿用已核對嘅來源。兩張跨工作目錄嘅海旁預覽按畫面時計由新錄影重取，相差各 2 毫秒。三份澳門測繪檢查重做，雜湊相同。本文最上方係最終版本重新錄製嘅影片。
- 同一時間只安排一個本項目測試、錄影或建置。偵測到其他工作時，固定步長嘅離線檢查可以暫停讓路。受打斷嘅計時行駛同錄影不採用。監測以取樣為準，無法證明其他軟件從未同時啟動。WebKit 使用系統代啟嘅輔助程序，個別背景程序歸屬未能逐一證實。

## 比較方法和測試範圍

此輪由 f6b8f12a 比較到 77cf8a2a。尖東內容包 +136,308 bytes。其他 41 個分包逐位元相同，共用主程式及索引有改動。 [遊戲版本](geometry/versions.json) · [打包差異](road/pack-diff.json) · [實作及驗收規格](../../../../docs/specs/hong-kong/HARBOUR_WALK.md)

兩版都由實際賽事場景擷取。原生 OpenGL 1584 × 732、四倍 MSAA、渲染比例 1、紅色 GT、車尾鏡頭。物理時鐘固定每秒 60 步，影片每秒取 30 幀。[29 組相片及 750 組影格核對](compare.json)包括車身、鏡頭、里程及原始檔案摘要。每段留代表性無損相片及原始紀錄，未列出嘅逐幀 PNG 不保留。無聲對照短片只作觀察，唔用片速推論流暢度。

[手機尺寸網頁短片](film/HarbourNight.mp4) 以兩次獨立開局錄到嘅遊戲畫面對齊，起步計時及影格會有差距。[時間對齊](film/anchors/alignment.json) · [WebKit、Chromium 定點比較](phone/pairs.json)。兩次定點嘅位置、方向、顯示畫質及賽事狀態配對，活動人物和雨滴時鐘可有差異。

引擎測試 465 項、打包測試 10 項、網頁檢查、正反向圖形場景、16 對手機尺寸畫面、四站選單及觸控、雙瀏覽器油門與煞車。 [引擎紀錄](tests/native/summary.json) · [場景驗證](geometry/verification.json) · [主頁](tests/home/) · [觸控](tests/touch/) · [兩版駕駛](tests/drive/)

## 尖東海旁全程駕駛

A 為 R41 網上版，B 為候選版。先後次序在兩組內對調。自動駕駛不寫入排名。每次從 GO 到 FINISHED 逐幀記錄，場景建立和預熱時間分開計。負載為整台測試機一秒取樣的 CPU 忙碌百分比，不是遊戲 CPU 或 GPU 佔用率。

[原始圈速和幀距](road/laps.json) · [開局階段](road/startup.json) · [首十秒和著色器檢查](road/start.json)

|瀏覽器及次序|版別|至起步 s|全程 s|平均 FPS|最慢 1% FPS|P95 ms|P99 ms|最長 ms|>50 ms 幀數|主機忙碌 %|畫質維持|門檻|
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
|WebKit 晴天 1|[A1](road/webkit/a1/harbour.json)|7.286|110.595|60.0|46.4|20|21|25|0|59.84|是|PASS|
|WebKit 晴天 2|[B1](road/webkit/b1/harbour.json)|7.177|110.597|60.0|45.64|20|21|26|0|56.21|是|PASS|
|WebKit 晴天 3|[B2](road/webkit/b2/harbour.json)|7.319|110.6|60.0|45.95|20|21|25|0|60.63|是|PASS|
|WebKit 晴天 4|[A2](road/webkit/a2/harbour.json)|7.053|110.599|60.0|45.33|20|21|26|0|55.43|是|PASS|
|Chromium 雨夜 1|[B1](road/chromium/b1/harbourWet.json)|8.05|110.683|60.0|48.87|18.8|19.9|21.7|0|54.23|是|PASS|
|Chromium 雨夜 2|[A1](road/chromium/a1/harbourWet.json)|7.956|110.699|60.0|49.09|18.8|19.8|22.6|0|58.77|是|PASS|
|Chromium 雨夜 3|[A2](road/chromium/a2/harbourWet.json)|7.882|110.699|60.0|48.27|18.8|20.1|23.1|0|63.55|是|PASS|
|Chromium 雨夜 4|[B2](road/chromium/b2/harbourWet.json)|7.884|110.706|60.0|49.28|18.7|19.7|22.1|0|54.61|是|PASS|

候選版共 4 圈， 4 圈維持畫質並達到預設幀距要求。全圈平均至少 57 FPS，最慢 1% 至少 40 FPS，P95 不高於 21 ms，P99 不高於 25 ms。
行駛期間記錄到的著色器連結次數為 0 。以上量度瀏覽器繪圖回調間隔，不能推算實體手機的螢幕輸出、觸控延時或發熱。

逐輪取中位數，依次列平均 FPS、最慢 1% FPS、P95、P99 毫秒。晴天 WebKit 60.0 / 45.87 / 20.0 / 21.0 → 60.0 / 45.8 / 20.0 / 21.0。雨夜 Chromium 60.0 / 48.68 / 18.8 / 19.95 → 60.0 / 49.08 / 18.75 / 19.8。候選版 4/4 次達到畫質及幀距門檻，行駛中編譯或連結 0 次。

未見超過 50 ms 嘅行車畫面。0 場出現主機負載警示，0 個樣本有配對負載差異標記。[逐圈比較](road/paired.json) · [負載紀錄](road/preflight.json) · [慢幀附近嘅主機活動](road/host_windows.json)。完整保留較慢樣本，唔宣稱加速。

## 覆核及限制

本輪代碼及抽樣畫面有獨立覆核。另一次視覺覆核逐格睇 287 至 349 格，確認兩組人喺邊界交接先有 616.642 ms。呢個數字唔代表一對人由頭到尾完全可見。獨立覆核無驗收跑分同整套事故重跑資料，事故資料嘅獨立覆核因額度限制未完成。全程駕駛比較、137 份重跑檔案、最終收錄以及公開站檢查均屬 SELF-REVIEW。末段監測只將已辨認嘅兩個殘留 WebKit 輔助程序，喺由系統代啟、已運作逾 26 小時、常駐記憶體各少於 12 MiB 嘅條件下，10 秒內首個最多 0.1% CPU 嘅孤立樣本視作背景活動。全程排除所有曾經中斷嘅行駛。

四對完整行車同雙瀏覽器觸控未見新增撞牆、行駛中編譯、降畫質或反覆卡頓。晴天最慢 1% FPS 中位數略跌約 0.07，唔宣稱效能提升。

原速經過海旁時兩組人交接嘅觀察餘量僅 16.642 毫秒。單一組唔夠 600 毫秒。實體 iPhone、發熱、玩家主觀感受同外置碟事件成因未驗證。

下一步會核對梳士巴利道地道進出時嘅天光、反射、路界同對手車燈。

## R42　GitHub Pages 公開驗收

[GitHub Pages 部署](https://github.com/penny323mo/touge-run/actions/runs/53285722095)已完成。[提交記錄](pages/remote-refs.txt)顯示 main 為 c35723d0，gh-pages 為 5127b96d。[遊戲清單](pages/manifest.json)對應 77cf8a2a。重新下載 [全部 514 個公開檔案](pages/http.json)，每項 SHA-256 同已驗收匯出一致。

[舊分頁換版實測](pages/handoff/handoff.json) · [換版後行車畫面](pages/handoff/moving-phone.png)　改版前已經打開嘅分頁喺部署後揀 TRK-16，保留上版引擎及內容包，入賽後實際開到 43.98 km/h。

|[新版由連結入賽](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-16&car=gt&time=day&weather=clear)|控制|開局秒數|油門後 km/h|煞車後 km/h|
|---|---|---:|---:|---:|
|[WebKit 晴天](pages/drive/webkit-day/result.json)|keyboard|12.987|[51.67](pages/drive/webkit-day/driving.png)|[0](pages/drive/webkit-day/braked.png)|
|[Chromium 晴天](pages/drive/chromium-day/result.json)|touch|11.751|[50.66](pages/drive/chromium-day/driving.png)|[0](pages/drive/chromium-day/braked.png)|
|[Chromium 雨夜](pages/drive/chromium-rain/result.json)|touch|12.841|[47.25](pages/drive/chromium-rain/driving.png)|[3.62](pages/drive/chromium-rain/braked.png)|
|[WebKit 雨夜](pages/drive/webkit-rain/result.json)|keyboard|14.059|[48.2](pages/drive/webkit-rain/driving.png)|[0](pages/drive/webkit-rain/braked.png)|

每場用隔離瀏覽器設定檔。開局時間包括網絡、載入與倒數，只量該次。數字只描述抽樣時刻，唔係最高車速。[從主頁揀賽道](pages/home/)四站均超過 40 km/h。[TRK-16 三次重開](pages/restart/results.json)由按掣到正式起步分別係 3.070、3.053、3.050 秒，包含倒數。[四站設定回歸](pages/touch/)各自驗證暫停、更改輔助線、繼續、再開、入賽和恢復原設定。公開站驗收由作者執行，實體 iPhone、發熱及主觀評分未驗。

[逐組執行紀錄](pages/runs.json)列出每次瀏覽器結束時間和輸出摘要。只收錄單獨完成、過程中無偵測到其他測試、建置或錄影、結束時無殘留測試瀏覽器嘅組別。首次香港兩站主頁測試遇到其他工作，中止後兩站重跑。晴天同雨夜開局樣本由 11.751 至 14.059 秒，主要係描述由開啟新連結到可以控制嘅等待時間。瀏覽器畫面係桌面機模擬手機尺寸。
