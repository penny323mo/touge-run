# 逐輪結果及恢復位置

## R0 · DISCOVER → AUDIT → SPECIFY → PLAN

| 欄位 | 結果 |
|---|---|
| CURRENT COMMIT / VERSION | HEAD dcc33b80 + 既存工作樹修改，Web abed0f64 |
| OBJECTIVE | 驗證目前真實使用版本，對照成熟產品，定出優先次序 |
| ACTUAL IMPROVEMENTS | 加入可還原基準、16 項品質評估、設計同驗收門檻。未改遊戲 |
| BEFORE / AFTER EVIDENCE | [基準證據](EVIDENCE_INDEX.md)，未有 AFTER |
| TEST RESULTS | 解封核對 651 + 47，實際 16 個固定場景、錄影、聲音、觸控、4 領航圈、1 有效玩家輸入圈及重開。全套源碼測試另記 |
| PERFORMANCE COMPARISON | 首次與第二次日夜完整圈 59.99–60 FPS，1% low 48.40–51.09，P99 19–20 ms，最大 37 ms。尚無候選值 |
| QUALITY SCORE CHANGES | [16 項原分](CURRENT_STATE.md)，未有變更 |
| REGRESSIONS | 未改遊戲，無新回歸可比較 |
| REMAINING ISSUES | 反覆碰欄、日間車尾、起跑黑底、儀表層級、欠缺下一牌差距、對手側後方資訊。真機 UNVERIFIED |
| NEXT PRIORITY | R1 重現左右兩側擦欄，區分真正重撞、持續頂欄同鬆手 |
| VERDICT | PARTIAL PASS · 基準成立，體驗有待改善 |

原始檔還原後以相同 Godot 4.7.2 跑 T0、201 個 T1 同 T2 全部通過，無引擎錯誤。封存嘅 build_info.gen.json 仍記錄上一次本機匯出版本 7ae9eb37。原始碼依 source.json 身分判定，Web 依 BUILD_MANIFEST 身分判定；彼此無混用。首次聲音保留 48 kHz 數據峰值，聆聽檔轉 24 kHz。

## R1 · IMPLEMENT → VERIFY → SELF-REVIEW → ITERATE

| 欄位 | 結果 |
|---|---|
| CURRENT COMMIT / VERSION | dcc33b80 + 本機變更。Web abed0f64 → 8bec6a9a → c2e72c06 |
| OBJECTIVE | G1a–c，保住正常擦欄出彎速度，同時阻止頂欄捷徑 |
| ACTUAL IMPROVEMENTS | 碰撞法向投影逐面解決，聲音震動同計數按同一側嘅接觸段合併。放手後完成車頭對齊。重撞恢復視乎角度及能量，持續推牆仍有阻力同失去連段。撞擊音高及響度跟衝擊變化，重開清除貼欄狀態 |
| BEFORE / AFTER EVIDENCE | [原版錄影](../../../evidence/web/evolution-20261219/baseline/play/first.webm) → [R1](../../../evidence/web/evolution-20261219/r1-final/play/first.webm)。[原聲](../../../evidence/web/evolution-20261219/baseline/audio/game.wav) → [R1](../../../evidence/web/evolution-20261219/r1-final/audio/game.wav)。三指左 41.44 → 89.43、右 38.34 → 89.48 km/h，原本 10 / 11 次事件，現各 1。錄影同手勢取樣時機有差 |
| TEST RESULTS | 24 個雙側 60 Hz 個案原版 20 個失敗，現 0。23 幀手掣同轉向，入欄前 88.25，最低 23.78 → 61.96，一秒後 37.44 → 87.70，事件 10 → 1。初次實際法向達 10.389 m/s，唔係無接觸拖慢。100 km/h 測試，5 cm 離欄同 1 m 離欄均為 99.12，車尾刷過 97.97，45° 重撞後 19.56。海岸錄音碰撞 9 → 1，混音峰值 0.666 → 0.668，無硬削波 |
| PERFORMANCE COMPARISON | 乾淨轉向 5 或 10 配煞車 10，64.57 / 64.52 秒不變，開晒油頂欄 65.48 → 65.15 秒。呢組係玩法平衡，畫面效能待 R6 全圈比較 |
| QUALITY SCORE CHANGES | 本輪製作端評估操控 54 → 74，音效及事件回饋 58 → 68。重要差異係鬆手後重獲控制、同一次事故無反覆提示。真人偏好及長時間聽感未驗 |
| REGRESSIONS | 第一次修正令撞欄圈 63.70 秒快過乾淨圈，拒收。第二次三指左仍有 3 次計數，126 種時機有 17 種重複。將中立方向殘留車頭角由約 2.86° 收窄到 0.11° 後，126 組均只計一次 |
| REMAINING ISSUES | 固定重播驗證近直路同實體碰撞，未涵蓋所有手勢與坡度。未有實機音訊或人手驗收 |
| NEXT PRIORITY | R2 正常行車視角下車身、路肩同天空反射嘅連貫性 |
| VERDICT | PASS · G1a–c 本機範圍，整體仍未驗收 |

## ROUND 2 · CURRENT PHASE REVIEW → ITERATE

| 欄位 | 結果 |
|---|---|
| CURRENT COMMIT / VERSION | dcc33b80 + 本機變更。原版 abed0f64 → 8b448e5e → 08ad6972 → db5db82d → fca9ef14 |
| OBJECTIVE | V1–3，正常車尾距離見到車身結構、地面遮蔽同換光。保持原有鏡頭、雨夜及路標能見度 |
| ACTUAL IMPROVEMENTS | GT 後玻璃反映天空、樹同隧道燈，踩掣先亮高位燈。尾燈鏡片、擴散器、金屬排氣及車牌分開。路肩、排水帶、瀝青同護欄按真實公尺位置投影。山道日照斜過路面，車漆讀同一樹冠圖 |
| BEFORE / AFTER EVIDENCE | [山道原版](../../../evidence/web/evolution-20261219/baseline/scenes/straight.jpg) → [山道新圖](../../../evidence/web/evolution-20261219/r2-shade/scenes/straight.jpg) · [隧道原版](../../../evidence/web/evolution-20261219/baseline/scenes/tunnel.jpg) → [隧道新圖](../../../evidence/web/evolution-20261219/r2-shade/scenes/tunnel.jpg) · [行車](../../../evidence/web/evolution-20261219/r2-shade/drive/) |
| TEST RESULTS | 16 組停車圖嘅車、位置、相機、查詢、天氣、速度同畫質一致，計時同雨滴有偏差。5 段錄影包括日間、黃昏、夜雨、穿隧道及人手鍵盤制動，未見錯誤。煞車 1.92 / 2.71 / 3.51 秒熄 → 亮 → 熄。205 單元同 15 場景通過 |
| PERFORMANCE COMPARISON | 16 次停車抽樣各少兩個 draw，日間 239 → 237，隧道 224 → 222。無以此推斷行車 FPS |
| QUALITY SCORE CHANGES | 製作端主觀估分，材質 57 → 73、光影 65 → 76、環境 72 → 75。車窗與車肩反差、路面陰影、金屬與啞面邊界更清楚。雨夜變化較小 |
| REGRESSIONS | 首輪冚白嘅玻璃反光同第三輪樹蔭過亮嘅車肩均經重拍調整。保留失敗畫面 |
| REMAINING ISSUES | 樹冠為靜態投影，車身反光為近似，無真機或真人認受證據。R6 再檢查動態、其他車種、GLES 同效能 |
| NEXT PRIORITY | 應 Owner 追加要求，先做 R2B 出彎、環境聲同連段，再連接 R3 儀表同 R4 重玩 |
| VERDICT | PARTIAL PASS · 固定圖、煞車、動態樣本已取，最終複核及整圈預算仍需驗證 |

## ROUND R2B · VERIFY → ITERATE · 出彎及聲效

| 欄位 | 結果 |
|---|---|
| CURRENT COMMIT / VERSION | dcc33b80 + 工作樹，abed0f64 → a7866312 → 5f242ae4 → 末輪 beca93e5 |
| OBJECTIVE | G6、V6。高速穩定出彎有一刻明確回報，唔鼓勵撞牆或直路亂扭。路面同隧道可以聽得出 |
| ACTUAL IMPROVEMENTS | 按公路曲率合併連續彎，出彎後再確認方向、速度及安全距離。抓地同受控漂移都算。方向圖、出彎時速及連段短暫顯示，第三次轉金。原創短音串連，載重胎聲、濕地、雪地、升檔、隧道回聲隨駕駛改變。設定可獨立關閉 |
| BEFORE / AFTER EVIDENCE | [原版](../../../evidence/web/evolution-20261219/baseline/experience/pass.webm) → [連彎第三及第四組](../../../evidence/web/evolution-20261219/flow-e/experience/chain.webm) · [手動甩尾](../../../evidence/web/evolution-20261219/flow-e/experience/slide.webm) · [失手](../../../evidence/web/evolution-20261219/flow-e/experience/hit.webm) · [隧道](../../../evidence/web/evolution-20261219/flow-e/experience/tunnel.webm) |
| TEST RESULTS | 實際引擎固定輸入 48 組，19 組成功，29 組有碰撞，最後一輪追蹤多 0.5 秒無錯獎。第一輪 208 單元及 15 場景通過。6 段加 4 段 WebGL 實際錄音無滿幅削波。手動成功 112 km/h，領航連過四組，無改速度同獎牌 |
| PERFORMANCE COMPARISON | 音訊資源增加約 430 kB。隧道樣本 RMS -19.08 → -18.48 dBFS，非效能及音質判定。整場 P1 留待 R6 |
| QUALITY SCORE CHANGES | 製作端主觀音效與回饋 58 → 74。由有失誤聲但無成功音，變成能按聲音區分路況及連段。長時間疲勞與真人偏好 UNVERIFIED |
| REGRESSIONS | 首次判定後即擦欄 11 例。修正後餘 1 例。延長觀察再發現車頭未回正，加入車寬、朝向及橫向趨勢檢查後歸零。首輪試驗目錄缺字型匯入，重新隔離匯入後通過 |
| REMAINING ISSUES | 連段紀錄與練習隔離留到 R4。語言、其他畫面共存、真機聽感要另外驗收 |
| NEXT PRIORITY | R3 起步、儀表、設定、甩尾煙同配速車輪廓 |
| VERDICT | PARTIAL PASS |

