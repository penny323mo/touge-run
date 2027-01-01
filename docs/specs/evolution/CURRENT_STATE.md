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

## R11 開工紀錄　2026-12-24

本輪由 23eaf7d 開始，正式站 cbc0c86e。已對照站方清單同 94 個項目嘅校驗表。源碼可從呢個 commit 還原，發行檔獨立保留喺 [R10 發布包](../../../evidence/web/evolution-20261219/r10-film/b/web/)。下列評價係本輪 SELF-REVIEW，觀感分 0–100 只代表目前實拍觀察。無直接重驗嘅體驗唔沿用舊分。效能另外按完整圈計。

[騎向世界：台北](https://games.rusirugames.com/rideworld/) 實際由象山騎到信義，日頭由右前穿過樹隙，護欄同樹幹嘅影有相同斜率，過彎後反光由路肩掃過中線。入市區見到唔同高度嘅天際線、街樹、巴士站、近處交通、遠處逆光。曾見貼身超車提示，UI 仍然讓出路心。只比較即時遊戲，無取用對方程式或素材。未完成對方全程，無真機速度或玩家喜好對比。

[實際遊戲畫面](../../../evidence/web/evolution-20261224/r11/base/) 同 [手動油門、煞車、放開](../../../evidence/web/evolution-20261224/r11/base-drive/brake.json) 採舊發行包，WebKit 844×390、DPR 3。第一次同另一隻遊戲並行，等候 40 秒超時。保留首次報錯同另一次啟動紀錄，關閉參考遊戲後獨立完成 13 組定點及快速試玩，唔將並行測試當效能基準。

| 項目 | 開工分 | 觀察、差距、優先次序及決定 |
|---|---|---|
| 核心循環 | 75 | 快試入場、加速、甩尾、暫停、回正都成功。中，讓有車流嘅黃昏玩法更易搵 |
| 操控 | 78 | brake 59.41→29.13 km/h，放開後重新加速，無改物理需要。低，真機手感未驗 |
| 策略 | UNVERIFIED | 一次短試無法證實重玩深度。另驗車流超越判斷 |
| 賽道節奏 | 65 | 同一開場長直路兩旁重複，使距離不易估。高，加有比例嘅近景同地標 |
| 美術一致性 | 60 | summit、downtown 都偏紫紅，同街燈、車色爭對比。高，日照跟場景統一 |
| 模型及材質 | 69 | GT 玻璃有環境影，但街舖一排排磨砂色板。高，改善沿街建築 |
| 光影 | 55 | summit 天空缺雲層，手機無即時影，冠幅投影無樹幹細節。高，實際遮擋同斜光優先 |
| 空間層次 | 57 | straight 遠山同道路間缺乏中景尺度。高，加入有視差嘅山城輪廓 |
| UI | 76 | 倒數後可見下一彎同速度，新增提示必須避開計時。中 |
| 聽感 | UNVERIFIED | 本輪未做盲聽，保留既有聲音 |
| NPC | UNVERIFIED | 單人快試不能推斷車流體驗。補跑車流 |
| 平衡 | UNVERIFIED | 無真人難度資料，凍結速度、抓地、輔助同碰撞 |
| 重玩 | UNVERIFIED | 無留存資料。用可重試嘅乾淨超越目標驗功能 |
| 效能 | UNVERIFIED | 用逐幀紀錄評估，單張截圖唔作 FPS 證據 |
| 上手 | 73 | 首屏已有快速試玩，車流需要多次選擇。中，提供直接入口 |
| 整體完成度 | 65 | 濕地、隧道有可信光源，黃昏同晴天差距大。高，先拉近戶外場景質素 |

### R11f 車流近拍審核

新入口令普通車經常佔據主要視野。TRK-01 黃昏第 6.87、34.07 及 35.67 秒，兩次見到相同黃黑塗裝。原模型 Atlas 會忽略隨機車色，從車尾睇唔出減速，近處車輪一直冇轉，得接觸陰影。普通車目測 51 / 100，高優先度。缺少車速、輪胎、燈號及陰影之間嘅連動。證據 r11/trial-f/traffic/ 同 notes/traffic-cost-before.log。車流入口嘅手機 WebKit 劇本以預設試車手跑完 112.666 秒，2 次乾淨超越、7 次碰撞。只驗狀態機，唔代表新手。

### R11k　車流入線時機

黃昏 6.85 s 第一架車未過晒就擦碰。兩圈相同置中的機械駕駛都出現 7 次接觸、2 次乾淨超越，不能用作真人勝率。Proximity.FRONT 原本為盲區而設，車心喺前方 3 m 內先提示，一般追尾時兩個車心相距約 4.5 m 已接觸。直接打入日落車流嘅人未必熟悉收油同變線時機。需提前表示正在追近邊一架車，唔鼓勵盲目向某側閃避。

### R11o　終點出現假障礙

G11b 完圈實測衍生嘅問題，嚴重程度高。日間 TRK-01，進度 99.9% 嘅 [原畫面](../../../evidence/web/evolution-20261224/r11/candidate/player/valid-hits9.jpg) 中，終點線後幾架車呈一排停低並互相穿插，畫面出現紅色追近框。第二次 [98.9%](../../../evidence/web/evolution-20261224/r11/candidate/player/defend-hits10.jpg) 同 [行車線另一邊](../../../evidence/web/evolution-20261224/r11/candidate/tactics-2/valid-overtakes5.jpg) 亦出現。畫面嘅撞車訊息來自仍在場內嘅碰撞，唔將佢歸因於紅框。

原本街車行到路尾之前 30 m 就停低，玩家終點喺路尾之前 40 m。當較早到達嘅車相繼停喺同一個里程，車道橫距 1.4–1.65 m 小過車闊，會疊埋。時間差警報繼續將呢啲靜止車輛當成威脅。現行解法影響最後直路嘅判斷，發布前另作修正。

### R11p　最後半秒嘅判斷

0611aef1 實際重試，尾段無車陣，已駛出互動範圍嘅車亦無紅框。但 [進度 98.71%](../../../evidence/web/evolution-20261224/r11/release/player/defend-approach-985.jpg) 仍見一次黃色提示。預計追到前車要 1.71 s，實際再過 0.817 s 已完賽。下一次取樣嘅預測係 1.20 s，實際剩 0.550 s。[提示及計時](../../../evidence/web/evolution-20261224/r11/release/player/closing-trace.json) 同 [完場](../../../evidence/web/evolution-20261224/r11/release/player/defend-finish.json)。呢架前車本身當時仍然有機會同其他車接觸。G13 已經處理車陣，追近判斷本身亦應該知道仲有幾遠到旗。

### R11q　撞到另一圈嘅隱藏車

TRK-09 GRAND RING，重大操作問題。用 [原生三圈實跑](../../../evidence/web/evolution-20261224/r11/recipe/lap-traffic.gd) 同步記錄每次碰撞嘅車輛可見性、距離及所在里程。fbdd9676 正向 14 次接觸，10 次對象隱藏，逆向 15 次有 13 次隱藏。正向首宗 4.683 秒，兩車沿路里程相差 1,783.77 m，一圈長 1,779.81 m，空間距離只有 4.36 m。WebKit 用原有領航重現，4.649 s 仍行 126.59 km/h，到 4.916 s 車輛紀錄增至一次碰撞，速度降至 83.30 km/h。兩個取樣都無撞欄。畫面上面前嘅車仍然好遠。[瀏覽器原圖及實錄](../../../evidence/web/evolution-20261224/r11/ready/ring-auto/)。

多圈沿同一路徑疊放。舊邏輯已經將相對里程超過 280 m 嘅車隱藏，近距離接觸卻只比較世界座標。車身雖然無顯示，另一圈嘅影像位置會觸發撞擊、破壞連續超越同推車。此問題早於本輪終點修正存在。

### R11r　比較頁首次連線

第一版 f7634d00 喺 Chromium 打開橫屏時，舊版相片要等到第七個 JPG 請求，30 秒內拖動器仍未可用。[第一輪失敗](../../../evidence/web/evolution-20261224/r11/album-5/touch/qa.log) 同 [載入順序](../../../evidence/web/evolution-20261224/r11/qa/v33/before-http.log) 保留。41e34a23 讓兩張主圖排最前，慢線失敗亦有重試。[六種屏幕](../../../evidence/web/evolution-20261224/r11/album-6/album/qa.log) 同 [獨立審核](../../../evidence/web/evolution-20261224/r11/qa/review-5.md)。

### R11　f49ecbeb 實跑覆評 · SELF-REVIEW

評分係同一位製作者根據實際場面及交互作嘅主觀比較。分數只覆蓋可觀察部分。標為 UNVERIFIED 嘅項目缺乏相應玩家或硬件資料。真正幀時間、操作延遲及資源用量另看實測，無換算成總分。獨立審核員嘅結論只限各自驗證範圍。

| 項目 | 開工 → 今版 | 判斷依據及仍然存在嘅差距 |
|---|---|---|
| 核心循環 | 75 → 79 | [起步到衝線](../../../evidence/web/evolution-20261224/r11/notes/traffic-final.md) 可以按同一路線試唔同變線，重試後仍可追個人時間。較快街車仍會先過線 |
| 操控 | 78 → 78 | [實際煞車及再加速](../../../evidence/web/evolution-20261224/r11/notes/controls-local.md) 正常。沿用原本輪胎同轉向。環道移除隱藏車接觸，唔按單一缺陷重評手感 |
| 策略 | UNVERIFIED → 67 | [兩種走法](../../../evidence/web/evolution-20261224/r11/notes/traffic-final.md) 可以實際比較，進彎前有機會揀線。只驗一組預知車流嘅路線，難以證明長期變化 |
| 賽道節奏 | 65 → 70 | [連續行車](../../../evidence/web/evolution-20261224/r11/qa/final-pair/compare.mp4) 有電線、沿山護坡、城景出現作速度及路段參考。原有彎位、長直路長度無改 |
| 美術一致性 | 60 → 75 | [23 個位置](../../../evidence/web/evolution-20261224/r11/release-scenes.html) 日間、黃昏、雨夜分色清楚。雨夜街面較明亮，店舖結構仍有重複 |
| 模型及材質 | 69 → 74 | [近車](../../../evidence/web/evolution-20261224/r11/final/gridSaloon.jpg) 有車窗、輪圈、漆面同輪廓，[商店](../../../evidence/web/evolution-20261224/r11/final/showcase.jpg) 分開燈箱、玻璃同室內光。普通車子項 51 → 73，只有三款輪廓，無新增玩家車款 |
| 光影 | 55 → 77 | [山道逆光](../../../evidence/web/evolution-20261224/r11/final/summit.jpg) 樹冠、枝隙方向同路面一致，保留背光位置嘅線條。日夕各自係固定太陽角度，移動車輛用簡化影 |
| 空間層次 | 57 → 75 | [原本](../../../evidence/web/evolution-20261224/r11/base-extra/backroad.jpg) → [山城](../../../evidence/web/evolution-20261224/r11/final/backroad.jpg) 前景樹幹、電網同遠方高樓有速度差。遠景係輪廓，唔係可自由駛入嘅城市 |
| UI | 76 → 79 | [連續得分同彎道情報](../../../evidence/web/evolution-20261224/r11/final/sunset/run-clear2.jpg) 上下分行。[追車提示](../../../evidence/web/evolution-20261224/r11/final/closing/hood-5200.jpg) 在前車兩旁。最細手機連續玩嘅可讀性仍需真機 |
| 聽感 | UNVERIFIED → UNVERIFIED | 保留原本遊戲聲音。上面兩段新實錄無音軌，無用佢哋推斷聲音質素 |
| NPC | UNVERIFIED → 66 | [煞車、輪動、超越](../../../evidence/web/evolution-20261224/r11/qa/native-final-ring/t2_traffic.log) 同[環道](../../../evidence/web/evolution-20261224/r11/notes/ring.md) 均有行車證據。街車仍循固定車道，無自主變線 |
| 平衡 | UNVERIFIED → UNVERIFIED | [不同操控走法](../../../evidence/web/evolution-20261224/r11/notes/traffic-final.md) 只驗可行性，未驗新玩家挫敗率 |
| 重玩 | UNVERIFIED → UNVERIFIED | 可以為較佳貼身連續次數再試。玩家會唔會主動再玩要靠實際觀察 |
| 效能 | UNVERIFIED → UNVERIFIED | 瀏覽器逐圈客觀結果另列。實體 iPhone 效能、耗電及溫度未驗，唔估分 |
| 上手 | 73 → 79 | [首頁](../../../evidence/web/evolution-20261224/r11/final/sunset/compact-home.jpg) 可直接進日落車流，[轉橫屏](../../../evidence/web/evolution-20261224/r11/album-6/turn/sunset-turn.json) 仍要主動繼續。仍未有第一次接觸遊戲嘅真人完成率 |
| 整體完成度 | 65 → 74 | 由首頁、比賽、重開到相簿各自有實錄，衝線前後同另一圈嘅假碰撞已修正。製作者觀感仍受三款車流、固定路線及手機驗收缺口所限 |

[參考遊戲](https://games.rusirugames.com/rideworld/) 只用嚟拆解路上光感、距離同超車回饋。兩者遊戲類型、場地同操控都有差異，以上分數唔係同產品通用排名，亦無同機對方效能或真人盲測。

### R11s　起步幾秒嘅 WebGL 上載

f49ecbeb TRK-04 黃昏有一次 82 ms 間距，結束於起跑後 1.510 s。1.440 s 記錄到一次 texImage2D。R10 同 R11 喺四組晴天／黃昏／雨夜行車中，頭幾秒都記錄到三次獨立上載。時序同 48、78、108 km/h 嘅顯示換檔接近。現時預載數字靠左排成一行，實際檔位置中。呢個係可驗假設，仲未確認上載種類，同 82 ms 一幀有時間重疊亦未證實因果。另有多次停頓並無同期貼圖活動。

P10 複核確認 R11r 每組開頭三次呼叫均為同一張 1024 × 1024 雙通道 8-bit 貼圖。只將二檔改為實際置中位置，市區同山路均由三次變兩次，第一個事件消失。五組全改後均為零。[原始探針](../../../evidence/web/evolution-20261224/r11/recipe/gear-gl.cjs) · [數據同限制](../../../evidence/web/evolution-20261224/r11s/notes/launch.md)。呢個結果只證明遊戲中減少咗重複圖像上載。

首次 R11s 日間完整圈另見 1,891 及 1,022 ms 兩個相連間隔，兩次讀數都停喺 83.84%。重查前後 250 ms 未見貼圖上載、着色器編譯或連結。舊版同一輪最慢 143 ms。新舊兩場嘅全機負載唔同，無從呢對判斷成因，兩場都保留作驗收紀錄。

### R11s　實際輸入與進場

以 R10 封存包開一個全新 Chromium 測試環境，實際輸入跑出 89.416 秒。切換到 R11s 同來源後再跑 90.830 秒，再練一個彎、回到全程、重開，保持 89.416 秒、最佳 4 連彎及 895 個影子車取樣。[資料同場次實錄](../../../evidence/web/evolution-20261224/r11s/notes/carry.md)。另用 WebKit 測試兩個版本之間轉移非預設設定、車流包同自選車。[操作紀錄](../../../evidence/web/evolution-20261224/r11s/notes/controls-local.md)。

首輪完整圈嘅啟動標記顯示導航到起步差異主要出現喺場景建好到預備完成之間，四圈該段中位 4,142.5 → 7,885.5 ms。相同版本同路線嘅首跑與重試亦有大幅差異。對照[進場各段](../../../evidence/web/evolution-20261224/r11s/notes/boot-stages.md)及[幀記錄](../../../evidence/web/evolution-20261224/r11s/notes/release-pace-initial.md)，唔將呢段時間單獨歸因於字形、畫質或其他進程。上面 R11r 十六項觀察保留，呢次 HUD 預載、畫面及存檔核對未提供額外主觀分數依據。

### R11s　幀時間與操作分開判讀

以相同 R10 同 R11s 完成 [22 對實時行車](../../../evidence/web/evolution-20261224/r11s/notes/cohorts.md)。兩版分別 17/22 同 19/22 場同時符合場均、最慢 1%、P95 及 P99。當中同時無超過 50 ms 嘅一幀分別有 12 同 14 場。將整段最慢位置列出仍然見到新版有明顯風險。首輪日間到 83.84% 嗰幀用咗 1,891 ms，首輪日夜進場中位亦比原版多 56.6%。[其後五次相同日間路段](../../../evidence/web/evolution-20261224/r11s/notes/stalls-retest.md)未再錄到同位置嘅長幀。以相反次序重跑七對後，新版七場都符合四項，但仍有三幀超過 50 ms。另做兩次指定市區測試及一次雨夜測試，見到其他位置亦有停頓。最後一組五對內，新版無超過 30 ms，當時主機整體負載通常較低。

未有結論證明 1,891 ms 嘅根因或解決方法。唔將四輪平均當作 FPS 改善，亦唔推斷 iPhone 有同樣結果。T5 真機、人工操作舒適度及反覆遊玩意欲仍然未驗。

### R11t　2026-12-25

正式網址由 [cbc0c86e](../../../evidence/web/evolution-20261224/r11s/live/before.log) 轉到 [7aeb6c8d](../../../evidence/web/evolution-20261224/r11s/live/after.log)。遊戲維持 421f311a，Git 基底為 23eaf7d。封存資料及工作樹另存，未產生新 Git 提交。[新舊相簿影像差異](../../../evidence/web/evolution-20261224/r11s/notes/six-photos.md)同[獨立覆核](../../../evidence/web/evolution-20261224/r11s/qa/review-release-t.md)確認最後一次封裝修正嘅範圍。實際交付相片以 [六組對照](https://touge-run-five.vercel.app/sunset.html)為準，早期 23 組研究相片嘅兩張 R10 舊圖已保留喺原位。 [再次探測](../../../evidence/web/evolution-20261224/r11s/notes/physical-25.log)無 USB iPhone，亦無可用 devicectl。T5 保持 UNVERIFIED。

## R12　2026-12-25　車流聲音及再次起步

沿用 R11t 十六項審核及上面 Forza 聲音可分辨度研究。R11t 正式清單同 [本機封存](../../../evidence/web/evolution-20261225/r12/base/BUILD_MANIFEST.json) 一致。23eaf7d 疊加[核對過嘅 118 個輸入](../../../evidence/web/evolution-20261225/r12/base/source.log)。測試用隔離瀏覽器。未見需要重做山道、改引擎、操控、煞車、車款、路線或碰撞門檻嘅新證據。

| 範圍 | 今輪改前所見、嚴重度及差距 | 改前判斷 |
|---|---|---|
| 駕駛決策、核心循環、賽道節奏、NPC | [實際選線經過](../../../evidence/web/evolution-20261225/r12/base/steer/traffic.webm) 用程式控制正常轉向及油門。九車遇到六架，六次乾淨超越，零碰撞，完賽 91.420 秒。固定計劃可重跑，有啲車會早過玩家衝線。S2，唔可以用路上總數當必達門檻 | 沿用主觀基準 67、79、70、66 |
| UI、上手、重玩、平衡 | [賽果](../../../evidence/web/evolution-20261225/r12/base/steer/valid-finish.jpg) 新紀錄重複兩次，貼身四次、最高三連只見於今場。[再入場](../../../evidence/web/evolution-20261225/r12/base/steer/reload.jpg) 只見時間。普通超車未有跨場目標。S2，優先讓肯留空間嘅玩家有目標 | UI 79、上手 79，重玩意願及真人平衡 UNVERIFIED |
| 聲音及事件 | 關音樂，錄實際 Web Audio。三場四次貼身超越含左右、日落、雨、環道。[聲道量度](../../../evidence/web/evolution-20261225/r12/base/takes/mix.json) 並排 280 ms 左右差絕對值 0.23 至 0.51 dB，確認後只差 0.00 至 0.07 dB。玩家及車流共用乾地胎聲。S2，欠缺可以分辨成功、經過與接觸嘅聲音 | 聽感 UNVERIFIED。量度唔代表耳機或手機喇叭試聽 |
| 操控、美術、模型、光影、空間、完成度 | [濕地並排](../../../evidence/web/evolution-20261225/r12/base/takes/wet-2-side.jpg)及[入彎](../../../evidence/web/evolution-20261225/r12/base/takes/dusk-3-show.jpg)保留車旁提示、彎速同視野。已有同時報分，唔應加多一層遮擋。S2 | 沿用 78、75、74、77、75、74 |
| 效能 | R11 P9 有歷史長幀。錄影有額外編碼開銷，必須另跑正常時間完整賽事。S1 | 真機效能 UNVERIFIED |

### R12b　濕路前車

[雨天接近](../../../evidence/web/evolution-20261225/r12/base/rain-11.1.jpg)至[並排前](../../../evidence/web/evolution-20261225/r12/base/rain-11.7.jpg)，自己車後見紅色反光，前車下方缺乏同樣嘅受光同水霧。R11t 既有路面材質只收玩家尾燈，街車車輪有轉動但只有玩家會揚水。影響前車距離感及天氣一致性，S2。

### R12e　2026-12-26　車流模式第二次評估

沿用原來 16 項評估，以下只重評有本輪新證據嘅地方。個別路段嘅比較不能推算其他賽事、硬件或真人意見。量度結果另見 [聲畫對照](../../../evidence/web/evolution-20261225/r12/notes/sound.md) 與 [實際控制、完賽及重試](../../../evidence/web/evolution-20261225/r12/notes/driving.md)。

| 項目 | 原分 → 製作人自評 | 觀察及尚有差距 |
|---|---|---|
| 駕駛決策 | 67 → 70 | 留位同貼身都獨立有紀錄。同一組試玩見到較慢嘅完賽可以改善兩種成績。街車路徑未因玩家變線而作策略調整，仍有熟記車流嘅問題 |
| UI | 79 → 81 | 計時旁邊保留目標、達標後小剔號。完賽重試時可以睇到今場同歷來最佳。窄屏仍需真人測試閱讀負擔 |
| 光影 | 77 → 79 | 雨天近車地面、尾燈同輪胎位置有聯繫。遠車唔會逐架畫霧。濕路以外嘅照明保持原本表現 |
| 聲效、真機、上手及重玩 | UNVERIFIED 部分保留 | 左右方向同壓縮後音訊可以量度。玩家能否靠聲音判斷距離、點樣理解兩項紀錄同會唔會再玩，仍未有盲測樣本 |

駕駛決策同 UI 係就實際路線及 R12 目標判斷，唔代表量化易玩度。無就核心循環、車款、賽道數量、操控、AI 智能、整體完成度另行加分。

### R12g → R12h　2026-12-26　首次達標與賽果

WebKit 同一路線輸入，R11t 七場有車流都冇行車途中貼圖上載。R12e 七場全部喺達標附近多兩次，雨夜三次集中喺 6.83–6.86 秒。[逐場原版](../../../evidence/web/evolution-20261225/r12/qa/early-refresh.log) · [逐場新版](../../../evidence/web/evolution-20261225/r12/qa/early-final.log)。以 GO 起計至結算前半秒，原始資料仍包括結算。兩次上載同雨夜長幀時間唔一致，原因分開驗。另見[較慢但破連超紀錄](../../../evidence/web/evolution-20261225/r12/final/carry/closer-finish.jpg)，左欄重複兩次 x6，玩家要記住上場先知進步幾多。

### R12i　市區行車視角

實際開 TRK-04。打字招牌嘅臨時幾何量度顯示 7.2 米闊嘅廣告牌，有三行字達到 7.91、8.08、8.08 米。網頁雨夜追車時，豆腐牌文字去到兩側邊緣，茶餐廳前面少咗一個字。[牌面量度](../../../evidence/web/evolution-20261225/r12h/qa/streets/baseline.log) · [缺字](../../../evidence/web/evolution-20261225/r12h/qa/streets/before/night-3-30.jpg) · [過闊](../../../evidence/web/evolution-20261225/r12h/qa/streets/before/night-5-30.jpg)。內置字型冇「峠」，咖啡店招牌亦只有三個字。現有直排著色器以四個字嘅中心去分格，單數文字跨格。牌面本來主要靠底色同兩行字區分，遠處轉彎前唔易認。

### R12i 實拍補查

新圖初版喺有背光時泛白。只改白光疊加為用原圖調製背光之後，緊貼大廈一側仍見截字。原生場景檢查六個方向，74 面主牌有 31 面入牆，32 個外框同大廈相交，另外一個外框同一支柱碰到店舖招牌。測量保留傾斜建築物嘅實際形狀。[原始讀值](../../../evidence/web/evolution-20261225/r12h/qa/streets/clearance-red.log)

## 2026-12-26　R13 畫面審核

Penny 對當前畫面評 70/100。當時正式站 R11t，新一輪工程比較採用已封存 R12i 遊戲 4e1b66f2，兩者分開記錄。參考 [GT7、Forza 同 GTA VI 畫面](../../../evidence/web/evolution-20261226/r13/notes/references.md)。優先修正三個可重現嘅現象。

- 市區晴日仍見長尾燈倒影。切換日光無清除地區本身嘅積水，同雨天嘅路面差別太細。
- 城市路外地面用到混合草地物料，樓下同空地一樣亮。手機路面嘅投影限於車道附近。
- 林中雨天車漆已取樣樹冠，路面天空光仍用固定色，近鏡雨絲又厚又長。低角度陽光下，車漆、道路陰影同山坡要逐一檢查，唔以彩度判斷好壞。

未確認項目包括實體 iPhone 畫質、發熱、真人對新版本嘅評價同競品內部實作。

### R13 建築、山景同天空追加審核

Penny 進一步指出「四方形貼窗」先係主要落差。TRK-04 有 398 件建築構件，04L 有 545 件，10 有 334 件。原有模型資料分開地舖上蓋、塔樓同機房，但 TrackBuilder._baked 全部交畀同一個 BoxMesh，窗、牆身邊位同大部分室內照明由平面著色器畫。街道另有招牌、門窗同簷篷，無改變主要樓體。遠山有三層輪廓，植被近遠沿用交叉平面。積雪路面同坡地有積雪物料，樹仍用相同闊葉樹。呢組落差決定新嘅實作順序。

### 2026-12-26　R13d 行車回查

TRK-01 綠林背景白尖峰同高樓已分離，r13/dales/frames/hills-19150.jpg 可見地形橫紋亦消失。尚有平滑山肩，近遠景過渡突兀。r13/market/frames/city-18300.jpg 後玻璃浮現幾何形發光點，雨夜另一角度正中幾乎全黑。回查後發現三個取樣器以 atan(x,-z) / TAU + 0.5 讀天空，Godot Compatibility 嘅天空坐標係將負角度繞回正角度，兩者相差 180 度。背景全景自身亦有攝影光斑。日間圖片量到亮區中心約 U 0.6005、V 0.2360，未同賽道燈對齊，見 r13/qa/skymap/measure.txt。

### R13e 05:12 UTC 候選

綠山同積雪用返各自地貌後，TRK-01 18% 仲有一條白邊，逐層關閉近山、遠山同引擎霧定位到兩層使用唔同深度曲線。修好後 WebKit 再跑六組。市區雨夜 18.3 秒右邊拱頂、外牆同欄頂同時出現一片白，背光地下玻璃同人行路反而幾乎睇唔到光源關係。見 r13/glasspan/frames/night-18300.jpg。下一輪先隔離車頭燈同街燈。

### 06:15 UTC　交付前截圖以外嘅負擔

41bdedb9 八對完整時間未過。TRK-02 雨中車流，繪製次數增加 7.18%，但遊戲每秒回報嘅 primitives 平均由 291,555 增至 723,680。TRK-01 晴天 282,773 至 459,864。每一棵遠樹保留近樹嘅全套 358–414 個三角形，即使已經睇唔清枝梢。即時幀率會受很多因素影響，唔能夠由呢個數字認定卡頓成因。b2b5caba 只修正打包，畫面及遊戲邏輯不變，另做一個完全隔離嘅細節切換實驗。

### R17　澳門路線及場景範圍

原來 TRK-10 用重複兩圈嘅自製街道。澳門用獨立道路、方向及賽果。公開平面路線同官方里程仍有差異，城市樓層、店面、賽時圍欄及逐點路高只可列為重建。參考[基線、資料及沿線 15 段](../../../evidence/web/evolution-20261227/macau/README.md)。

### R22　街景基線

[公開版 R21](../../../evidence/web/evolution-20261227/macau/r21/README.md) 喺葡京彎有標牌、看台同紅白路肩。新建業位置係大幅純色牆。澳門用獨立場景，車窗及濕地未收到市區高度圖，山上樹枝亦有伸入欄內嘅情況。用相同 WebKit 設備設定兩度完成日間及夜雨全圈。夜雨兩次均有行車期間連結著色器及長幀，兩者未必同時發生。見 [R22 審核與驗收](../../../evidence/web/evolution-20261230/r22/SPEC.md)。

## R23　2026-12-30　東方彎及行車研究

東方彎街廓、舊入彎光差及首版夜景回歸已用相同 WebKit 機位覆核。試驗設定同正式車庫分開，香港八條線仍屬研究。 [範圍、證據及限制](../../../evidence/web/evolution-20261230/r23/README.md)

## R24　2026-12-30　友誼大馬路與松山

主頁與完整澳門圈已發佈，輸入同起步照舊。R24 遊戲 f3c11c28，首次 Pages 029e0c60。司警局入口、友誼大馬路雙橋、星際分翼、松山街廓與護欄已放入行車模型。建築高度有來源及估值之分。晴天模擬通過，夜雨曾出現嚴重幀時間波動，真機未驗。 [本輪紀錄](../../../evidence/web/evolution-20261230/r24/README.md)

## R25　2026-12-30　澳門光照、彎道練習及手機畫質

上一版可在[實際網站驗收紀錄](../../../evidence/web/evolution-20261230/r24/pages/media/workflow.json)核對。以 f3c11c28 作比較，玻璃及車漆保留原本反射，入口地面偏暗、晴天防撞欄不受橋底陰影、受壓後手機永久降檔、要再試同一個彎需重跑整段。741c3ed8 修正了後四項。由正常後追鏡頭看，酒店大堂只佔很小面積，車尾玻璃主要仍是天空。實機 iPhone 及街景辨識尚未驗收。

## R26　後窗和車肩

R25 友誼大馬路的照明以門廊地面最明顯。駕車時，星際的燈幕與旁邊暗牆在後窗幾乎是同一條藍帶，天橋下欠缺橋體和燈具形狀。保留相機及車漆作對照，改用當地建築和當場賽事的幾何。這次的[比較規格](../../../evidence/web/evolution-20261230/r26/SPEC.md)將停車、行車及實體 iPhone 驗收分開。

## R27　星際到總統酒店的斷層

R26 由東面接近總統酒店，右側路旁一整幢住宅缺失。地圖中的樓宇前緣越過遊戲的賽道排除線，原本的通用建築篩選會捨棄全幢。夜間同一盞車燈在無窗金屬牆上造成接近 200 階的亮度變化，東面反光比路面搶眼。R27 補回成和閣，並分開處理酒店、住宅和路面的光。校對鏡頭顯示酒店塔頂的相對闊度仍不足。詳見[現場證據和畫面](../../../evidence/web/evolution-20261230/r27/README.md)。

### R28 · 澳門南面街廓和舊版輪替

[R27 網上覆核](../../../evidence/web/evolution-20261230/r27/pages/README.md)確認主頁、直入、載入器及全部 446 個回應。R28 的乾淨遊戲版本為 `26f0a3a3`。1,650–1,836 米沿途的總統酒店、住宅、藝園入口與背後酒店已換成新模型。仍要完善彎心的街面活動及看台。實體 iPhone 的幀率與辨認度未驗。Penny 在 2026-12-31 指定可刪影片及減少後備版本，詳見[交付範圍](../../../evidence/web/evolution-20261230/r28/DELIVERY.md)。

### R29–30 · 葡京與友誼大馬路

R28 以 [GitHub Pages](../../../evidence/web/evolution-20261230/r28/pages/http.json) 428 個回應核對。R29 建立看台、街角及頭燈對照，保留為內部基準。R30 的遊戲版本為 `5d1b26fa`，包括彎外緩衝區、酒店前新弧線、雙向實體方向指示、兩道天橋封板和五段沿街布牌。舊彎口的路幅估算偏窄，前地與碰撞均已改動。數值是模擬用估算，未經實地測繪。[車手視角及驗證範圍](../../../evidence/web/evolution-20261231/r30/README.md)。

## R31　香港兩線及澳門髮夾彎

遊戲版 `c78f6f84` 有三個獨立特別賽事。澳門髮夾彎收窄中間分隔，香港有尖東市區環線和荃錦公路。支持反跑和天氣變化。以政府資料及相片建模，彎角、賽事圍封、遠景和個別立面有重建成分，沒有逐幢達成實景等值的驗收。[駕駛與畫面記錄](../../../evidence/web/evolution-20261231/r31/README.md)。

## R31.1　澳門髮夾彎接地

R31 的澳門髮夾彎已有可駛的寬入口，但紅 GT 的車尾在 4,591 米附近仍突然跳起。R31.1 在同一賽道保留平面尺寸，修正內緣的高差和澳門輪軸取向。[對照與限制](../../../evidence/web/evolution-20261231/melco-grade/README.md)有四組完整圈及獨立原型車數據。

## R31.3　東望洋外線、葡京及香港路肩

R31.3 嘅遊戲版本為 `eab29f1`。東望洋髮夾彎保留七米瓶頸、外擴走線和舊存檔。修正內緣橫坡和賽車接地，重錄兩向配速圈。葡京直行緩衝區的路面、鋼欄和網在開場一併繪製。荃錦公路支承面不再使用澳門的橫坡。最近已確認的公開版本及此版本的實際載入要分開記錄。

## R32　東京首都高 C1

遊戲版本 `b84efc53` 新增第四條特別路線東京首都高 C1。從浜崎橋附近經芝公園、霞關、竹橋、江戶橋、銀座、汐留返回，正反兩向共用一條 13,846.593 米的封路賽道。原生發布副本四圈完成。詳見[實跑與對照](../../../evidence/web/evolution-20261231/r32/README.md)。本輪車庫仍有八架車。

## R33　十六車車庫及高速入彎

十六車版遊戲為 `5f1cae89`，[GitHub Pages 核對記錄](../../../evidence/web/evolution-20261231/r33/pages/workflow.json)對應 `447a4df8`。車庫保留經典八車，另有街車、開篷車、兩架 GT、卡丁車、兩架單座方程式和電單車。東京、澳門及兩條香港路線均可在首頁起步。紅色 CONCEPT GT 極速仍約 181 km/h。比較頁可直接選新車到東望洋。手提裝置的持續發熱與觸控感受仍未驗收。

## R34　東京 C1 沿河街景及實跑驗證

[R34 實跑和公開版檢查](../../../evidence/web/evolution-20261231/r34/README.md)覆蓋東京 C1 常盤橋至江戶橋。車、路線、碰撞、成績及存檔規則維持 R33。修正沿河高牆遮擋、前後景混在一起、夜間深色立面失去分段等問題。仍能觀察到大於 50 ms 的瀏覽器幀距。

## R35　首次選車及進入 360° 車房

R35 的改善在第一次進入車房時可見。由模式頁選 COUPE、再開 360°，兩部瀏覽器的兩次操作均達既定目標。快按仍可短暫看見載入字樣。晴天與夜雨各有一組實跑，不能推論行車速度提高。[實測及限制](../../../evidence/web/evolution-20261231/r35/README.md)

## R36　CONCEPT GT

遊戲基線 6c88e360，R36 遊戲 3ae301ad，前後對照頁 10d174f2。[八個機位及限制](../../../evidence/web/evolution-20261231/r36/README.md)覆蓋攝影棚和澳門、香港、東京。可在相簿切換到自己的 GT 展廳或直接進入相應賽道。舊車庫相簿保留原始照片。這版沒有改賽道、AI、加速、極速、輔助、進度或存檔。

## R37　東望洋起步、水塘看台與外港

東望洋舊版 `3ae301ad` 的維修大樓和看台幾乎同時結束，沿彎後變成空地及一個孤立的深色圓柱。`b757e011` 由衝線、起步、水塘彎到外港按實際駕駛次序重建，另處理逆跑黃昏地面過曝和起步後的著色器連結。[同機位前後對照](../../../evidence/web/evolution-20261231/r37/)分開行車、曝光、碰撞、載入及完整圈證據。控制塔背面仍有偏暗角度。現有影像不能確認施工細部或現場每一個高度。
