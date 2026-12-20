# Touge Run　現況與獨立審核

**R0 • 2026-12-19 • Web 版 abed0f64**　[證據目錄](../../../evidence/web/evolution-20261219/baseline/)　[原有規格](../SPEC-M0-001.md)

## 審核邊界

主要體驗係 iPhone 橫屏、追車視角、手指同時控制油門同轉向。平台係 Godot 4.7.2 Compatibility 單執行緒 WebGL 2，物理 60 Hz。工作機係 Apple M6、16 GB、macOS 27.2.1。瀏覽器用 Playwright 1.65.1 全新隔離環境。程式驅動嘅鍵盤同多點觸控測試、固定車速嘅 Godot 測試、自動駕駛同真人經驗分開記錄。未用真機或真人試玩嘅項目唔做推論。

### 確認版本先行

| 樣本 | 識別及用途 |
| --- | --- |
| 正式站 | [abed0f64 清單](../../../evidence/web/evolution-20261219/baseline/BUILD_MANIFEST.json)，2026-12-19 03:36:43 UTC。46 份公開資源逐一驗 SHA-256，另按版本路徑還原 vercel.json 並核對，連同 SHA256SUMS 及 manifest 封存。在 127.0.0.1 以相同檔案測試。 |
| 原有工作樹 | HEAD dcc33b80 加既存修改，開始前 git status 有 159 行。還原檔含 651 份源碼、素材、測試、工具、文件、授權和匯出所需比較檔。排除 Git 內部資料、憑證、個人遊戲資料、引擎快取及歷史產物。 |
| 本機 build/web | 12 月 2 日舊版 2aea9848，保留原狀，唔用作對照。11 月嘅 STATUS、SPEC_REGISTER 同 MASTER_PLAN 草稿亦無法代表今日功能。 |

有 14 條基本路線、7 個延長版本、正反方向、8 款車、計時、鬼車、分段及單彎練習、甩尾、車流、對戰、追逐、每日拉力、駕照同盃賽。優先看呢啲內容點樣串成「再跑快一個彎」嘅循環。原有 [素材清單](../../../licenses/LICENSE_LEDGER.md) 包括改裝車身、樹木、天空、引擎及輪胎錄音。繼續顯示署名及保留 CREDITS.txt，今輪唔引入第三方美術或音樂。

## 實際遊玩

- [首次進入及操作錄影](../../../evidence/web/evolution-20261219/baseline/play/first.webm) 由首頁揀快速試玩。冷啟同錄影同時進行，遊戲開始後用實際油門、方向、手掣、暫停及重設鍵，無內建領航。開場時鐘 0.16 秒，起步文字遮住路中心。試玩初始控制係轉向 3、煞車 0、甩尾輔助開啟。
- [按鍵與遙測](../../../evidence/web/evolution-20261219/baseline/play/first.json) 右轉加手掣約 380 毫秒，甩尾樣本為 79.15 km/h、側滑 −10.05°。約 1.4 秒後轉向已鬆、油門仍然踩住，右邊近欄，速度樣本 33.74 km/h，計數 10，之後 11。此為一段接觸，計數並唔代表 11 次獨立重撞。遙測間隔同截圖時刻有差異。
- [完整首圈結算](../../../evidence/web/evolution-20261219/baseline/laps/day-finish.jpg) 完成三段，內建領航流程正確標示不記錄。不可用此畫面推斷有效圈嘅個人成績或練習按鈕。
- [手感校準紀錄](../../../evidence/web/rail-20261219/README.md) 曾經修正單幀輕擦，今輪要另外分辨鬆方向後反覆觸碰、真正頂欄同重撞。舊紀錄只作交叉參考。

## 成熟產品對照