## ROUND R3 · VERIFY → ITERATE · 即時閱讀

| 欄位 | 結果 |
|---|---|
| CURRENT COMMIT / VERSION | dcc33b80 + 工作樹。abed0f64 → bbaff64b → 882d734d → 3f59f4b9 → a09bc660 |
| OBJECTIVE | G2、V4–5、V7。讀得清、夠快用、起步同過彎唔遮路 |
| ACTUAL IMPROVEMENTS | 賽前用實際行車方向畫路線、高度差、終點旗同提示，拉力賽用過站提示。速度、擋位、進度、倒數燈、地圖、按鍵同設定重排，輔助線、出彎回饋獨立。5/5 只改兩個級數。配速車有明暗輪廓，胎煙連續，雨天水霧較薄 |
| BEFORE / AFTER EVIDENCE | [原版載入](../../../evidence/web/evolution-20261219/baseline/play/start.jpg) → [賽道簡報](../../../evidence/web/evolution-20261219/r3f/ui/compact-brief.jpg) · [舊煙](../../../evidence/web/evolution-20261219/r3b/play/drift.jpg) → [新煙](../../../evidence/web/evolution-20261219/r3d/play/drift.jpg) · [窄屏重疊](../../../evidence/web/evolution-20261219/r3d/ui/fold-exit.jpg) → [分行](../../../evidence/web/evolution-20261219/r3f/ui/fold-exit.jpg) |
| TEST RESULTS | WebKit 九個情境完成。左手、標準輔助、出彎關閉、輔助線關閉重開仍在，首組成功後聲音事件 0，紀錄 1。內容包 HTTP 503 後按鍵重試到 TRK-04 逆行及另一次返回選單。九種情境均無腳本錯誤。209 單元通過 |
| PERFORMANCE COMPARISON | 無新增粒子、無全屏後處理。Web 匯出含資源包 108,045,757 bytes，首發及行車量度綜合到 R6。錄屏不可當作效能數據 |
| QUALITY SCORE CHANGES | 製作端主觀初次體驗 51 → 76，因等待時已有實際路線及可讀提示，設定減少逐格點按。手機真實命中率、單手使用同觀感另驗 |
| REGRESSIONS | 先發現胎煙白點與配速車字樣重覆，再發現 951 × 668 配速差重疊，第一次修正仍在邏輯寬 1109 失敗，補測後修復 |
| REMAINING ISSUES | 真實安全區、電量、真機指感與轉向操作主觀舒適度未驗。下輪繼續驗證儀表同新模式共存 |
| NEXT PRIORITY | R4 個人連段、最近目標、實際彎位及儲存恢復。R4b 每週三場 |
| VERDICT | PASS |

## ROUND R4 · VERIFY → REVIEW · 重玩

| 欄位 | 結果 |
|---|---|
| CURRENT COMMIT / VERSION | dcc33b80 + 工作樹。abed0f64 → 715aede2 |
| OBJECTIVE | G3、G5、G6b。知道下一次要追幾多，能揀選真正需要嘅彎。舊紀錄完整，較慢但穩定亦有進度 |
| ACTUAL IMPROVEMENTS | 計算最近未得獎牌同差距、個人連彎最佳與下一目標。入彎到出彎觀察有冇擦欄。無舊圈優先顯示實際碰欄，有對照先標失時，按真實分段閘顯示彎位。連彎同圈速、鬼車、分段及甩尾分數用同次資料提交 |
| BEFORE / AFTER EVIDENCE | [原版](../../../evidence/web/evolution-20261219/baseline/player/valid-finish.jpg) → [第一次新圈](../../../evidence/web/evolution-20261219/r4a/player/valid-finish.jpg) · [沿用舊圈](../../../evidence/web/evolution-20261219/r4a/migrate/updated-finish.jpg) · [單彎](../../../evidence/web/evolution-20261219/r4a/migrate/practice-finish.jpg) · [全程影片](../../../evidence/web/evolution-20261219/r4a/migrate/upgrade.webm) |
| TEST RESULTS | 89,497 對 88,937 差 560 ms。新開實跑 89,429 差 492 ms，S2 第 7 彎擦欄。隔離升級實測原版 89,018 → 新圈 90,516，連彎 ×5，最快圈仍為 89,018。選練第 7 彎 3,399 ms，回完整圈再重開，保留 891 鬼車樣本、設定及連段。單元注入寫入失敗不發布任何新成績，實體賽事場景模擬練習失敗按重試後成功 |
| PERFORMANCE COMPARISON | 兩次有效圈用同一個觸控輸入程式，第二組有影片編碼及刻意等候讀取舊檔，唔可用圈速差推斷效能或物理優勢 |
| QUALITY SCORE CHANGES | 製作端主觀重玩目標由 77 → 82。未快過舊圈仍可提升連彎紀錄。未量度真實回訪 |
| REGRESSIONS | 首次用測試瀏覽器截取請求切換舊版，音訊模組繞過路由 404。該次作廢，改用完整 HTTP 同源代理重新啟動，由舊版起步，兩版音訊 JS 200，未錄到其他錯誤 |
| REMAINING ISSUES | iOS 儲存配額、背景終止、裝置低空間同真人手感未驗。練習重試係測試專用 headless 檔故障，並非更改真人存檔 |
| NEXT PRIORITY | R4b 三場週賽及 R5 對手提示 |
| VERDICT | PASS |

## ROUND R4b · VERIFY → ITERATE · 每週山路賽

| 欄位 | 結果 |
|---|---|
| CURRENT COMMIT / VERSION | dcc33b80 + 工作樹。715aede2 → cab0f5c0 → d0aef074 |
| OBJECTIVE | G7。完成個人計時以後，有另一個短期目標帶遊客返回。每週同一組合，跨週保留進度同舊賽事 |
| ACTUAL IMPROVEMENTS | 每星期一按澳門日期提供另一組三場，順逆方向、車手守位、天氣及成功條件有變。行車中可睇進度，下次由未過嘅一場開始。首次三場成功先計一枚週章，舊駕照、山頂盃及每日拉力入口保留 |
| BEFORE / AFTER EVIDENCE | [舊版賽事](../../../evidence/web/evolution-20261219/baseline/modes/series.jpg) → [本週](../../../evidence/web/evolution-20261219/r4c/weekly/board.jpg) · [三場及失手](../../../evidence/web/evolution-20261219/r4c/weekly/three-races.webm) · [再戰](../../../evidence/web/evolution-20261219/r4c-retry/weekly/weekly.webm) · [週章](../../../evidence/web/evolution-20261219/r4c-retry/weekly/complete.jpg) |
| TEST RESULTS | 60 週輪替單元及原有兩組、每週共九場場景連續完成。隔離 Chromium 由首頁用方向觸控及鍵盤踏板，無內置領航或寫檔捷徑。山道 89,400 ms，夜雨 95,697 ms，逆行海岸 62,355 ms 輸 532 ms，返回同一份瀏覽器資料由第三場開始加快入彎，再戰 59,933 ms 過關。重開三項保留、週章 1、自由計時未出現成績 |
| PERFORMANCE COMPARISON | 108,054,637 bytes 含所有選下載車輛同賽道。錄影唔作計時參考，全圈成本另驗 |
| QUALITY SCORE CHANGES | 製作端主觀重玩目標 82 → 85，完成計時亦有三種不同目標。真人長期回訪 UNVERIFIED |
| REGRESSIONS | 首次 Web 測試把本場最佳當成自由計時紀錄，改為返回自由計時直接驗證。首輪第三場輸後原始錄影已保存，瀏覽器關閉後另存影片失敗，改為關分頁後、關 context 前儲存 |
| REMAINING ISSUES | 完成獎勵只有文字，失手與成功共用開跑聲。另驗中英文窄屏、跨週、真人難度及留存 |
| NEXT PRIORITY | R5 近車提示及左右聲，G7b 完成回饋 |
| VERDICT | PARTIAL PASS |

## R4d / R5e · IMPLEMENT → VERIFY → SELF-REVIEW → ITERATE

| 欄位 | 結果 |
|---|---|
| CURRENT COMMIT / VERSION | dcc33b80 + 工作樹，d0aef074 → 61fb7a5e → e92dd9c1 |
| OBJECTIVE | G7b–c 令過關、失手、第一次奪章有分別，結算可以睇晒三關最佳 |
| ACTUAL IMPROVEMENTS | 原創山形印章，三場分開列時間。寫入成功先播首次奪章聲。賽控接手煞車期間引擎、路面、風及對手平滑退到背景，唔再誤播駕駛者嘅急煞聲 |
| BEFORE / AFTER EVIDENCE | [舊結果](../../../evidence/web/evolution-20261219/r4c-retry/weekly/round3-finish.jpg) · [中文](../../../evidence/web/evolution-20261219/r4d/weekly/round3-finish.jpg) · [英文](../../../evidence/web/evolution-20261219/r5e/weekly/round3-finish.jpg) · [原先急煞](../../../evidence/web/evolution-20261219/r4d/weekly/endings/round3.webm) → [新混音](../../../evidence/web/evolution-20261219/r5e/weekly/endings/round3.webm) |
| TEST RESULTS | 獨立 Chromium 觸控方向、鍵盤踏板跑中文 89.756 / 95.713 / 59.797 s，英文 89.663 / 96.147 / 59.797 s。三場重開保留、自由計時無污染。英文三段錄音峰值 0.5494、0.5097、0.5875，無硬削波。引擎九場及失敗重試通過 |
| PERFORMANCE COMPARISON | 錄影含讀回同錄音，唔作幀時間比較。三個短音預載，不於賽中建立播放器 |
| QUALITY SCORE CHANGES | 製作端主觀聲音及回饋 74 → 77，衝線後有清楚音高收結。真人長時間聽感 UNVERIFIED |
| REGRESSIONS | 第一次混音雖無削波，但結算前自動急煞遮過獎勵音。直接聽第一及第二版錄音後才接受 |
| REMAINING ISSUES | 裝置外放、實際玩家個別音量設定及多週留存未驗 |
| NEXT PRIORITY | 強制最後一關寫入失敗，驗證實際 HUD 重試同發獎次數 |
| VERDICT | PASS |

## R5a–c · AUDIT → SPECIFY → IMPLEMENT → VERIFY

| 欄位 | 結果 |
|---|---|
| CURRENT COMMIT / VERSION | dcc33b80 + 工作樹，525ac5b2 → 5583e006 → fe12a54a |
| OBJECTIVE | G4，對手離開視野後知道佢喺左、右或正後，車流交錯時聽得出方向 |
| ACTUAL IMPROVEMENTS | 用本車座標判斷側後方威脅及高度差，短距離箭咀淡出。只用最接近嘅車做左右聲像，按相對速度同距離改音量。未見換線抖震證據，保留原有 AI 路線決策 |
| BEFORE / AFTER EVIDENCE | [舊對決](../../../evidence/web/evolution-20261219/baseline/rivals/duel.webm) → [新對決](../../../evidence/web/evolution-20261219/r5c/rivals/duel.webm) · [背後追車](../../../evidence/web/evolution-20261219/r5c/rivals/lead.webm) · [車流](../../../evidence/web/evolution-20261219/r5c/rivals/traffic.webm) |
| TEST RESULTS | 12 次引擎對決、4 條路各 3 級，無困車，逆海岸高級有 1 次碰撞。TRK-02 特定測試跑法乾淨超越 7 車，Web 領航首次擦碰另保留。對決首段 2–6 s 右減左 0 → +0.712 dB，落後至正中約 ±0.01 dB。車流首次左側經過左聲高約 0.53 dB。三段無削波 |
| PERFORMANCE COMPARISON | R5c WebKit 完整對決、車流、領跑、追逐最慢幀 162、150、217、190 ms，部分跑圈與其他工作重疊，保留作診斷。正常行車無建立 shader，但結算有明顯停頓 |
| QUALITY SCORE CHANGES | 製作端主觀對手可讀性 66 → 76。頭戴聲像、真人讓線及 AI 挑戰性仍待驗 |
| REGRESSIONS | 第一版右聲差只有 0.220 dB，調過聲像及距離後再錄。結算卡頓另查原版有無同樣問題 |
| REMAINING ISSUES | 只看全圈平均會漏掉最後一幀與賽後結果 |
| NEXT PRIORITY | R5d–f 另量過線之後 1 秒及結算實際字形上載 |
| VERDICT | PARTIAL PASS |

## ROUND R5d–f · CURRENT PHASE VERIFY → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / efe2603e → e92dd9c1 → 28a37d0e

- OBJECTIVE　修正終點前突然停頓、守位提示同過線後殘餘胎聲。ACTUAL IMPROVEMENTS　圈程以實際計時段計，完賽顯示 100%。重用結果畫面、預熱字形，過線停掉甩尾聲，失去並排接觸即撤方向提示。
- BEFORE / AFTER EVIDENCE　baseline/finish 同 r5f/finish 嘅同路短段。對戰、車流、守位、單人最差一幀分別由 171、119、192、21 ms 變成 31、29、35、23 ms。R5c 曾達 244、169、197、53 ms。原始紀錄保留。單人短段未見改善。
- TEST RESULTS / PERFORMANCE COMPARISON　另用 r5f/mode-laps 完整對戰、車流、守位、追擊，平均各 60 FPS，1% low 46.47、50.43、47.08、46.66，P99 20、19、20、20 ms，最差 40、31、33、33 ms。短段只用嚟找出停頓位置，冇以短段代替全場。QUALITY SCORE CHANGES　UNVERIFIED。
- REGRESSIONS　r5c 單圈尾段仍會停頓，R5d 修正。REMAINING ISSUES　真機未驗。NEXT PRIORITY　保留已有成績，加好友挑戰。VERDICT　PARTIAL PASS。

## ROUND R5f–g · CURRENT PHASE INDEPENDENT REVIEW → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / 28a37d0e → cdc63a84

- OBJECTIVE　玩家可用自己嘅路線、車款、條件及分段時間發起挑戰，衝線判定唔受重置罰秒次序影響。
- ACTUAL IMPROVEMENTS　玩家可自行複製限參數連結，對手以分段及終點目標參賽，唔傳帳戶、存檔或位置。修正中段差距缺位同誤將罰秒判作失守。路面輸贏按實際越線排序，計時保留罰秒。
- BEFORE / AFTER EVIDENCE　r5f/links 測試有效、失效、混合連結。r5f/send 89.564 s 對 r5f/receive 89.348 s 快 0.216 s，r5g/send 88.899 s 對 r5g/receive 89.699 s 慢 0.800 s。全部係獨立本機遊戲資料，無向任何人傳送訊息。
- TEST RESULTS　Sol candidate_review 提出嘅守位罰秒案例先於 r5g-red/suite/series.log 失敗，後於 r5g/suite/series.log 通過。讀檔同提示、落後兩個分段同練習返回均另驗。PERFORMANCE COMPARISON　無獨立加速主張。QUALITY SCORE CHANGES　UNVERIFIED。
- REGRESSIONS　同一位 reviewer 指出多人對手在選單仍可播放，r5m-red/suite/online.log 重現，r5m/suite/online.log 修正後通過，關閉選單要收到新座標才恢復聲音。REMAINING ISSUES　未驗真人跨機。NEXT PRIORITY　車型。VERDICT　PARTIAL PASS。

## ROUND R5h–k · CURRENT PHASE IMPLEMENT → VERIFY → REVIEW · CURRENT COMMIT / VERSION dcc33b80 dirty / f620506e → 18ce131c → 6cd911b5 → a56129ba → 14bd4e25 → 8cdf5944 → 8eb156ca

- OBJECTIVE　六車原創車身、可即時比較實際模型。ACTUAL IMPROVEMENTS　R5h 尾部飾件未改變輪廓，放棄。R5i 起用 C++17 輸出車體、燈具、輪組同陰影。R5k 加入真 3D 雙軸、預設角度及自動繞車，容量同操作區跟螢幕調整。
- BEFORE / AFTER EVIDENCE　r5h/fleet、r5i/fleet、r5j/shape、r5k/orbit、r5k2/orbit。Hyper 輪拱幾何餘量 −0.042 → +0.058 m，該面反摺採樣由 192 變成 0。TEST RESULTS　r5j2/suite/unit.log 有四車鏡外寬度超標，修正後 r5j3/suite/unit.log 226/226 通過。
- PERFORMANCE COMPARISON　靜止角度只比較幾何及材質成本，無整圈效能結論。QUALITY SCORE CHANGES　UNVERIFIED。REGRESSIONS　車輪槽透景、全屏返選車時角度重設，分別於 R5k3、R6 修正。REMAINING ISSUES　Sol fleet_review 指出圖庫缺圖。NEXT PRIORITY　實際整車比較。VERDICT　PARTIAL PASS。

## ROUND R5l · CURRENT PHASE REVIEW · CURRENT COMMIT / VERSION dcc33b80 dirty / 97ecd376

- OBJECTIVE 驗收六款 C++ 車模。ACTUAL IMPROVEMENTS 已可環視，有門、輪、車艙同各自燈組。
- BEFORE / AFTER EVIDENCE baseline/fleet 對 r5l/fleet，r5l/gallery 及 r5l/recovery。TEST RESULTS 幾何檢查及實際 WebKit 展示完成。PERFORMANCE COMPARISON 同一 40° 構圖六架均 173 次繪製，基線 175 至 193。未用此推論整場效能。
- QUALITY SCORE CHANGES UNVERIFIED。REGRESSIONS 原版數款有變形，新版頭冚波峰同四門、掀背近似仍然破壞觀感。REMAINING ISSUES Owner 明確拒收。獨立覆核亦指出比較圖未隨包及離開全屏重設視角。
- NEXT PRIORITY V11 重建外形及用同角度重審。VERDICT FAIL。

## ROUND R6a–c · CURRENT PHASE VERIFY → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / 92dbd074 → 62bbab1b → c9d2918d

- OBJECTIVE 清走雙波峰、過高車頂、相同玻璃位置及平面輪圈。ACTUAL IMPROVEMENTS 以機蓋及肩線兩套獨立曲線建模，重畫車窗門檻、輪輻金屬面、回捲角燈及裙腳。四圓尾燈及分層牌座，C++ 以近距離射線烘焙遮蔽。
- BEFORE / AFTER EVIDENCE r5l/fleet/hyper-front-detail.png、r6a/fleet/hyper-front-detail.png、r6a/inspect、r6b/inspect、r6c/inspect。TEST RESULTS 全部六車匯出，手機視窗車庫近鏡及切色無引擎錯誤。PERFORMANCE COMPARISON 抽查 40° 同為 173 次繪製，未推論整場。
- QUALITY SCORE CHANGES UNVERIFIED。REGRESSIONS R6b 牌座下不自然白暈，改變凹位深度同取消錯用 GT 高光已改善。R6c 近門縫遮光過重。REMAINING ISSUES 關閉幾何缺口，提升車款辨識。NEXT PRIORITY 降低過度遮光及獨立車身套件。VERDICT PARTIAL PASS。

## ROUND R6d–e · CURRENT PHASE VERIFY → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / 4e8d4b3b 及 r6e/BUILD_MANIFEST.json