| 參考 | 可以驗證嘅設計原則 | 用喺本作嘅判斷 |
| --- | --- | --- |
| [Gran Turismo 7 • Circuit Experience](https://www.gran-turismo.com/hk/gt7/manual/worldcircuit/04) | 局部練習可以接返完整一圈，目標清楚 | 失手之後應知道邊一彎、點改善同練完點返到完整一圈。 |
| [GRID Autosport • 手機操作](https://www.feralinteractive.com/en/faqs/gridautosport/latest/ios/) | 觸控方式同輔助選擇照顧唔同手勢 | 先讓玩家明白輔助強度，再保留自行微調同左手配置。 |
| [Forza Motorsport • 聲音提示](https://news.xbox.com/en-us/2023/04/27/forza-motorsport-accessibility-features-blind-driving/amp/) | 用可以區分嘅聲音傳達路況及事件 | 同一段碰擦只應有一次合理撞擊音，重要動作有節奏、有強弱。 |
| [Forza Horizon 5 • 天空與天氣](https://forza.net/news/forza-horizon-5-road-to-mexico-june-update) | 天色、天氣同全場受光需要互相呼應 | 車身、路面、護欄及遠景須共享光向同遮蔽，從正常車尾鏡頭驗收。 |

以上係設計研究，無取用參考作品素材，亦無聲稱兩平台有同等硬件表現。

## 客觀數據與可比條件

日間山道 TRK-01 同雨夜市區 TRK-04 交錯，各跑兩個完整計時圈。同一 Mac WebKit、全新隔離頁面、844 × 390 CSS、DPR 3、2532 × 1170 canvas、CONCEPT GT、同一條內建領航路線、無鬼車、同一個 loopback HTTP 伺服器。錄影、讀像素及聲音採樣獨立執行。全圈由 GO 後首次 RUNNING 至 FINISHED，保留所有相鄰 requestAnimationFrame 間隔。首次及第二次載入都計入報告，唔視為保證冷、熱快取。

| Run | 路線 | 計時 ms | 平均 FPS | 1% low FPS | 平均 ms | P95 ms | P99 ms | 最大 ms | >33.33 | >50 | 最大抽樣 draw calls | 最大抽樣 primitives | 導航至 RUNNING ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| baseline/day | TRK-01 | 82634 | 60 | 48.88 | 16.67 | 19 | 20 | 25 | 0 | 0 | 257 | 276101 | 5919 |
| baseline/night | TRK-04 | 77636 | 60 | 50.32 | 16.67 | 18 | 19 | 21 | 0 | 0 | 281 | 455859 | 10279 |
| baseline/day2 | TRK-01 | 82646 | 59.99 | 48.4 | 16.67 | 19 | 19 | 37 | 1 | 0 | 257 | 276101 | 5783 |
| baseline/night2 | TRK-04 | 77635 | 60 | 51.09 | 16.67 | 18 | 19 | 22 | 0 | 0 | 281 | 455859 | 8087 |

平均 FPS 用 1000 除以平均幀時間。1% low 用 1000 除以最慢向上取整 1% 幀嘅平均時間。P95、P99 取 nearest rank。draw calls 同 primitives 來自遊戲引擎約每秒抽樣，未量到各幀 GPU 毫秒。四圈都維持原本手機 3D 比例 0.5573、FX 開、無 MSAA、glow 或即時陰影，GO 後無額外 WebGL shader compile 或 link。全程資料見 [laps](../../../evidence/web/evolution-20261219/baseline/laps)。導航時間包括 3 秒倒數，受匯入、下載同瀏覽器快取影響。實機觸控至亮屏、耗電、長時熱降頻、GPU 使用率同中低階裝置表現均係 UNVERIFIED。

## 獨立審查範圍

R0 由獨立 sol_reviewer 讀原始碼、數據及實際截圖，結果 Needs fix。優先問題係放開漂移後重複碰欄、載入期間黑底配小字，以及需要完整有效圈、重開同存檔失敗重試證據。審查者無另行執行遊戲。下文分數係製作端主觀評估，唔代表獨立審查者、人類試玩組或實機評分。

## 有效圈、聽感與操作觀察

- [玩家輸入圈](../../../evidence/web/evolution-20261219/baseline/player/valid-finish.jpg) 用 Chromium Metal 按 4 Hz 左右嘅公開遙測導引實際觸屏搖桿同鍵盤油門、煞車。無自動駕駛、無搬車或改存檔。89.497 秒，1 次碰欄，0 重置，三段 28.916／32.615／27.966。重開讀返 89,497 ms 同 895 個個人鬼車樣本。銀牌門檻 88.937，最有用嘅資訊係欠 0.560 秒，結果畫面先列對配速車 +7.148 秒。呢圈證明儲存路徑可用，唔足以估計真人難度。
- [觸控到畫面代理量度](../../../evidence/web/evolution-20261219/baseline/input-metal/input.json) 以 Chromium Metal 量 10 次 touchstart 至 WebGL 油門綠色按下回饋，10/10，中位 19.45 ms，範圍 10.5–22.5 ms。另同步油門 1 + 轉向 0.477，鬆手兩者都歸零。讀像素本身會同步 GPU，唔包括手指和 LCD 掃描。同一 5.567 秒觀察主 renderer CPU 增量 1.640 秒，RSS 501312 → 294544 KiB，GPU 進程 CPU 增量 1.171 秒，RSS 206544 → 106160 KiB。呢啲係進程快照，唔係 GPU 使用率或遊戲記憶體峰值。早一輪 [軟體渲染試驗](../../../evidence/web/evolution-20261219/baseline/inputs/) 獨立保留，唔用作計時基準。
- [海岸公路原始聲軌](../../../evidence/web/evolution-20261219/baseline/audio/game.wav) 由遊戲 Web Audio 混音擷取，48 kHz 擷取、24 kHz 單聲道聆聽檔，油門轉速同胎聲可辨。擦欄段連環短促噪音，事件計數升至 9。峰值 0.666，硬削波樣本 0。無取用咪高峰或其他應用。手機喇叭、藍牙、長時間音樂疲勞 UNVERIFIED。
- [還原演練](../../../evidence/web/evolution-20261219/baseline/restore.log) 兩個封存檔解到空目錄，核對全部雜湊，保留原有未提交修改。實驗使用新瀏覽器隔離儲存。無讀寫 Penny 正式遊戲存檔。

## 16 項主觀評估

只評本次可見部分。90–100 可作同類標竿，80–89 達熟練產品水平，70–79 主要流程成形，60–69 要改善，60 以下有明顯阻力。S1 直接破壞操控、可信度或資料，S2 高頻體驗，S3 次要或低頻。表內路徑由 [baseline](../../../evidence/web/evolution-20261219/baseline/) 起計。分數係有證據嘅設計判斷，唔按測試數、FPS 換分，亦唔等同市場調查。

| 項目 | 分數 | 證據及現況 | 與成熟產品嘅差距 · 改善方向 | 級別 |
|---|---:|---|---|---|
| 01 核心循環 | 73 | player/valid-finish.jpg，三段、獎牌、重跑均可達 | 新手欠目標幾多要心算。顯示下一牌差距，接到具體練習 | S2 |
| 02 操控 | 54 | play/first.json，放手後仍有 10–11 次接觸計數，input-metal/input.json 已排除測試中黏鍵 | 正常漂移出彎容易似被拉住。拆開接觸、重撞、持續施壓 | S1 |
| 03 策略深度 | 68 | player/finish.json 有各段耗時，modes/attack-9600.jpg 有連段目標 | 最長一段未必最失手。區分真實參考差距同首次建議 | S2 |
| 04 關卡節奏 | 75 | day、night 完圈，modes/rally-10500.jpg 雪地收油提示有效 | 由直路切入彎道要更早掌握下一個決策，保留變化，改善讀路 | S2 |
| 05 美術一致性 | 66 | play/home.jpg 對 scenes/straight.jpg，主頁車身同實駕細節落差 | 同一輛車嘅材質輪廓、儀表同發車視覺要連貫 | S2 |
| 06 模型、材質、動畫 | 57 | scenes/straight、coupe、hatch，後窗近黑、車尾缺乏層次，play/first.webm 可見車身俯仰 | 追車距離先讀得出漆、玻璃、車燈、啞黑擴散器。先修玩家車，再查其他車種 | S2 |
| 07 光影、粒子、渲染 | 65 | scenes/wet 夜雨路面反射強，tunnel 有頂燈，straight 護欄光暗接地弱 | 路面同車身對同一個光源及遮蔽要有方向性回應，保留良好雨夜 | S2 |
| 08 環境層次 | 72 | scenes/forest、summit、downtown，遠山同霧景可辨，近端硬邊重複 | 補近端遮蔽同路肩節奏，避免加密樹或用霧掩蓋路線 | S2 |
| 09 UI 與可讀性 | 55 | play/go、cruise、modes/settings，起跑遮路、速度細、轉速錶大，設定同權重 | 目光先讀道路與速度，輔助同清除紀錄分層，保留按區 | S2 |
| 10 音效及回饋 | 58 | audio/game.wav、mix.json，擦碰密集、引擎升頻清楚 | 分級碰撞、避免同段重播，保留重擊與輪胎訊息。音樂質素 UNVERIFIED | S2 |
| 11 對手與交通 | 66 | modes/duel.json 三個樣本距離均 −2 m，duel-5800.jpg 並排。traffic.json 7 車、有一次接觸同超越 | 在後側盲區只得時間差，難辨左右。先驗證接近、會車及讓位，再改決策 | S2 |
| 12 難度 | 61 | modes/settings.jpg 新人 3/0、series.jpg 首關零撞欄，player/finish.json 碰欄 1 | 首關對擦碰敏感。讓新手易於揀選 5/5，保留零輔助選擇；真人完賽率 UNVERIFIED | S2 |
| 13 內容與重玩 | 77 | modes/mode、series、rally、attack，個人鬼車可重載 | 已有足夠種類，欠一次清楚嘅「揀目標→練→重跑」 | S2 |
| 14 流暢度與穩定性 | 81 | 四圈無掉出，比較表另列；載入有黑畫面等候 | 只評 Mac 模擬環境。需保住尾幀及載入感受，真機功耗、長時間幀率 UNVERIFIED | S1 真機待驗 |
| 15 初次體驗 | 51 | play/start.jpg，5.907 秒樣本正顯示黑底細字；go.jpg、pause.jpg | 首次等候期間應認得路線同操作，發車應保留可見行車線 | S2 |
| 16 產品完整度 | 65 | 主頁、選項、賽事、結算有齊，儲存成功有證據 | 欠錯誤恢復、手機可讀性同連貫練習驗收。提供可直接重玩嘅候選版本 | S2 |

結論係先修正碰欄及回饋，然後處理每秒都見到嘅車尾、路面及儀表，最後令單圈結果成為下一次練習嘅起點。保留原有內容量，唔以新增賽道數代替處理體驗落差。見 [升級計劃](MASTER_UPGRADE_PLAN.md)。

## 補充審核 · 出彎回報同重玩

12 月 19 日新增目標。原版 TRK‑01 [有效圈彎速抽樣](../../../evidence/web/evolution-20261219/baseline/player/turns.json)首彎由 89.5 到 91.45 km/h，第二彎由 72.73 到 74.01 km/h，兩者零碰撞。相對地首個 180 度髮夾有碰撞。約每 0.26 秒一個樣本，唔用佢推斷每個物理幀。原版 [第一個出彎](../../../evidence/web/evolution-20261219/baseline/experience/pass-7950.jpg)只見下一段輔助線。甩尾已有分數同倍數，果斷收軚或守住走線無即時回應。乾地、雨地橋底、隧道內引擎同風聲只由轉速、車速等控制，未對遮蔽作反應。新增再玩動機主觀評估時須分開「有目標」同「真人留存」。

| 官方參考 | 可核實設計 | 本作取捨 |
|---|---|---|
| [Forza 2026 年度回顧](https://forza.net/news/forza-year-in-review-2026) | 對準指定區域甩尾，把正確位置與回報相連 | 用現有道路曲率、通過路段、抓地和離欄作判斷，保留多種走線，唔畫一排浮空道具 |
| [Forza Horizon 6 生涯](https://forza.net/news/forza-horizon-6-progression) · [12 月活動](https://forza.net/news/forza-horizon-6-series-8) | 多種駕駛偏好各有進展，同一主題有計時和甩尾玩法 | 個人最佳時間以外加連續好彎、再練同一彎、可比較嘅個人進度。已有每日拉力，避免再開空泛活動頁 |
| [Forza 聲音及視野](https://support.forza.net/hc/en-us/articles/48409181275539-Forza-Horizon-6-FAQ) | 重新處理車聲、路面互動及空間聲響，另有盲點提示 | 用輪胎負荷、濕地和隧道入口改變聲底，獨立檢驗引擎可聽度；側後方留給 R5 |
| [Rockstar 2026 年 2 月 GTA Online 甩尾活動](https://www.rockstargames.com/intl/newswire/article/o39k8ka94348a9/add-drift-tuning-to-select-new-vehicles-including-the-brand-new-shitzu) | 漂移賽、適用車種、活動同車聚聲望互相連繫 | 每個賽道方向及車種有獨立目標，記錄有駕駛意義嘅成績，不設貨幣或付費機制 |

參考用途只限設計研究，無第三方遊戲美術、音訊、地圖或程式移植。無下載量、活躍人數或本作留存推論。

### R5f · 朋友之間嘅重玩動機

[原版正式計時](../../../evidence/web/evolution-20261219/baseline/player/valid-finish.jpg)及 [R4 最佳圈](../../../evidence/web/evolution-20261219/r4a/player/valid-finish.jpg) 完成後可以練習、再跑或換場，無法由同一路線同天氣直接叫朋友挑戰。現有每日拉力只比距離，線上對戰需要同時到場。呢個差距可以用現有 Web 分享對話框同賽道連結處理。頭先量度到嘅對戰終點停頓單獨處理，唔引入排行榜、上載玩家資料或第三方登入。是否會因此有更多朋友一齊玩仍然未驗證。

## R6s · 車型辨認延伸到聽感

雙畫面行駛實拍完成後聆聽 V8、白車換段及銀車雨夜，聲線仍然過度相似。CarFx 的三個轉速層八架車都使用 engine_low、engine_mid、engine，回放倍率只睇轉速，車型完全冇進入選音。車輛性能導致轉速變化，唔等於音色有分別。由 R6s 原始聲音資源量度，錄音低、中兩層最強頻率 43.4、87.2 Hz，原合成上層為 60 Hz。當前出彎音階、轉檔切油、護欄、胎聲及隧道反射繼續保留。新一輪只處理自家六架車引擎，仍未有車迷對音色嘅主觀驗收。

## EVO 1 結果重評 · 遊戲 88665a51

**SELF-REVIEW**　以同一套十六項標準，重新睇完整流程。每行左邊係開工時嘅正式版，右邊係製作端對新版嘅主觀評估。無邀請玩家盲測。中途某些輪次集中評一個場景，呢度會將較弱嘅角度、模式同夜景一併考慮。數字唔係實機、留存率或車主評分。完整客觀時間另見[全圈數據](../../../evidence/web/evolution-20261219/release/performance.md)。

| 項目 | 前 → 後 | 新版可見變化同證據 | 未過關嘅地方 |
|---|---:|---|---|
| 01 核心循環 | 73 → 81 | [圈後結果](../../../evidence/web/evolution-20261219/release/migrate/updated-finish.jpg)連到練彎同再跑，能繼續追舊成績 | 欠新玩家完成第二場嘅實際比例 |
| 02 操控 | 54 → 74 | [左](../../../evidence/web/evolution-20261219/release/touch/left.json)及[右](../../../evidence/web/evolution-20261219/release/touch/right.json)三指鬆手後均可恢復，淺擦與硬撞感受分開 | 長時間頂欄仍有速度損失，真實握持、反應及喜好待驗 |
| 03 策略深度 | 68 → 75 | [分段](../../../evidence/web/evolution-20261219/release/receive/receive-finish.jpg)見到起段慢、尾兩段快，知道要練邊個彎 | 好友冇附分段時無法精確比較個別彎 |
| 04 關卡節奏 | 75 → 75 | [每週三場](../../../evidence/web/evolution-20261219/release/weekly/complete.jpg)換目標同路面。未改原有賽道長度或走線 | 個別長直路重覆感仍在 |
| 05 美術一致性 | 66 → 75 | [外觀](../../../evidence/web/evolution-20261219/release/direct/liner-bay.png)與[上路](../../../evidence/web/evolution-20261219/release/direct/liner-race.jpg)同一車款，儀表及結算有一致強調色 | 部分次級選單仍然偏密 |
| 06 模型及材質 | 57 → 75 | [開工時](../../../evidence/web/evolution-20261219/r7c/public-check/front.jpg)及[上次試作](../../../evidence/web/evolution-20261219/r7c/junction/front.jpg)兩組比較。車頭、輪距、車頂、玻璃及輪拱可辨識，前輪跟隨轉向 | 車廂細節較簡單，高反差幼邊會起鋸齒，雨夜深色輪圈仍難睇清。Owner 對新版外形評分 UNVERIFIED |
| 07 光影及粒子 | 65 → 74 | [日景](../../../evidence/web/evolution-20261219/r7c/scenes/straight.jpg)、[隧道](../../../evidence/web/evolution-20261219/r7c/scenes/tunnel.jpg)車肩同地面有方向層次，甩尾煙向後散 | [雨夜](../../../evidence/web/evolution-20261219/r7c/scenes/wet.jpg)變化較細，反射仍係近似效果 |
| 08 環境層次 | 72 → 74 | [樹蔭](../../../evidence/web/evolution-20261219/r7c/scenes/forest.jpg)及路邊光暗加深距離感 | 近景重覆樹叢、建築窗格仍然明顯 |
| 09 UI 及可讀性 | 55 → 77 | [起步](../../../evidence/web/evolution-20261219/release/ui/wide-go.jpg)保留路面，速度及波段易讀。[設定](../../../evidence/web/evolution-20261219/release/ui/saved-settings.jpg)分組 | 最細屏結果頁字多，真實拇指遮擋待驗 |
| 10 音效及回饋 | 58 → 77 | [每架車各聽兩段](../../../evidence/web/evolution-20261219/release/engine-comparison.m4a)。[漂移及連彎](../../../evidence/web/evolution-20261219/release/exits.mp4)有獨立成敗節奏 | 低轉仍有共同聲底。未重製配樂，手機喇叭、疲勞感 UNVERIFIED |
| 11 對手與交通 | 66 → 76 | [並排](../../../evidence/web/evolution-20261219/release/experience/duel-3650.jpg)同[車流](../../../evidence/web/evolution-20261219/release/experience/traffic-6870.jpg)增加方位提示及聲像 | 改善判讀。對手是否足夠聰明同耐玩未獲真人證實 |
| 12 難度 | 61 → 69 | [一鍵雙 5 後重開](../../../evidence/web/evolution-20261219/release/ui/saved-reopen.jpg)，唔覆寫原有偏好，輕微碰欄更易救返 | 未擅自降低獎牌要求。各級新手完賽率未知 |
| 13 內容與重玩 | 77 → 82 | [連段紀錄](../../../evidence/web/evolution-20261219/release/migrate/reload.json)、[週章](../../../evidence/web/evolution-20261219/release/weekly/complete.jpg)同[好友比時](../../../evidence/web/evolution-20261219/release/receive/receive-finish.jpg)提供唔同目標 | 目前為同週、兩個隔離瀏覽器測試，真人長期回訪 UNVERIFIED |
| 14 流暢度與穩定性 | 81 → 81 | 只評 Mac。對戰終點同[換車](../../../evidence/web/evolution-20261219/release/launch-ab/report.md)改善，首輪雨夜有一幀超時，整體分數保留 | 額外載入成本、不同裝置及持續發熱另驗 |
| 15 初次體驗 | 51 → 76 | [載入](../../../evidence/web/evolution-20261219/release/ui/wide-brief.jpg)有實際路線，[下載失敗](../../../evidence/web/evolution-20261219/release/ui/download-failure.jpg)可重試 | 實際網絡冷啟動未知 |
| 16 產品完整度 | 65 → 75 | [舊圈重開](../../../evidence/web/evolution-20261219/release/migrate/reload.jpg)、[完成練習](../../../evidence/web/evolution-20261219/release/migrate/practice-finish.jpg)、[完成三場](../../../evidence/web/evolution-20261219/release/weekly/complete.jpg)同車房切換有實測 | 仍欠實機、真人審美、連續數週回訪及真實分享確認 |

**下一個判斷點**　同一架車先睇無拉花側影、再睇行駛、最後睇暗位。若玩家仍然覺得車身唔自然，優先按具體車款調整玻璃高度、輪拱同肩線，保留原有驗收視角。唔以車房投射光或者大幅加亮雨夜代替修正車型。觸控手感、持續效能同手機揚聲器以 [iPhone 嘅實測步驟](../../IPHONE_TEST_CHECKLIST.md) 驗收。

## R8f · P2 再審

四種競賽逐圈對照，舊正式版結算前最後一秒最長 129–273 ms。R8f 對戰 24、追逐 33、守位 51、車流 28 ms。守位觸發調查，另一次長幀早喺 26.45 秒。四種模式首個時間閘均伴隨 16–20 次 WebGL 貼圖上載。實拍同功能另驗。量度時唔開錄影，保留該次完整數據。守位後一次系統取樣見十二核心工作機一分鐘負載超過三十。唔以後一次取樣倒推守位當時負載或造成長幀嘅唯一原因。

程式核對顯示普通計時嘅第一個分段重用 26 px 字型，對戰、追逐、守位及車流改用 34 px 大描邊字，首個閘先準備。車流嘅超車或碰撞另有風險。佢哋會覆寫分段標題同持續時間，又無處理舊嘅比較數字。計時板要保留累計時間，超車唔應該被當成另一個計時點。[第一次全場結果](../../../evidence/web/evolution-20261219/release/performance.md)及[後續工作機抽樣](../../../evidence/web/evolution-20261219/release/logs/during-profiles.csv)。

### R9a 重跑發現結算遺漏

[第一次有效成績](../../../evidence/web/evolution-20261219/gates/r9a/earned-27/finish.json) 93.163 秒，CP1 31.665 秒，CP2 64.981 秒。使用獨立瀏覽器正常觸控轉向、鍵盤油煞，重載同一網址後重跑 93.755 秒。[CP1](../../../evidence/web/evolution-20261219/gates/r9a/earned-27/defend-cp1.jpg) 及 [CP2](../../../evidence/web/evolution-20261219/gates/r9a/earned-27/defend-cp2.jpg) 累計差值 −1.900、−0.175 秒正確，但[結算](../../../evidence/web/evolution-20261219/gates/r9a/earned-27/defend-finish.jpg)寫未有對照。此情況只靠每次清空紀錄嘅無效領航圈睇唔到。既有終點畫法有三段時間，冇傳入舊成績，無從分辨最後兩段慢咗 1.725 同 0.767 秒。列作 G10b。

### R9b · 同場爭位同結算

[EVO 1 實拍重跑](../../../evidence/web/evolution-20261219/gates/r9b/earned.md) 顯示車流第一組兩閘累計相差 −1.525、+0.990 秒，分別對應賽後第一段 −1.525 同頭兩段總和 −1.525 + 2.515。第三段再慢 0.103 秒，最終慢 1.093 秒。衝線後計數未再增加。[一個新紀錄仍然輸畀對手](../../../evidence/web/evolution-20261219/gates/r9b/earned-duel/defend-finish.jpg) 仍對照舊成績，唔會出現全零差距。資料不足嘅紀錄維持留空。

沿用上次 16 項重評。作者主觀只將產品完整度 75 調整至 76，原因係重跑結果同過閘提示終於對得上。模型及材質 75、光影 74、操作 74 等其他評分保留，未獲真人試玩評分，唔以效能、截圖數目或程式碼規模代替手感同長玩意願。

### R10　車主指 AERO POD 似七人車，唔似賽車

確認款式係藍綠 07 號，唔改銀色 08 號。開工 [正式車](../../../evidence/web/evolution-20261219/baseline/fleet/pod-profile.jpg) 像一個連續拱形，輪拱連門框形成一片。R9b [試作正側](../../../evidence/web/evolution-20261219/r9/direct/pod-side.jpg) 變成 2.184 m 幾乎水平嘅車頂，1.51 m 高、雙側門同三截玻璃，車尾好重。[斜前](../../../evidence/web/evolution-20261219/r9/direct/pod-open.jpg) 嘅高大玻璃、白頂、細圓燈及直身棋盤條亦偏向旅行車。之前審核只證明同其他車分得開，未滿足玩家期望，撤回對 AERO POD 造型嘅接納。已保存 [車身與生成器](../../../evidence/web/evolution-20261219/r10/source-before/)。

### R10b · 05 號按 Penny 指定先對照實車再自家製作

原本保留嘅 [正面](../../../evidence/web/evolution-20261219/r9/direct/tofu-front.jpg)、[側面](../../../evidence/web/evolution-20261219/r9/direct/tofu-side.jpg) 同 [車尾](../../../evidence/web/evolution-20261219/r9/direct/tofu-rear.jpg) 有黑白分色同斜尾，但車頭完全收燈、冇下置霧燈，輪圈雪白，窗柱粗，尾燈直排色格同車牌留白。原殼用半透明度不足嘅平窗，煞車由車外額外幾塊着色面模擬，投影取完整車身。保留原有輪位、駕駛手感、車門自創字樣同五種顏色。新增規格只取代以往「TOFU HATCH 保持原網格」限制。原始場景同接駁程式收喺 [R10 起點](../../../evidence/web/evolution-20261219/r10/source-before/)。

### R10e、V24b　2026-12-20 正式版

已更新 [正式遊戲](https://touge-run-five.vercel.app/) 同 [靜態實拍頁](https://touge-run-five.vercel.app/compare.html#fleet-tofu-front)。實際服務版本 cbc0c86e，對應遊戲本體 fa916039。Git 仍為 dcc33b80 加既有工作樹，無提交或推送。正式上線按既有授權經驗證後進行，未使用工作目錄舊 build/web。

- 05 用 C++17 自建三門黑白車身、深色八輻、揭燈組、霧燈、牌照及隨車漆變換對比嘅原創門字。車房可活動，賽道升燈。07 改做低頂、有尾翼嘅雙側門斜背。對上次試作除呢兩款之外其他車包一致，銀色 08 保持不變。原有操控、紀錄同偏好仍沿用。[同角度及錄影](../../../evidence/web/evolution-20261219/r10/README.md)。
- [Web 測量](../../../evidence/web/evolution-20261219/r10/metrics.md) 以發行前同一遊戲本體跑完整圈。新增嘅相簿同影片只喺查看時載入。主場導航至起步中位變慢 149 ms。駐留記憶體測量會受次序影響，[倒序再試](../../../evidence/web/evolution-20261219/r10/reverse-window/README.md) renderer 實際佔用增 4.1%，GPU 進程增 2.3%。無以平均幀率推斷 iPhone 真機表現。
- [正式站讀回](../../../evidence/web/evolution-20261219/r10/live-report.md) 七款車顯示正確車位號碼，四個螢幕尺寸都可使用播放器。正式網址 93 個公開資源全部吻合，另有一份主機設定。實體 iPhone 暫時無法測試，T5 保留 UNVERIFIED，真人喜好未重評。