- OBJECTIVE 同一車種可以揀淨色或車隊外觀，保留重心、碰撞及存檔。ACTUAL IMPROVEMENTS 雙支柱尾翼、機蓋進氣、掀背護輪及雨刷、超跑側導風件、車種獨立輪圈，按實際車體進行車隊配色，360° 上方可獨立開關。
- BEFORE / AFTER EVIDENCE r6d/junction/fleet.jpg、r6e/junction/fleet.jpg 對比 r5l，r6d/moving 六車加速轉向及制動片段。TEST RESULTS r6e-red 先重現六款無拉花，r6e/suite/unit.log 已 227/227，r6e/regenerate.log 逐元素重建一致。PERFORMANCE COMPARISON R6d 173，R6e 174，仍低於原始版本同鏡頭 175–193。全車連外觀 80,912 至 84,432 三角。
- QUALITY SCORE CHANGES UNVERIFIED。REGRESSIONS 無已知計時或駕駛參數改動。REMAINING ISSUES 真實換場後保存、手機外觀易讀性及額外整場成本待驗。NEXT PRIORITY 燈光切換及實車連續操作測試。VERDICT PARTIAL PASS。

## ROUND R6f–i · CURRENT PHASE VERIFY → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / e0d1aea8 → 069e4b21 → 20362f0c → a8e87444

- OBJECTIVE　令車身喺燈房及行車時都讀到真實曲面，避免黑色玻璃及浮起嘅輪胎，保持玩家車色同駕駛操作。
- ACTUAL IMPROVEMENTS　360° 新增燈房與山路即時切換。燈帶按實際板件法線移動，地台陰影跟隨轉向、輪距同車長。C++ 移除重覆側裙。改正透明玻璃同反光層排序，已同步到賽道六車。GT、TOFU 繼續使用本身模型。
- BEFORE / AFTER EVIDENCE　r6f/inspect/coupe-open.jpg → r6h/switch/coupe-open.jpg。r6h/fleet/coupe.jpg → r6i/fleet/coupe.jpg 為賽道同姿態實拍，另有獨立高解像車身檢查。r6h/switch/results.json 記錄八車真實觸控切換。無 AI 圖或重繪車身。
- TEST RESULTS　r6g 首輪 GDScript 型別推斷錯誤、r6g2 未設定陰影值、r6g3/switch 首次畫面測試點錯掣，保留失敗。修正後 r6g3/suite/menu.log、switch2、r6h/switch 通過。六車關閉拉花車門區各有 977–4,239 像素達色差門檻。重新開啟均為 0，Coupe 改紅色及關閉拉花後重新載入差異 0。r6i-red/suite/unit.log 六車反光次序錯誤，r6i/suite 227/227 及選單通過。
- PERFORMANCE COMPARISON　R6h → i Coupe 正後視點繪圖 221 → 221，斜側 174 → 174。全車連拉花 80,168–83,688 三角。未將靜止樣本當 FPS。QUALITY SCORE CHANGES　Owner 重評 UNVERIFIED。
- REGRESSIONS　燈房首版桌面未初始化嘅投影值已修正。REMAINING ISSUES　整圈、圖庫、跨裝置。NEXT PRIORITY　封存實測遊戲，綁定比較頁，重跑回歸。VERDICT　PARTIAL PASS。

## ROUND R6j–l · CURRENT PHASE REVIEW → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / 8e4d5e22 → f0166f6f → 440456f6

- OBJECTIVE　修正獨立覆核提出嘅儲存及圖庫問題，處理長直屏操作。ACTUAL IMPROVEMENTS　車色寫入失敗保留現時選擇，通知玩家儲存失敗。匯出遊戲與加入對照圖分兩步，封裝前逐項核對版本、相片同清單。調整直屏車名、統計、角度、色板及觸控範圍。
- BEFORE / AFTER EVIDENCE　r6j/orbit、r6k/orbit、r6l/orbit。r6i/public-check/faults.log 包含被拒收嘅過期或錯配素材。TEST RESULTS　r6j/suite/menu.log 儲存錯誤注入，r6l 九尺寸、翻轉及入賽。r6l/suite 包括 227 個單元、50 條賽道路線及 48 個彎道測試，無錯誤行。
- PERFORMANCE COMPARISON　r6l/take/continuous.webm 出現過秒嘅首見停頓，轉用無錄影試驗。QUALITY SCORE CHANGES　Owner 未重評。REGRESSIONS　重複選車會重建着色器。REMAINING ISSUES　首用及重複選車。NEXT PRIORITY　P3。VERDICT　PARTIAL PASS。

## ROUND R6m · CURRENT PHASE IMPLEMENT → VERIFY · CURRENT COMMIT / VERSION dcc33b80 dirty / 948fd2d3

- OBJECTIVE　重複選車應保留已編譯效果。ACTUAL IMPROVEMENTS　選單只保留三組材質資源，切換時仍釋放舊模型同節點。離開選單一併釋放。測試不再以錄影幀率推斷操作流暢度。
- BEFORE / AFTER EVIDENCE　r6l/pacing → r6m/pacing。TEST RESULTS　WebKit、Chromium 觸控及桌面、主頁及直接入口，第二輪全部零着色器連結。PERFORMANCE COMPARISON　主頁 WebKit 第二輪十次操作最大間隔 699 → 27 ms，Chromium 383.2 → 17.4 ms。無額外錄影或同期跑全套測試。初次直達車庫再按山路仍達 599–642 ms。
- QUALITY SCORE CHANGES　未以效能數字做主觀評分。REGRESSIONS　首用未解決。REMAINING ISSUES　直接入口未畫過主頁。NEXT PRIORITY　分開車色、外形及首次效能。VERDICT　PARTIAL PASS。

## ROUND R6n · CURRENT PHASE IMPLEMENT → VERIFY → SELF-REVIEW · CURRENT COMMIT / VERSION dcc33b80 dirty / 043474a2

- OBJECTIVE　銀色長軸 GT 毋須靠拉花辨認，白車肩線可讀。ACTUAL IMPROVEMENTS　以 C++ 後移座艙、延伸低車頂、重建側窗收口、三片側鰭同配合後輪外拱嘅拉花。桌面車房取消額外陽光投影層，山路恢復原有設定，原色資料不變。
- BEFORE / AFTER EVIDENCE　r6h/switch/liner-side.jpg → r6n/view/liner-side.jpg，另有 r6n/view/liner-plain.png，同角度賽道 r6l/fleet/liner-side.jpg → r6n/fleet/liner-side.jpg。r6l/orbit/desktop → r6n/orbit/desktop。
- TEST RESULTS　C++ 六車讀回、選單、桌面及手機、轉色、拉花及路面重入。r6n/studio-light.jsonl 同區無損 PNG 內三通道均 ≥250 嘅面積百分比，門板 51.23 → 0、頭冚 25.75 → 7.78、車肩 71.78 → 12.22。呢啲係局部取樣，互相比較需配合全圖。
- PERFORMANCE COMPARISON　六車 80,168–83,688 三角，未由面數推斷行車 FPS。QUALITY SCORE CHANGES　Owner 未重評。REGRESSIONS　暫未見換色及離開燈房後殘留。REMAINING ISSUES　冷啟動。NEXT PRIORITY　比較首次開啟到可睇車嘅時間。VERDICT　PARTIAL PASS。

## ROUND R6o–p · CURRENT PHASE VERIFY → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / 779c7802、455bcabd

- OBJECTIVE　首次試完車再返 GT、切換戶外，避免成架車卡住幾百毫秒。ACTUAL IMPROVEMENTS　測試兩種直接車房入口準備順序。原本由主頁駛入已經畫過戶外，直入車房就會略過。
- BEFORE / AFTER EVIDENCE　r6l/pacing、r6o/pacing、r6p/pacing 原始逐次操作，數字見 r6r/garage-report.md。TEST RESULTS　WebKit 手機同 Chromium 桌面及手機模擬分開，無錄影。PERFORMANCE COMPARISON　同時準備 GT 同外景後，直接入車房首輪 GT 間距 49.8–53 ms，外景 22.7–28 ms。改到只畫外景，GT 又回升至 297–357.7 ms。
- QUALITY SCORE CHANGES　唔轉換成手感分。REGRESSIONS　只處理外景未解決首次試 GT。REMAINING ISSUES　新開房間時間、重複傳輸。NEXT PRIORITY　用實際快取標頭核對兩款瀏覽器。VERDICT　FAIL（撤回 R6p）。

## ROUND R6q–r · CURRENT PHASE VERIFY → REVIEW · CURRENT COMMIT / VERSION dcc33b80 dirty / d3e46760、ee10b0a8

- OBJECTIVE　開房時準備共用光源，避免載入多餘車檔。ACTUAL IMPROVEMENTS　直入先畫已隨核心遊戲提供嘅 GT 同山路，在真正完成第一幀時顯示車房。啟動畫面寫明正在準備。撤回 R6q 額外預載車檔。
- BEFORE / AFTER EVIDENCE　r6q/cache-probe.json 同 r6r/cache-probe.json，WebKit 由同一款車請求兩次減至一次，Chromium 前後都係一次。r6r/garage-report.md 記錄兩輪換車。TEST RESULTS　T1 227/227，T2 各組，真實操作兩輪、九個版面，17 對圖封包及載入路徑均有證據。按鈕中心可點擊不足以驗證排版。
- PERFORMANCE COMPARISON　WebKit 直入首輪 GT 249 → 57 ms、山路 523 → 33 ms。五個組合第二輪最長間隔 235.4–699 → 19.2–29.5 ms，重複連結 73 → 0。代價係該輪 WebKit 直入解除載入畫面 1,087 → 2,626 ms，着色器後第一個動畫幀 1,722 → 3,162 ms。主選單同快速開始另外測，無將準備加到計時賽。
- QUALITY SCORE CHANGES　仍待實機。REGRESSIONS　獨立覆核發現 951 × 668 車房色板遮住 ORBIT，另見配速差擋住起點牌。REMAINING ISSUES　以真實矩形驗收及重建所有圖片。NEXT PRIORITY　V17。VERDICT　PARTIAL PASS（58e16546 封包停用）。

## ROUND R6s · CURRENT PHASE IMPLEMENT → VERIFY · CURRENT COMMIT / VERSION dcc33b80 dirty / 7987d84a

- OBJECTIVE　平板唔遮字，起步可以同時望到時間、配速差同賽道。ACTUAL IMPROVEMENTS　視角掣按第一粒色板左邊可用闊度排位。普通計時賽嘅配速差跟計時器，保留來源、正負號、顏色、出發時機及特殊賽事原位。
- BEFORE / AFTER EVIDENCE　r6s-red/suite/menu.log 先重現 1025 × 720 畫布衝突。r6r/packaged/orbit/tablet/open.jpg 對 r6s/check/tablet/open.jpg。r6r/starts 對 r6s/starts，手動加速並暫停重開，兩種屏幕各六張。移動畫面有實際拍攝時差，唔加入定點圖庫。TEST RESULTS　425 種闊度通過，T1 228/228。首輪新增測試未將 HUD 加入場景，退出時有未釋放物件，已保留 unit.unattached-hud.log。改用遊戲正常生命週期後重跑無該錯誤。
- PERFORMANCE COMPARISON　功能測試同時處理多項場景，唔用作幀率數字。QUALITY SCORE CHANGES　尚待最終實拍。REGRESSIONS　當前修正點未再見遮擋。REMAINING ISSUES　新封包重新驗證。NEXT PRIORITY　全套實景、存檔、效能及獨立覆核。VERDICT　PARTIAL PASS。

## ROUND R6s · CURRENT PHASE REVIEW → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / 99c195a7（遊戲 7987d84a）

- OBJECTIVE　確認重造車身上路後仍可分辨，轉動車身、換色及開賽時保持相同款式。ACTUAL IMPROVEMENTS　六款車可在同一起點、天氣、視角及畫質比較外觀，另可睇行車實拍。V17 獨立覆核未見阻塞，詳見 final/review.md。
- BEFORE / AFTER EVIDENCE　baseline/ride 對 final/ride，final/before-after.mp4 上格係開工前正式版，下格係 R6s，聲音取自下格。每車 4.4 秒，六段行車最大觀測時間差分別 18、26、0、1、1、52 ms。首輪懸掛未穩定造成起點高度相差一至兩厘米，保留 final/ride-first，重新匹配。另有 44 對開工時版本及 44 對上一輪被拒版本，按候選重新拍攝。
- TEST RESULTS　最後九個版面及起步、原版存檔帶舊鬼車至新版、循環練習、好友比時、連續三場、八架車實際進入及預設設定均有紀錄。PERFORMANCE COMPARISON　第二輪切車最大間隔 18.7–30 ms，五組皆無重複連結。WebKit 直入第一次選 TOFU 達 520 ms，另做 WebGL 診斷約 155 ms，兩者均有 14 次着色器連結。
- QUALITY SCORE CHANGES　自評車身形狀比原版易辨，仍未有 Owner 重新驗收。REGRESSIONS　未解釋嘅首次換車停頓。REMAINING ISSUES　換車時引擎聲底相似，首次操作唔穩定。NEXT PRIORITY　G9 及 P4。VERDICT　PARTIAL PASS。此封包未發布。

## ROUND R7a–b · CURRENT PHASE SPECIFY → IMPLEMENT → VERIFY · CURRENT COMMIT / VERSION dcc33b80 dirty / 5c1e7460 → 5b6aadf2

- OBJECTIVE　聽得出揀咗邊架車，首輪切車減少停頓。ACTUAL IMPROVEMENTS　用 C++17 依每兩轉嘅點火、管長及共鳴合成六款聲。R7a 首輪綠車高轉太似單音，R7b 再平衡進氣噪聲同原本錄音。TOFU 喺直達車房使用現有開場畫面準備兩款材質，無預載整架車。
- BEFORE / AFTER EVIDENCE　r6s/voice-control 同 r7a/voices、r7b/voices，用原生遊戲混音。試聽舊新對比見 r7b/engine-comparison.m4a。同一轉速下綠車主峰附近能量佔比 30.28% → 20.17%，黃車 24.50% → 21.45%。SELF-REVIEW 聽到黃車低沉、綠車密集、銀車連續。高轉仍有共用錄音味道。頻譜改變本身唔代表更好聽。
- TEST RESULTS　r7a/red-unit.log 先重現缺少車聲資源，R7b T1 230/230。八車真實錄影有加速、升檔、收油及制動，六款加速段相對舊聲電平均方根差值絕對值最大 0.57 dB，未有硬削波。GT 同 TOFU 實際沿用原聲。31 個封包檢查無錯配。
- PERFORMANCE COMPARISON　直入第一次轉 TOFU 14 → 4 個連結。WebKit 手機最長間距 520（診斷重測 155）→ 46 ms，Chromium 桌面 121.2 → 48.8 ms，手機 156.4 → 54.4 ms。直入解除開場畫面分別 2226 → 2246、2612 → 3083、2763 → 2892 ms。三個環境啟動都較慢，觀察到嘅係成本轉移。主要賽事入口無加呢段準備。
- QUALITY SCORE CHANGES　未有盲聽或裝置評分。REGRESSIONS　多付首次開車房時間，尤其 Chromium 桌面。REMAINING ISSUES　R7b 只喺隔離副本運行。NEXT PRIORITY　整合並重驗真實封包、缺檔、介面、現有賽事同全圈。VERDICT　PARTIAL PASS。

## ROUND R7c · CURRENT PHASE IMPLEMENT → VERIFY → REVIEW · CURRENT COMMIT / VERSION dcc33b80 dirty / 遊戲 88665a51 / 候選 3048d9a0

- OBJECTIVE　同一個可交付封包驗證六款車、聲音、存檔同賽事連貫。ACTUAL IMPROVEMENTS　將 R7b 已試聽嘅音色放入各自車包，檢查單聲道、循環長度及樣本格式，缺檔回到原聲。直入車房喺開場畫面準備兩種材質，顯示實車時交接。車包下載中只見載入提示。
- BEFORE / AFTER EVIDENCE　baseline 對 r7c 及 r5l 對 r7c 各 44 組定點實拍，最大時間差 180、148 ms。公開頁揀 17 組，最大差 105 ms。release/inputs.log、release/preflight/readback.json 可核對來源及版本。對照聲音由 r6s/voice-control 到 release/voices，六款加速段相差最多 0.56 dB。平均電平及強峰頻率都唔等同人耳音色分數。真實缺檔測試保留車身同原聲並達 109.92 km/h。
- TEST RESULTS　T0、T1 230/230，T2 實體場景 15、路線 50、觸欄 24、出彎 48，賽事、對手、甩尾、追逐、拉力、交通、多人、選單、系列全部完成。T2 無引擎錯誤行。WebKit 九個車房版面、八款車進出、錯誤直連、每日及指定賽事優先權通過。原版實跑 88.449 s，帶 885 個鬼車樣本升級，第二圈 90.849 s 冇覆蓋原紀錄，練習第六彎 3.483 s 後載入完整計時，再重開仍一致。好友兩個隔離瀏覽器 89.799 s 對 89.514 s，結算快 0.285 s，無對外分享。週賽 89.823、96.107、60.039 s，第三場才頒章。貼欄三指重播左右由 10、11 次降至各 1 次，4.4 秒附近車速 41.44、38.34 → 89.48、89.48 km/h。重撞仍見懲罰。10 段 Web Audio 真實混音最高峰值 0.9178，無硬削波。詳見 EVIDENCE_INDEX。
- VISUAL COMPARISON　R6l → 發行候選白車門板近白像素佔比 51.23% → 0%，向光車肩 71.78% → 12.22%。此係材質觀察，唔用作跑分。
- PERFORMANCE COMPARISON　每車聲包連模型 1,151,664 至 1,222,988 bytes，較原版車包細。全圈另報。
- QUALITY SCORE CHANGES　稍後按 16 個維度分開自評。REGRESSIONS　慢速載入測試首次見到銀車完成後請求隔籬車。保留早期失敗紀錄，修正測試以原有鄰車機制為準，WebKit 及 Chromium 共四組重驗。獨立 Sol reviewer 覆核原始碼、34 份成對相片、車包、回退及初次讀回，範圍內無阻塞，提出補充紅車直入換 TOFU。REMAINING ISSUES　初次換車、錄影及正式網址未完成。NEXT PRIORITY　V18–19、P1、P4–5。VERDICT　PARTIAL PASS。

## ROUND R7c · CURRENT PHASE VERIFY → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / 3048d9a0

- OBJECTIVE　V18、V19、V19b。分開比較開工前正式版同上一次被拒收嘅試作，行車時都要睇得到。ACTUAL IMPROVEMENTS　兩段 26.4 秒行車對照、角度選擇、上下同步放大同六款引擎前後實錄。本機對照頁可以揀回原圖，播放時另一個聲源會停。
- BEFORE / AFTER EVIDENCE　[上次試作對今次](../../../evidence/web/evolution-20261219/release/previous/before-after.mp4)、[正式版基線對今次](../../../evidence/web/evolution-20261219/release/before-after.mp4)、[三幀讀秒](../../../evidence/web/evolution-20261219/release/clocks/README.md)、[手機原先](../../../evidence/web/evolution-20261219/release/viewer-ratio/mobile-opening.jpg)及[手機放大](../../../evidence/web/evolution-20261219/release/viewer-zoom/mobile-opening.jpg)。
- TEST RESULTS　兩段各 792 幀，同一條路上格及下格分別錄製，六款車各 4.4 秒。36 對 HUD 人工讀數，兩套最大分別 30、16 ms。疏落嘅遙測最大差 229、189 ms。桌面 48 個版本及鏡位組合，另查開啟同全圖。手機 390 同窄屏可換六車、六段錄音，含音訊影片在桌面及手機 390 另驗。無向外站遙測。
- PERFORMANCE COMPARISON　P5。白車黃昏有兩次錄影間距 184、568 ms，保留 release/ride-gap 及 ride-gap-2。單獨重錄原始間距最多 36 ms。唔錄影嘅 Chromium Metal 完整圈，舊及新都平均 60，最慢 1% 51.41 → 51.72，P99 19.1 → 18.9 ms，最大 24.6 → 21.8 ms。未重現當時長間距，原因未確定。無宣稱遊戲本身加速。
- QUALITY SCORE CHANGES　閱讀工具唔計入遊戲分。REGRESSIONS　初次合併影片不足 792 幀，修正取樣長度。首版手機比例錯誤亦已修正。REMAINING ISSUES　兩次獨立駕駛車輪及粒子會有細微差異。NEXT PRIORITY　P1、P4。VERDICT　PASS（V18–19b 同 P5 診斷範圍，SELF-REVIEW）。

## ROUND R7c · CURRENT PHASE VERIFY → REVIEW · CURRENT COMMIT / VERSION dcc33b80 dirty / 3048d9a0

- OBJECTIVE　P1、P3–4 首輪發行測試。ACTUAL IMPROVEMENTS　直入白車車房轉 TOFU 嘅首輪連結數 14 → 4，重複選車及轉場七條路線全部 0 次新連結。無將延遲移到一段固定等待。
- BEFORE / AFTER EVIDENCE　[換車首輪及再試](../../../evidence/web/evolution-20261219/release/garage-report.md)同[行車](../../../evidence/web/evolution-20261219/release/performance.md)。TEST RESULTS　獨立覆核提到嘅 GT 直入，WebKit 轉 TOFU 最長 208 ms，Chromium 159.2 ms。七組第二輪最大 18–36.8 ms。Chromium 實際按下油門至畫面按鈕亮起 10/10，19.45 → 20.90 ms 中位，放開歸零。唔包括實體屏幕延遲。
- PERFORMANCE COMPARISON　首四圈新版平均 59.94–60，1% Low 42.27–48.59，P95 全部 19 ms，P99 19–20 ms，最慢 55 ms。起跑中位 7003 → 9170 ms，+30.9%。舊版係同一日較早時測，負載差異要查清。沒有中途降畫質或連結 shader。
- QUALITY SCORE CHANGES　暫不提高穩定性分數。REGRESSIONS　首輪雨夜 65.465 秒時 55 ms，第二輪整圈最多 27 ms。首輪最近一次貼圖上載在 65.020 秒，未足以確認因果。REMAINING ISSUES　啟動慢及首輪長間距。NEXT PRIORITY　同時段舊新各四次，車庫兩款瀏覽器各四對。VERDICT　FAIL（首次載入預算及雨夜長幀，原始證據保留）。

## ROUND R7c · CURRENT PHASE VERIFY → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / 3048d9a0

- OBJECTIVE　P1 同時段對照。ACTUAL IMPROVEMENTS　將首次異常條件同可重複情況分開量度。此輪無改動遊戲。
- BEFORE / AFTER EVIDENCE　[首輪](../../../evidence/web/evolution-20261219/release/performance-first.md)、[交錯紀錄](../../../evidence/web/evolution-20261219/release/logs/paired-laps.log)、[逐段開場時間](../../../evidence/web/evolution-20261219/release/performance.md)。相同 WebKit、同一款 GT、相同畫質。日間兩次舊新分別為 7202 → 6482、6313 → 6692 ms。雨夜兩次 9242 → 9326、9085 → 9347 ms。
- TEST RESULTS　重跑四圈都無動態降檔、GO 後連結 shader、>50 ms 或引擎錯誤。新版兩次雨夜最大間隔都係 22 ms。PERFORMANCE COMPARISON　此組導航至 GO 中位數 8143.5 → 8009.0 ms（−1.7%）。新版日夜四圈平均 60，1% Low 48.50–50.65，P95 19，P99 19–20 ms，最慢 29 ms。首輪雨夜 55 ms 事件前後嘅 draw 同圖元數無尖峰，四次雨夜之中只見一次。無足夠證據歸因到某一個程式或硬件。
- QUALITY SCORE CHANGES　唔按呢 1.7% 變化提高評分。REGRESSIONS　首次四圈失敗保留，重複對照符合速度及載入預算。REMAINING ISSUES　載入波動、iPhone 發熱及觸控。NEXT PRIORITY　P4、P2、六款車、P6。VERDICT　PASS（重測範圍，SELF-REVIEW）。首輪及重測不混合。

## ROUND R7c · CURRENT PHASE VERIFY → REVIEW · CURRENT COMMIT / VERSION dcc33b80 dirty / 99c195a7 對 3048d9a0

- OBJECTIVE　P4。直入白車再切換到 TOFU，唔將等候轉移到入房。ACTUAL IMPROVEMENTS　TOFU 首次由 14 個程式連結減至 4，直接開到白車嘅畫面準備有少量額外成本，無改變正常起跑流程。
- BEFORE / AFTER EVIDENCE　[四對交替，每款瀏覽器八次](../../../evidence/web/evolution-20261219/release/launch-ab/report.md)。TEST RESULTS　每次開新瀏覽器，按 Orbit、黃車、藍車、TOFU。16 份紀錄均收到目標車包，無腳本或網絡錯誤。
- PERFORMANCE COMPARISON　WebKit 第一次換 TOFU 最長間距中位 131.5 → 45.5 ms，開場 2029 → 2133 ms，收到白車包至準備完 591 → 622 ms。Chromium 換 TOFU 128.2 → 42.1 ms，開場 2273 → 2343 ms，收到白車包至準備完 605 → 638 ms。
- QUALITY SCORE CHANGES　只評以上路徑。REGRESSIONS　開場時間分別多 104 ms 及 70 ms。兩版亦有聲音差異，唔將開場差額全歸因到預備程式。REMAINING ISSUES　主選單及紅車直入測量仍有約 128–208 ms 嘅第一次切換。NEXT PRIORITY　V20 同整場回歸。VERDICT　PASS（P3–4 本機範圍）。

## ROUND R8a–f · CURRENT PHASE SPECIFY → IMPLEMENT → VERIFY → ITERATE · CURRENT COMMIT / VERSION dcc33b80 dirty / 35356ec5

- OBJECTIVE　直接用手機睇車身、光影同引擎聲，保留一般遊戲嘅載入時間。ACTUAL IMPROVEMENTS　比較頁可以揀車及角度，播放當時車款嘅行駛畫面，跳段選其他車，同一鍵返回相片及車房。六段只喺按播放後取檔。圖示採用主站原檔。
- BEFORE / AFTER EVIDENCE　[只有相片](../../../evidence/web/evolution-20261219/release/preflight/liner-comparison.jpg) · [相片及行車入口](../../../evidence/web/evolution-20261219/road-film/f-range/playback/phone-gallery.jpg) · [手機直屏](../../../evidence/web/evolution-20261219/road-film/f-range/playback/phone-ready.jpg) · [橫屏](../../../evidence/web/evolution-20261219/road-film/f-range/playback/landscape-ready.jpg) · [六款原始與手機靜幀](../../../evidence/web/evolution-20261219/road-film/f/inspection/)。
- TEST RESULTS　792 幀原速，上下兩次各自駕駛。26.4 秒，原聲 AAC 封包相同。新包逐一核對 80 份不變檔案，僅比較頁新增連結及圖示參照，再加八個檔案。WebKit 320、390、844 及 Chromium 1280 實測，冇影片預先載入，瀏覽器圖示 360 × 360、Apple 圖示 180 × 180 都成功讀回。另驗銀車車房至正常起步、GT 快速試玩。
- PERFORMANCE COMPARISON　手機影片 79,610,191 → 10,129,562 bytes，無改速，時間標記最大差 0.333 ms。相同大小逐格 SSIM 0.941471。林蔭下路面紋理比大檔略軟，遊戲內細節不變。此數字唔代表行車 FPS。
- QUALITY SCORE CHANGES　無當成遊戲畫質或內容加分。REGRESSIONS　首版時間刻度差令部分幀同上一幀比較，修正配對後 SSIM 仍只有 0.932081。改用兩輪編碼。C 版自然轉章時車名落後，D 版純 200 回應令 Chromium 錯播第一架，E 版比較頁漏網站圖示。保留失敗及重驗。F 版以播放位置同步，無分段支援先用整段回退，支援分段時不走回退。REMAINING ISSUES　只回應 200 嘅主機首次播放可能取消原始串流，再整段要求一次；iPhone 硬件實測待驗。NEXT PRIORITY　P2、六車、P6、正式網址。VERDICT　PASS（V20 本機，SELF-REVIEW）。

## ROUND R8f · CURRENT PHASE VERIFY → REVIEW → SPECIFY · CURRENT COMMIT / VERSION dcc33b80 dirty / 35356ec5

- OBJECTIVE　P2、V8 終點。可讀嘅過線結果，唔阻斷最後一秒操作。ACTUAL IMPROVEMENTS　一般對戰、追逐、守位同車流重用計時表及預備好嘅字，舊有大批字圖上載喺終點明顯減少。四種都可以跑到結算。
- BEFORE / AFTER EVIDENCE　[開工時追逐](../../../evidence/web/evolution-20261219/baseline/mode-laps/chase-finish.jpg)及[R8f](../../../evidence/web/evolution-20261219/release/mode-laps/chase-finish.jpg) · [四場新舊原始幀](../../../evidence/web/evolution-20261219/release/performance.md) · [首兩個時間閘](../../../evidence/web/evolution-20261219/gates/audit/first-splits.md) · [守位原始間隔](../../../evidence/web/evolution-20261219/release/mode-laps/lead.json)。
- TEST RESULTS　舊新各四場，實際版本配對。無錯誤、額外 WebGL 連結或中途降檔。PERFORMANCE COMPARISON　對戰、車流、追逐、守位四種最後一秒最慢間距分別為 152 → 24、129 → 28、213 → 33、273 → 51 ms。結算前最後一秒起計嘅貼圖上載由 141 → 11、99 → 2、153 → 11、145 → 2。只計最後 300 ms 時，四場新版均為兩次。呢兩個時間窗唔可混用。
- QUALITY SCORE CHANGES　穩定度持平。REGRESSIONS　守位全程最慢 56 ms，1% Low 36.1。整場平均 59.86 仍然有兩處過 50 ms。REMAINING ISSUES　首個時間閘對戰、車流、追逐、守位上載 20、16、20、20 次。閘位同交通提示共享文字與時鐘，須測有比較紀錄時會否錯配。稍後測得機器背景負載亦有波動，唔可以單憑時間相近推論全部長幀原因。
- NEXT PRIORITY　R9 G10、V21、P7，保留 R8f 原包及失敗。VERDICT　FAIL（守位未過本機時間預算，暫緩發布）。

### ROUND R9a　VERIFY → REVIEW → ITERATE

- CURRENT COMMIT / VERSION　dcc33b80 加工作樹，遊戲 edc6bbc0。OBJECTIVE　爭位時空出前方路線，同時睇到 CP、貼尾及車流。ACTUAL IMPROVEMENTS　分開計時點、超車同接觸提示，唔影響前方路線。
- BEFORE / AFTER EVIDENCE　[黃昏守位上下格](../../../evidence/web/evolution-20261219/gates/r9a/checkpoint.mp4)、[實際車流第二場](../../../evidence/web/evolution-20261219/gates/r9a/earned-27/traffic.webm)、[獨立審核範圍](../../../evidence/web/evolution-20261219/gates/r9a/review.md)。
- TEST RESULTS　四個模式、英文窄屏暫停、摺屏及桌面影像通過。第二場兩閘 −1.900、−0.175 秒及 1 次超車、10 次接觸同畫面一致。PERFORMANCE COMPARISON　R9a 未計時，錄影唔用作效能證據。QUALITY SCORE CHANGES　暫不加分。
- REGRESSIONS　覆核未見新增玩法回歸。REMAINING ISSUES　有比較數據仍顯示未有對照，舊 R8 同樣有。NEXT PRIORITY　G10b、V21b。VERDICT　PARTIAL PASS。

### ROUND R9b　IMPLEMENT → VERIFY → REVIEW · 2026-12-20 UTC

- CURRENT COMMIT / VERSION　現有 dcc33b80 加工作樹，遊戲 921519ae，附靜態實拍後 0b98643c。OBJECTIVE　完成比賽要識讀自己每段輸贏，修正終點後仍會加計接觸。沿用已核實六架車模、音色同物理設定。
- ACTUAL IMPROVEMENTS　累計閘及結算分段分開解讀，從寫入前嘅最佳行車時間計差。衝線後車流繼續行駛，但唔再改過車、碰撞或推車。保留三個原有操作。一般單人計時同好友比較沿用原流程。
- BEFORE / AFTER EVIDENCE　[車流第二場舊結算](../../../evidence/web/evolution-20261219/gates/r9a/earned-27/defend-finish.jpg) · [新結算](../../../evidence/web/evolution-20261219/gates/r9b/earned-27/defend-finish.jpg) · [對戰刷新個人最佳、仍輸畀對手](../../../evidence/web/evolution-20261219/gates/r9b/earned-duel/defend-finish.jpg) · [有效重跑紀錄](../../../evidence/web/evolution-20261219/gates/r9b/earned.md)。同車同路線同操控方法，獨立駕駛，結果時間按各自紀錄。畫面改善以比較欄出現、數字及提示正確判斷。
- TEST RESULTS　[雙錯重現](../../../evidence/web/evolution-20261219/gates/r9b/engine-red-tally/traffic.log)及[修正後](../../../evidence/web/evolution-20261219/gates/r9b/engine-green/traffic.log)頭兩次用上一版 build_info 標記做無畫面引擎測試，最終匯出另驗。Chromium 車流 92.245 → 93.338 秒，三段 −1.525、+2.515、+0.103，總差 +1.093。對戰有意畀對手先行，次場刷新紀錄 97.809 → 89.409 秒，差值 −6.908、−1.033、−0.459，勝負欄仍記錄對手贏 5.03 秒。兩組都無操作存檔。
- PERFORMANCE COMPARISON　錄影階段唔評幀率。[30 個獨立 PCK](../../../evidence/web/evolution-20261219/r9/logs/packs.log) 同 R7c、R9a 逐個一致，清單另計。QUALITY SCORE CHANGES　產品完整度 75 → 76（作者主觀，補回結算與行車落差）。REGRESSIONS　首批驗照時 TOFU 停車高度出現 0.01 m 偏差，[原樣保存](../../../evidence/web/evolution-20261219/r9/logs/photos.log)，重新擷取後跟兩個基準位置、視場及畫質一樣，兩組各 44 對以及 17 對公開相片[通過](../../../evidence/web/evolution-20261219/r9/logs/reshoot.log)。
- REMAINING ISSUES　[獨立覆核](../../../evidence/web/evolution-20261219/gates/r9b/review.md) 當時缺少舊存檔、重破及完整回歸，後續按實際證據補上。NEXT PRIORITY　完成模式、公開影片、進場、連玩與效能覆核。VERDICT　PARTIAL PASS。

### ROUND R9b　VERIFY · 有效重試及比較影片

- CURRENT COMMIT / VERSION　dcc33b80 工作樹，遊戲 921519ae，圖庫 0b98643c，連同行駛影片 4033b323。OBJECTIVE　新車要喺開緊、入隧道、下雨、過彎時認得出。對手、車流同分段亦要讀得清。
- ACTUAL IMPROVEMENTS　保留六車重建、改良嘅輪拱、車窗、泵把、尾燈同玻璃反光，計時閘移到地圖旁。由相片睇同一部車嘅實拍，再打開車房。
- BEFORE / AFTER EVIDENCE　[原正式版同新車](../../../evidence/web/evolution-20261219/r9/before-after.mp4) · [前次試作同新車](../../../evidence/web/evolution-20261219/r9/previous/before-after.mp4) · [黃昏守位](../../../evidence/web/evolution-20261219/gates/r9b/checkpoint.mp4) · [有效重試](../../../evidence/web/evolution-20261219/gates/r9b/earned.md)。
- TEST RESULTS　[引擎完整回歸](../../../evidence/web/evolution-20261219/r9b/suite/full-run.log) 同 [額外舊資料測試](../../../evidence/web/evolution-20261219/gates/r9b/engine-final/versus.log) 通過。[兩版存檔](../../../evidence/web/evolution-20261219/r9/player.md) 保留 89.468 秒同 895 個鬼車樣本。完成三關週賽，最後一關先獲章。另一隔離使用者跑邀請慢 781 ms，分段正確。
- PERFORMANCE COMPARISON　今次只比較影片品質。六章原速片 [取樣](../../../evidence/web/evolution-20261219/r9/clocks/README.md) 最多相差 17 ms，同前次試作比最多 19 ms。手機用檔 [10,133,210 bytes，平均 SSIM 0.941508](../../../evidence/web/evolution-20261219/r9-film/a/pack.log)。[逐車](../../../evidence/web/evolution-20261219/r9-film/a/chapter-ssim.log) 0.92456–0.95576，部分高速樹葉及路面比本機大檔略軟。只係影片壓縮，冇改遊戲畫質設定。
- QUALITY SCORE CHANGES　無憑影片或時差加分。REGRESSIONS　四場車流重試有過車同接觸，[額外一次](../../../evidence/web/evolution-20261219/gates/r9b/coverage.md) 無超車，觸發條件斷言失敗。保留原始結果，該場相片只證明接觸與 CP2 同時可讀。
- REMAINING ISSUES　各模式同車款全圈時間、連玩、正式讀回同 T5。NEXT PRIORITY　P7、P1、P2、P5。VERDICT　PARTIAL PASS。

### ROUND R10a–e　SPECIFY → IMPLEMENT → VERIFY → REVIEW → ITERATE · 2026-12-20 UTC

- CURRENT COMMIT / VERSION　dcc33b80 dirty，開工正式 abed0f64、前次試作 921519ae、遊戲 fa916039、圖庫 8fc01d8c、連影片 aafe4b7c。
- OBJECTIVE　Penny 指 07 像七人車，要求保留銀色 08。另指定參考早期三門 AE86，用自己嘅 C++ 重做 05。
- ACTUAL IMPROVEMENTS　07 頂部直段由 2.184 縮至 1.289 m，車高由 1.510 降至 1.356 m，取消後門、改斜背、重做尾翼支點。05 以 C++17 自家截面製作車體、輪拱、黑白分色及八輻輪。車房實際升降兩盞燈，深色車門改用淺字。保留兩架車舊有輪位、操控、聲音及存檔。圖庫有七車，手機只喺按播放後先取影片。
- BEFORE / AFTER EVIDENCE　[05 兩個車房角度](../../../evidence/web/evolution-20261219/r10e/pairs/tofu-studio.jpg) · [07 同角度](../../../evidence/web/evolution-20261219/r10e/pairs/pod-studio.jpg) · [兩車實錄 8.8 秒](../../../evidence/web/evolution-20261219/r10/previous/pod-tofu.mp4) · [42 對時鐘](../../../evidence/web/evolution-20261219/r10/clocks/README.md)。上格係前次試作，下格係今次，直接遊戲錄影，兩次分開執行。
- TEST RESULTS　[R10e 全套引擎檢查](../../../evidence/web/evolution-20261219/r10e/suite/full-run.log) 及 [原始車包檢查](../../../evidence/web/evolution-20261219/r10/logs/packs-e.log)。八款車從 [WebKit 車房落場](../../../evidence/web/evolution-20261219/r10/direct/results.json)。[九種畫面](../../../evidence/web/evolution-20261219/r10/orbit/)。[播放器普通讀取](../../../evidence/web/evolution-20261219/r10-film/a/phone.log) 同[範圍請求](../../../evidence/web/evolution-20261219/r10-film/a-range/phone.log) 各四種尺寸。
- PERFORMANCE COMPARISON　暫列傳輸成本。05 及 07 分包較開工時各自少 108,064 及 677,352 bytes。07 較 R9b 多 53,264 bytes。其他 28 個選配包完全吻合。呢啲數字只反映檔案大小。
- QUALITY SCORE CHANGES　[獨立 Sol 覆核](../../../evidence/web/evolution-20261219/r10/review.md) 車模及車房行為 Approved with minor notes，補紅藍車實拍，未有人手試玩評分，無調高整體分數。
- REGRESSIONS　保留鏡面尺寸、燈組初次測試、首版影片畫質 0.937725 及六車數量假設嘅失敗記錄。改用較慢嘅離線壓縮、依車數核對每張封面及完整清單。最後影片 10,308,950 bytes，整體 SSIM 0.943402，聲音封包一致。個別片段低於整體目標，[逐段結果](../../../evidence/web/evolution-20261219/r10-film/a/chapter-ssim.log) 分開列出。
- REMAINING ISSUES　完整圈、連續遊玩、更新路徑、正式讀回及實機。NEXT PRIORITY　驗證最終發行包。VERDICT　PARTIAL PASS。

### ROUND R10e · 車房停頓、模型同對戰覆核

- CURRENT PHASE　VERIFY → REVIEW → ITERATE。CURRENT COMMIT / VERSION　dcc33b80 dirty，遊戲 fa916039，實際量度包 aafe4b7c。
- OBJECTIVE　核對 05 同 07 換車、黃昏領航、過計時閘同啟動時間，查首次車房錄影兩個停頓。
- ACTUAL IMPROVEMENTS　交付七車實錄連聲音同兩款新車嘅操作示範。05 車房按頭燈實際收合，賽道仍升起，07 使用單門競技輪廓。量度無改遊戲設定或畫質。
- BEFORE / AFTER EVIDENCE　[兩車實際輸入](../../../evidence/web/evolution-20261219/r10/pedals.md)、[舊新車房單獨量度](../../../evidence/web/evolution-20261219/r10/switch-audit/README.md)、[霧燈同揭燈示範](../../../evidence/web/evolution-20261219/r10/lamps/lamps.mp4)、[守位、對戰、車流、追逐](../../../evidence/web/evolution-20261219/r10e/matching.md)。
- TEST RESULTS　[玩家紀錄](../../../evidence/web/evolution-20261219/r10/player.md) 由開工正式版嘅 89,232 ms 及 893 個鬼車取樣，跨版跑完整場、練習再讀回，一致。三場週賽中途重開成功，最後一場先派章。12 個實際駕車場景、10 組比賽及音效事件。獨立覆核後各項再驗為 SELF-REVIEW。
- PERFORMANCE COMPARISON　[七種車房進入方式](../../../evidence/web/evolution-20261219/r10/garage-report.md) 首次換 05 最長 26 ms、07 最長 19 ms。第二輪無連結新 shader。[第一次完整黃昏圈](../../../evidence/web/evolution-20261219/r10/two-cars/first.md) 05 同 07 新舊平均均為 60 FPS，P99 19 ms。[07 三對](../../../evidence/web/evolution-20261219/r10/two-cars/start.md) 到起步時間中位由 8,433 到 8,554 ms，+1.4%。4 個競賽模式今版平均 60 FPS，最慢 1% 47.35–49.37，最慢幀 30 ms。首閘由 R8f 16–20 個貼圖上載到今版 0。
- QUALITY SCORE CHANGES　無調高原主觀評分，分開列出畫面、機械燈、封包同驅動測試。
- REGRESSIONS　首次攝錄有 1,331 同 607 ms 間距。隔離後兩版最大各 84 ms，無以單次重錄判定已經修復。第一對 07 較慢 1,065 ms，後兩次為 -653、+41 ms。R8f 原始追逐參照曾有 52 ms。先前車流進行中測試環境中止，保留前兩場完整圈並以同一發行包從車流續跑，無將中止當成通過。
- REMAINING ISSUES　同一分頁六場、開工版對照、正式發布讀回同實體 iPhone。NEXT PRIORITY　P6、P1、P2、R1b。VERDICT　PARTIAL PASS。

## R10e　全圈同連玩

| 欄位 | 紀錄 |
|---|---|
| ROUND / CURRENT PHASE | R10e · VERIFY → REVIEW |
| CURRENT COMMIT / VERSION | dcc33b80 加現有工作樹。遊戲 fa916039，連相片 8fc01d8c，連實拍 aafe4b7c |
| OBJECTIVE | 車身、揭燈及比賽回饋交付時保持既定畫質同操控，覆核車種、黃昏、雨夜及多場遊玩 |
| ACTUAL IMPROVEMENTS | 兩款新車同既有駕駛循環可由同一個套件運作，相關播放頁另按需要載入。量度過程無更改遊戲功能 |
| BEFORE / AFTER EVIDENCE | [05 機械燈](../../../evidence/web/evolution-20261219/r10e/pairs/tofu-popup.jpg) · [07 外形](../../../evidence/web/evolution-20261219/r10e/pairs/pod-studio.jpg) · [實際行駛](../../../evidence/web/evolution-20261219/r10/previous/pod-tofu.mp4) · [連玩截圖](../../../evidence/web/evolution-20261219/r10/continuous/report.md) |
| TEST RESULTS | [引擎](../../../evidence/web/evolution-20261219/r10e/suite/full-run.log) T1 230/230、T2 15/15、路線 50/50、護欄 24、出彎 48 均無失敗。[車模一致性](../../../evidence/web/evolution-20261219/r10/logs/availability.log) 七輛吻合。六場同頁結算、重試、換路無中斷。此輪量度係 SELF-REVIEW |
| PERFORMANCE COMPARISON | [完整 22 組](../../../evidence/web/evolution-20261219/r10/metrics.md) 新版各場平均約 60 FPS，1% low 最低 46.78 FPS，P95 / P99 最高 20 / 21 ms，最大 30 ms。四個主場起步中位 6,776 → 6,925 ms。觸控各 10 次全部回應，放開後歸零 |
| QUALITY SCORE CHANGES | 未經真人重評，無變動 |
| REGRESSIONS | 05 雨夜 1% low 47.95 → 46.78 FPS、P99 20 → 21 ms。07 黃昏最慢幀 22 → 27 ms。輸入最慢 19.90 → 35.40 ms，仍符合門檻。六場結算最後 RSS 較早舊版高，另列 P6b |
| REMAINING ISSUES / NEXT PRIORITY | 查清緊接時段嘅記憶體對照、更新及正式回讀，實體 iPhone T5 未驗 |
| VERDICT | PARTIAL PASS |

## R10　正式站結案

| 欄位 | 紀錄 |
|---|---|
| ROUND | R10 · V22、V23、V23a、V24、V24b、P6b、P6c、R1b |
| CURRENT PHASE | VERIFY → REVIEW → ITERATE → 正式發布及讀回 |
| CURRENT COMMIT / VERSION | dcc33b80 加工作樹。2026-12-20 06:02 UTC 正式包 cbc0c86e，遊戲 fa916039，拍攝來源圖庫 8fc01d8c。未 commit、未 push |
| OBJECTIVE | 05 保留黑白斜背及機械揭燈特徵，07 避免七人車輪廓。確保選車時唔會認錯車，保留原有遊戲記錄 |
| ACTUAL IMPROVEMENTS | C++17 離線製作兩個原創車身同輪組，05 車房試揭燈、深漆轉淺字，07 短頂及斜尾翼。兩架由正式站車房可直接出賽。圖庫顯示嘅車號同遊戲一致，影片分開顯示章節 |
| BEFORE / AFTER EVIDENCE | [05 同角度](../../../evidence/web/evolution-20261219/r10e/pairs/tofu-studio.jpg) · [07 同角度](../../../evidence/web/evolution-20261219/r10e/pairs/pod-studio.jpg) · [兩架實錄](../../../evidence/web/evolution-20261219/r10/previous/pod-tofu.mp4) · [燈組](../../../evidence/web/evolution-20261219/r10/lamps/lamps.mp4) · [正式站](../../../evidence/web/evolution-20261219/r10/live-report.md) |
| TEST RESULTS | 兩款車模型及操作獨立覆核通過並附輕微建議，已補深色截圖。A 最初五款車位標示錯置，保留失敗。B 修正後，兩個 HTML 之外 92 項完全一致。93 個公開資源逐一吻合，重載後轉向 4、制動 1、路線關閉及正確車包俱在。正式站播放四個尺寸零預載、零錯誤，另驗兩張指定車款直入連結 |
| PERFORMANCE COMPARISON | 22 對實際完整圈詳見 R10e。P6b 舊先新後 renderer / GPU 進程 RSS 中位差 +145.9 / +70.7 MiB，P6c 新先舊後為 −55.9 / −34.2 MiB。物理佔用中位差 +24.5 / +9.5 MiB，未超調查門檻。量度用 Mac 瀏覽器，兩個顯示頁變動無重新量度遊戲幀率 |
| QUALITY SCORE CHANGES | 維持上次 16 項評估，無將審核、性能或網站通過率當成真人評分 |
| REGRESSIONS | 05 雨夜最慢 1% 下降 1.17 FPS，主場起步中位增加 149 ms。P6b 超線保留，P6c 未見同等幅度實際佔用差，唔作零風險推斷。初次並行錄影大間距未能獨立重現 |
| REMAINING ISSUES | iPhone 實體硬件、主畫面、長玩熱度及玩家偏好未驗。無更改或使用真實玩家資料 |
| NEXT PRIORITY | 有實機時照 [T5](../../IPHONE_TEST_CHECKLIST.md) 進行首啟動、連跑、觸控同聲音驗收 |
| VERDICT | PARTIAL PASS |
