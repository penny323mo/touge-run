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

## R11-0　2026-12-24　DISCOVER → PLAN

源碼 23eaf7d，正式包 cbc0c86e。實際玩兩隻遊戲，記錄手機預設畫質、日落逆光、路旁細節及時速變化。先核對 94 項發行清單，獨立保存快速試玩、油門及煞車錄影、13 組固定鏡頭，無改動玩家內容。第一輪並行截圖超時，獨立重試全部成功。完整圈另列。狀態 PARTIAL PASS，未驗證嘅真機觀感保留 UNVERIFIED。下一輪先實作 V25–26。

### R11a–d　手機追車視角及街面　2026-12-24

| 欄位 | 實際結果 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11a–d · IMPLEMENT → VERIFY · 23eaf7d 隔離試作，未發布 |
| OBJECTIVE | 低陽受地形遮擋，近處有速度參照，中遠景有層次，城市逐間店有空間 |
| ACTUAL IMPROVEMENTS | 按樹卡透明度和大廈位置離線投影，天空加入現有雲層，側光連動車身，電桿、護坡及盤山樓群。刪除鏡頭前白色飛線，改按車速取樣近處材質，低檔及穩定鏡頭關閉。 |
| BEFORE / AFTER EVIDENCE | r11/base、trial-a、trial-b、trial-c、trial-d。山路 90 m、253 m，市區 72 m、65 m。study/showcase 與 trial-d/showcase 為兩版夜街側視角。探索圖於 GO 後約 1.8 秒，正式驗收用 5.5 秒。 |
| TEST RESULTS / PERFORMANCE COMPARISON | R11a 初輪單元通過，C/D 各鏡頭無瀏覽器錯誤。90 m 山路繪圖 239 → 243，市區 267 → 267。P9 尚未完成，無效能結論。原版夜圈有 62 ms 單幀，重跑最大 26 ms，兩份保留。 |
| QUALITY SCORE CHANGES | 暫不重評，等最終版本 |
| REGRESSIONS / REMAINING ISSUES | A 版夕陽過曝，B–C 修正。C 版多間店受到牆身遮擋，D 按各店實際牆線修正。需補反向、長圈、觸控、前景動態及真機。 |
| NEXT PRIORITY / VERDICT | G11 車流。PARTIAL PASS |

### R11e–m　2026-12-24　車流、首頁及追近判斷

| 項目 | 收據 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11e–m · VERIFY → REVIEW · 基於 23eaf7d，測試匯出 e301c6e2。原正式站 cbc0c86e |
| OBJECTIVE | 令新玩家即刻接觸車流，令車尾有足夠線索辨認速度同可用空間，首頁交接連貫 |
| ACTUAL IMPROVEMENTS | 加日落車流，乾淨貼身可連續計數。三部普通車由 C++ 重建，變速會轉輪、減速著燈、按明暗及隧道變化。快速追近時由小型提示幫玩家辨認距離，保留原有盲區，唔推車唔煞車。用同一個實時車房嘅首幀，交接後仍然緩慢運鏡。 |
| BEFORE / AFTER EVIDENCE | r11/trial-f/traffic/run-event1.jpg → trial-k/traffic/run-event1.jpg，約 6.85 s。trial-h/home → trial-k/landing/*.jpg 及 wide-handover.webm。trial-k/closing/before-5950.jpg → trial-m/closing/chase-5950.jpg，同為 6,049 ms。 |
| TEST RESULTS | 240 個單元，包括 21 條路、1,054 支電桿、16,604 個外露坡位。TRK-02 變線 7/7 無撞、2 次貼身、651 個減速樣本均著燈。追尾前 1.90 s 出現提示。48 組出彎重試通過。WebKit 追車、車頭及暫停恢復分開驗。 |
| PERFORMANCE COMPARISON | 車流包 2,483,148 → 508,920 bytes，單車 4,772–4,852 個三角形，428 個投影三角形。唔用可見幾何量推斷幀率。新版全圈數據未齊。 |
| QUALITY SCORE CHANGES | 自評街車 51 → 73。車燈、車輪及車色可分辨，仍然只有三個車身，未驗玩家重玩行為。 |
| REGRESSIONS | R11h 手機直向裁走車頭，R11i 平板遮擋，R11k 已修。R11l 原生跨輪測試發現型別解析失敗，修正後再驗。中文缺字、驗證過早假設 4.5 秒未追近，已按實拍同字庫調整。失敗檔案分開保留。 |
| REMAINING ISSUES / NEXT PRIORITY / VERDICT | 等待固定版完整回歸、效能、同來源升級、獨立覆核及發布讀回。真機未驗。PARTIAL PASS |

## R11n　2026-12-24

| 項目 | 收據 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11n · VERIFY → REVIEW → ITERATE · 23eaf7d 上嘅隔離改動。遊戲 d8477f38，舊正式包 cbc0c86e |
| OBJECTIVE | 消除森林牆頂穿樹，令車流、護坡、氣氛及進場改動喺實際畫面同操作上有證據 |
| ACTUAL IMPROVEMENTS | 保留同一棵樹嘅位置及影，喺 TRK-02 約 506 m 兩邊漸低護坡。加 23 組本機原圖對照、6 組手機滑動對照同原速行駛實錄 |
| BEFORE / AFTER EVIDENCE | [23 組原圖](../../../evidence/web/evolution-20261224/r11/all-scenes.html) · [穿牆](../../../evidence/web/evolution-20261224/r11/candidate1/banks/forestBank.jpg) → [修正](../../../evidence/web/evolution-20261224/r11/candidate/banks/forestBank.jpg) · [追近](../../../evidence/web/evolution-20261224/r11/candidate/closing/chase-5950.jpg) → [連續兩次](../../../evidence/web/evolution-20261224/r11/candidate/sunset/run-clear2.jpg) |
| TEST RESULTS | C++ 7 架玩家車、3 架街車、21 條賽道太陽遮罩重建對照通過。T0、240 項單元、15 項場景、50 項路線、24 組擦欄、48 組出彎同其餘 T2 全數通過，無引擎錯誤。獨立檢查後補嘅 V27 由 239/240 到 240/240，16 條有護坡路線都符合基點限制。沿中線實跑兩個有效成績 93,046 / 93,190 ms，重新載入及重試正確保留前一場。 |
| PERFORMANCE COMPARISON | 基本包 22,769,884 → 23,018,240 bytes。WebKit 煞車測試舊 59.41 → 29.13 → 51.74，新 60.40 → 29.61 → 51.00 km/h，取樣偏差 8–25 ms，唔解讀為性能改變。完整圈另列 |
| QUALITY SCORE CHANGES | 視覺 SELF-REVIEW，上輪街車 73 維持。護坡只修正局部穿插，無獨立加分 |
| REGRESSIONS | 雨夜與黃昏兩組車流初次取樣偏差超出限制，保留原圖後首輪補拍都符合。直屏轉橫唔會自己起跑，測試改成等候遙測就緒並實按「繼續」。匯入測試產生 4 份圖片索引，打包器拒收，移出隔離索引後 45 個遊戲檔案完全符合原校驗。上下對照片第一次超出檔案限制，第二次保留所有幀重新編碼 |
| REMAINING ISSUES / NEXT PRIORITY / VERDICT | 連續重試、跑圈表現、揀線對照、正式包同升級測試仍需完成。PARTIAL PASS |

## R11o　由行車選線發現終點假障礙　2026-12-24

| 項目 | 觀察 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11o · VERIFY → REVIEW → ITERATE · 23eaf7d 上嘅隔離修改，第一個完整封裝 2ff951f6，遊戲 d8477f38。未發布此包 |
| OBJECTIVE | 檢查超車回饋、揀線回報、圖庫、首載同連玩穩定性 |
| ACTUAL IMPROVEMENTS | 日間 TRK-01 同一輔助及油門策略，調整入彎及避車目標後，乾淨超越 1 → 5，接觸 9 → 1，有效時間 93.046 → 92.095 s。兩個較早嘅走法有 5 及 3 次接觸，保留失敗。自動測試駕駛提前知道車流行程 |
| BEFORE / AFTER EVIDENCE | [選線、實錄及成績](../../../evidence/web/evolution-20261224/r11/notes/traffic.md) · [兩頁舊圖庫及開車](../../../evidence/web/evolution-20261224/r11/album-4/links/readback.json) · [19 組相片](../../../evidence/web/evolution-20261224/r11/album-4/history/result.json) |
| TEST RESULTS | G11b 及 V30–31 本機通過。[獨立覆核](../../../evidence/web/evolution-20261224/r11/qa/review-2.md) 指出舊相片頁仍欠實際上車驗證，補回 05 同 07 之後通過。WebKit 舊版更新到 2ff951f6 保留設定及新車流包 |
| PERFORMANCE COMPARISON | [每版七場](../../../evidence/web/evolution-20261224/r11/notes/pace.md) 由起步至衝線，導航至 GO 中位 8,977 → 9,107 ms。新包最大 Draw 增幅 1.72%，車流 -15.80%。新包雨夜 63 ms、城市黃昏 99 ms 各一次，無同期着色器連結，舊包雨夜 62 ms 一次。第二次雨夜 26 → 27 ms 最慢一幀。錯峰試跑可能受負載差異影響，無改善結論。[連跑及輸入](../../../evidence/web/evolution-20261224/r11/notes/resources.md) |
| QUALITY SCORE CHANGES / REGRESSIONS | 揀線測試證實有得選擇，未做真人評分。實跑重現 [已過線街車疊埋](../../../evidence/web/evolution-20261224/r11/candidate/player/valid-hits9.jpg) 同錯誤警告，屬原有終點車位上限同新預警互動。目前版本取消發布 |
| REMAINING ISSUES / NEXT PRIORITY / VERDICT | 繼續 G13、V32，同時段交替跑圈及正式站驗證。PARTIAL PASS |

## R11p–q　終點同環道車流　2026-12-24

| 項目 | 觀察 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11p–q · VERIFY → REVIEW → ITERATE · 23eaf7d 加工作區修改。遊戲由 d8477f38 經 0611aef1、fbdd9676 到 f49ecbeb |
| OBJECTIVE | 消除假障礙、衝線之後先會撞到嘅警告同跨圈接觸，保留真正追尾及起終點附近碰撞 |
| ACTUAL IMPROVEMENTS | 普通車過線後繼續駛離。預計接觸遲過完場時唔顯示紅黃框。解決另一圈已隱藏嘅車仍然可以撞到玩家。TRK-09 正逆向分別 10、13 次隱藏碰撞降至 0、0。保留原有車數、可見距離同正常接觸 |
| BEFORE / AFTER EVIDENCE | [靜止車陣](../../../evidence/web/evolution-20261224/r11/candidate/player/valid-hits9.jpg) → [已通過終點](../../../evidence/web/evolution-20261224/r11/release/player/valid-approach-996.jpg) · [預警前後抽樣](../../../evidence/web/evolution-20261224/r11/notes/finish.md) · [同一起跑五秒原速對照](../../../evidence/web/evolution-20261224/r11/qa/ring/compare.mp4) · [修正前後速度](../../../evidence/web/evolution-20261224/r11/notes/ring.md) |
| TEST RESULTS | G13、G13b、G14 先失敗後修正。[獨立覆核終點](../../../evidence/web/evolution-20261224/r11/qa/review-3.md) · [獨立覆核環道](../../../evidence/web/evolution-20261224/r11/qa/review-4.md)。固定物理步長七場全程共 62 次接觸均有在場車輛。WebKit 約 4.93 秒舊版 84、新版 131 km/h。一樣位置及操作，碰撞後行車路徑會分開 |
| PERFORMANCE COMPARISON | 基礎包 22,769,884 → 23,019,008 bytes，+1.09%。上面係車速，無用嚟判斷幀率。最終版 P9 另錄 |
| QUALITY SCORE CHANGES | 車流接觸可信度屬功能判準，合格先交付。無用車速換算主觀分數 |
| REGRESSIONS | 0611aef1 仍然有過早警告。跨圈問題可喺 G13b 版本重現。G14 初次測試跳過全列街車而重設連擊，保留失敗並改成單車重現，再用全場驗證。逆向環道總接觸 15 → 17，無聲稱所有碰撞減少 |
| REMAINING ISSUES | 固定步長、瀏覽器模擬同獨立覆核都唔能夠推算真機反應 |
| NEXT PRIORITY | 保留 f49ecbeb。以此包重建原速、同鏡頭證據及車流實跑 |
| VERDICT | PASS |

## R11r　最終相簿　2026-12-24

| 項目 | 觀察 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11r · VERIFY → REVIEW → ITERATE · 23eaf7d 工作區。f49ecbeb 同一遊戲，對照頁封裝 f7634d00 → 41e34a23 |
| OBJECTIVE | 首個畫面即時有新舊對照，保留影片、完整相片同舊車款入口 |
| ACTUAL IMPROVEMENTS | 打開時先載入兩張睇緊嘅圖。圖片無回應時有重試提示，舊請求遲到唔會覆蓋最新選擇。拖動前後無另發遊戲大檔、影片請求 |
| BEFORE / AFTER EVIDENCE | [首次 Chromium 橫屏失敗](../../../evidence/web/evolution-20261224/r11/album-5/touch/qa.log) · [舊版請求順序](../../../evidence/web/evolution-20261224/r11/qa/v33/red/log) → [修正後觸控](../../../evidence/web/evolution-20261224/r11/album-6/touch/results.json) · [慢線重試](../../../evidence/web/evolution-20261224/r11/qa/v33/slow/qa.log) · [手機相簿實拍](../../../evidence/web/evolution-20261224/r11/album-6/album/wide-open.jpg) |
| TEST RESULTS | [23 組同場對比](../../../evidence/web/evolution-20261224/r11/release-scenes.html) 全數核對，另有六組可拖動對照，兩段實拍影片。[本機舊版更新](../../../evidence/web/evolution-20261224/r11/album-6/reload/update.json) 保留自訂設定。05、07 實際進入車房再開車。六尺寸、兩引擎觸控、轉向、19 組舊圖庫及[獨立封裝覆核](../../../evidence/web/evolution-20261224/r11/qa/review-5.md) 通過 |
| PERFORMANCE COMPARISON | 先到達嘅相異圖由新主圖及第二場縮圖，改成同一對主圖。刻意延誤單張圖時兩邊約 12.1 秒提供重試。遊戲 45 個檔案無變更，無宣稱載入或幀率變快 |
| QUALITY SCORE CHANGES | 只就功能判準評定。真機接受度未評分 |
| REGRESSIONS | 首版 Chromium 844 × 390 等候 30 秒仍未顯示對照圖。只確認主圖請求排後及當次伺服器未收到第七個 JPG，未證實底層中斷原因 |
| REMAINING ISSUES | 正式站同本機屬獨立驗收 |
| NEXT PRIORITY | 完整場次、效能、更新及正式站核對 |
| VERDICT | PASS |

### R11s　轉波及提示字形

| 項目 | 結論 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11s，P10 診斷及 HUD 覆核。23eaf7d 工作副本，f49ecbeb → 421f311a |
| OBJECTIVE | 移走第一次轉波同貼身提示觸發嘅重複貼圖上載，保持字形同位置 |
| ACTUAL IMPROVEMENTS | 預備階段逐粒畫置中波檔數字，車流模式預備貼身距離及連擊。無更改車輛物理、分數或畫質 |
| BEFORE / AFTER EVIDENCE | [舊版重現](../../../evidence/web/evolution-20261224/r11s/notes/old-launch.log) · [單項及完整修正](../../../evidence/web/evolution-20261224/r11s/notes/launch.md) · [R 至五波全圖](../../../evidence/web/evolution-20261224/r11s/qa/dial/index.html) |
| TEST RESULTS | WebKit 27.2。黃昏中英文、晴天山路、雨夜市區、日落車流五個實際場景。獨立 [Sol 覆核](../../../evidence/web/evolution-20261224/r11s/qa/review-hud.md) 後按收到嘅提醒補拍舊、新共 12 張用鍵盤駕駛嘅原圖。六個字形遮罩各有不同，兩版之間 [差異均為零](../../../evidence/web/evolution-20261224/r11s/qa/dial/verify.log)。儀表所在連結喺 320、390、1280 px 均可讀 |
| PERFORMANCE COMPARISON | 所有診斷開頭 4.8 秒各由三次降至零。九架車一段 27.2 秒共 16 → 0 次，減少嘅 WebGL 上載參數資料量 12.5 MiB。兩次實際撞車各一次、0.87 m 同 0.46 m 兩次貼身、最高連續兩次 |
| QUALITY SCORE CHANGES | 波檔顯示保持原樣，無調高畫面或手感分數 |
| REGRESSIONS / REMAINING ISSUES | [首輪 14 場實測](../../../evidence/web/evolution-20261224/r11s/notes/release-pace-initial.md) 仍有啟動及幀時間超標。唔用診斷或擷取畫面嘅影片代替實時效能 |
| NEXT PRIORITY | 量度完整圈、成績保留、連續換場同發布套件 |
| VERDICT | PASS（P10 指定上載及畫面）。整體發行另列 |

### R11s　遊戲內容同存檔　2026-12-24

| 項目 | 結果 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11s · VERIFY → REVIEW　基底 23eaf7d 工作樹，遊戲 421f311a，封裝 c7444fb2 |
| OBJECTIVE | 玩家可以喺山道提早揀位、判斷前車動向，衝線同跨圈唔受隱藏車影響。實際跑成績後重開保留原有紀錄 |
| ACTUAL IMPROVEMENTS | 三款街車有獨立輪圈、尾燈同車影，近距追尾提示跟相對速度。21 條路線有日光及黃昏遮蔭。落旗前多餘提示、車陣同環道隱藏撞車有針對修正。P10 預載修正後以同一遊戲匯出重驗 |
| BEFORE / AFTER EVIDENCE | [23 組原圖](../../../evidence/web/evolution-20261224/r11s/release-scenes.html) · [上 R10、下 R11s 行車對照](../../../evidence/web/evolution-20261224/r11s/final-release/web/sunset/b0aff7174bff59617679.mp4) · [貼身連續兩次](../../../evidence/web/evolution-20261224/r11s/final-release/web/sunset/d663ca590286bc54eb3f.mp4) · [R11p 與 R11s 跨圈](../../../evidence/web/evolution-20261224/r11s/qa/ring/compare.mp4) |
| TEST RESULTS | [同版改走線](../../../evidence/web/evolution-20261224/r11s/notes/traffic-final.md) 93.352 → 91.397 秒，乾淨超越 1 → 5、接觸 7 → 2，三次貼身。沿中線另一次重試 93.817 秒。同場[終點取樣](../../../evidence/web/evolution-20261224/r11s/notes/finish.md)無最後 1% 追近誤報。[舊版完賽、新版再跑、單彎再重開](../../../evidence/web/evolution-20261224/r11s/notes/carry.md)保留 89.416 秒、四連彎及影子車 895 個取樣。[原生回歸](../../../evidence/web/evolution-20261224/r11s/notes/native.md)無引擎錯誤 |
| PERFORMANCE COMPARISON | [基礎包](../../../evidence/web/evolution-20261224/r11s/notes/package.md) +249,364 bytes，車流包 −1,974,228 bytes，各路線包合計 +4,846,028 bytes。檔案總量同實際載入量分開。幀時間及連續換場獨立評定 |
| QUALITY SCORE CHANGES | [十六項自評](CURRENT_STATE.md)沿用 R11r，R11s 無另外加分。光影 55 → 77、空間 57 → 75、整體完成度 65 → 74。測試操作預知車流位置，唔代表玩家手感及重玩率 |
| REGRESSIONS | [舊行車缺陷同逐版修正](../../../evidence/web/evolution-20261224/r11/README.md)。本機未見新紀錄遺失。影子車核對載入狀態及數量，未逐點比較。首次效能超標另列 |
| REMAINING ISSUES | 真手機開場、長時間溫度、手指延遲、主觀音效及玩家留存 UNVERIFIED |
| NEXT PRIORITY | 連續換場、完整圈比較及發布覆核 |
| VERDICT | PASS |

### R11s　開場、車房及連玩

| 項目 | 結果 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11s · VERIFY　23eaf7d 工作樹，遊戲 421f311a，封裝 c7444fb2 |
| OBJECTIVE | 驗清楚入場交接有無閃黑及變向，燈房同自選賽事保留正確車輛，連續行駛唔需要重載 |
| ACTUAL IMPROVEMENTS | 讓封面同遊戲中嘅紅色 GT 保持方向、大小、光向。實際入場後可切返日光，獨立確認舊車控制仍正常 |
| BEFORE / AFTER EVIDENCE | [R10 首頁](../../../evidence/web/evolution-20261224/r11s/base/first/home.jpg) → [現時首幀](../../../evidence/web/evolution-20261224/r11s/final/landing/wide-1.jpg) · [即時 3D](../../../evidence/web/evolution-20261224/r11s/final/landing/wide-2.jpg) · [原速交接](../../../evidence/web/evolution-20261224/r11s/final/landing/wide-handover.webm) |
| TEST RESULTS | [七個尺寸、八個車位、四款車燈房切換](../../../evidence/web/evolution-20261224/r11s/notes/garage.md)。錄影由快試掣同車身出現後起計，180 幀無閃黑。兩版分別用新分頁跑 TRK-01 至 03，每條路即場重試，共十二場，全部完成，無錯誤或繪圖環境失效 |
| PERFORMANCE COMPARISON | [P6](../../../evidence/web/evolution-20261224/r11s/notes/release-resources.md) 兩版各按油門 10 次，亮燈中位 19.35 → 19.20 ms。結算後實體佔用按場次配對，renderer、GPU 進程差額中位 +19.5 MiB、+16.5 MiB。各自重試達到覆查條件均為 0/3。未宣稱效能提升 |
| QUALITY SCORE CHANGES | R11r 自評分數不變 |
| REGRESSIONS | 第六場 renderer 實體佔用 671 → 741 MiB，+70 MiB、+10.4%，未同時超出兩個條件。保留所有進程讀數，[記憶體換出係全機統計](../../../evidence/web/evolution-20261224/r11s/notes/continuous.md) |
| REMAINING ISSUES | P6 觀察涵蓋兩次各約八分鐘。唔能夠排除更長時間或手機嘅問題 |
| NEXT PRIORITY | 交替次序再驗 WebKit，分辨重現路段同偶發停頓 |
| VERDICT | PASS |

### R11s　行車途中上載與整場停頓

| 項目 | 結果 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11s · VERIFY → REVIEW　23eaf7d 工作樹，遊戲 421f311a，封裝 c7444fb2 |
| OBJECTIVE | 查明換波時上載是否減少，行車及起步有無穩定惡化，完整保留異常場次 |
| ACTUAL IMPROVEMENTS | [頭 4.8 秒](../../../evidence/web/evolution-20261224/r11s/notes/road-uploads.md)每場三次上載減至零，22 對全部一致。完整圈 TRK-01 / 04 由 12–16 次減至 2 次，TRK-02 車流由 10 減至 5 次。無因此更改畫質、檔位規則或剎車 |
| BEFORE / AFTER EVIDENCE | [逐場原始資料](../../../evidence/web/evolution-20261224/r11s/notes/release-pace.md) · [互動幀時間](../../../evidence/web/evolution-20261224/r11s/frame-time.html) · [起步各段](../../../evidence/web/evolution-20261224/r11s/notes/boot-stages.md) · [首輪七對](../../../evidence/web/evolution-20261224/r11s/frame-time-initial.html)。圖表手機 WebKit、320 及 1280 像素 Chromium [操作驗證](../../../evidence/web/evolution-20261224/r11s/notes/chart-ui.log) |
| TEST RESULTS | WebKit 27.2、844 × 390、DPR 3，全新分頁正常時鐘領航，22 對各自完場，213,605 個幀間距。R10 共 17/22 場達四項，R11s 共 19/22 場，若計埋無超過 50 ms 嘅幀則分別 12 同 14 場。無遊玩中新增着色器連結或改變顯示比例 |
| PERFORMANCE COMPARISON | [四組獨立結果](../../../evidence/web/evolution-20261224/r11s/notes/cohorts.md)。日夜四場導航至 GO 中位差首輪 +56.6%，反序 +12.4%，較低負載組 −9.0%。最後五對 R10 最慢 56 ms，新版 30 ms。全機負載中途有改變，唔作載入或整體效能提升結論 |
| QUALITY SCORE CHANGES | 不變。技術量度唔轉換成玩家分數 |
| REGRESSIONS | 首輪新版 48 幀超過 50 ms，最長 1,891 ms。其後各組分別 3、3、0 幀。初次日間同雨夜[過線前](../../../evidence/web/evolution-20261224/r11s/notes/finish-timing.md)亦錄到 252 及 70 ms。R11s 仍有 3/22 場未達幀率或分位數要求 |
| REMAINING ISSUES | [市區起步兩次超標](../../../evidence/web/evolution-20261224/r11s/notes/street-start.md)其後三次同一時段最大 19、19、18 ms。日間 83.84% [其後五次](../../../evidence/web/evolution-20261224/r11s/notes/stalls-retest.md)同位置未再超標。原始異常仍未能確認根因，T5 未有裝置 |
| NEXT PRIORITY | 以未更改嘅發行包做獨立審核，驗證更新前後實際網址、設定、指定車流路線及相簿 |
| VERDICT | PARTIAL PASS |

### R11t　2026-12-25　公開相簿對時與覆核

| 項目 | 結果 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11t · REVIEW → ITERATE → VERIFY　Git 23eaf7d 工作樹，遊戲 421f311a，發行包 c7444fb2 → 7aeb6c8d |
| OBJECTIVE | 全部六組相片嘅畫面鐘及遙測差各自 ≤60 ms。保留其餘畫面、實錄、開賽及更新功能 |
| ACTUAL IMPROVEMENTS | 補上定點相片時差檢查，重拍兩張舊版畫面。城中黃昏畫面鐘差 126 → 15 ms，雨夜街景 159 → 34 ms |
| BEFORE / AFTER EVIDENCE | [相同遊戲、位置、畫質、鏡頭及兩組原圖](../../../evidence/web/evolution-20261224/r11s/notes/six-photos.md) · [原本失敗](../../../evidence/web/evolution-20261224/r11s/qa/review-release.md) → [新一輪獨立覆核](../../../evidence/web/evolution-20261224/r11s/qa/review-release-t.md) |
| TEST RESULTS | [封裝器](../../../evidence/web/evolution-20261224/r11s/v30b/checks/timing.log)拒絕兩張舊圖，重拍後六組各自通過。106/109 項位元組相同，其餘兩張圖及一個比較頁。[六尺寸相簿](../../../evidence/web/evolution-20261224/r11s/album-8/album/qa.log)、[延誤、重試及轉場](../../../evidence/web/evolution-20261224/r11s/album-8/delay/qa.log)、[觸控、轉向、重載及開賽](../../../evidence/web/evolution-20261224/r11s/notes/web-bundle.md)通過 |
| PERFORMANCE COMPARISON | 新包增加 259 bytes。45 項遊戲檔、兩段錄影完全相同。[兩段輸出影像重驗](../../../evidence/web/evolution-20261224/r11s/v30b/checks/ssim.log)。全場幀距沿用同一遊戲 421f311a 嘅資料 |
| QUALITY SCORE CHANGES | 同場對照嘅時間偏差減少。未因此加遊戲分數 |
| REGRESSIONS | c7444fb2 未發布，改用 7aeb6c8d。[原先用另一版目標嘅分頁](../../../evidence/web/evolution-20261224/r11s/v30b/first/reload/update.json)同[上次中斷前嘅分頁](../../../evidence/web/evolution-20261224/r11s/v30b/first/pre-interruption/reload/update.json)只到舊版暫停，均不計作更新成功 |
| REMAINING ISSUES | 保留已知 P9 風險，[未識別 iPhone](../../../evidence/web/evolution-20261224/r11s/notes/physical-25.log) |
| NEXT PRIORITY | 正式站同分頁重載、日落車流、環道、相簿及公開檔案讀回 |
| VERDICT | PASS |

### R11t　2026-12-25　正式發布及資料讀回

| 項目 | 結果 |
|---|---|
| ROUND / CURRENT PHASE / CURRENT COMMIT | R11t · VERIFY → REVIEW。Git 基底 23eaf7d 加工作樹變更，遊戲 421f311a，正式發行包 7aeb6c8d |
| OBJECTIVE | 確認玩家打開舊分頁、手機橫直轉向、從相簿開車同經過大環道都實際運行同一包 |
| ACTUAL IMPROVEMENTS | 正式站已用新光照、街車、追近提示及日落車流。貼身超車有距離同連擊，終點顯示最佳連續次數。大環道之前撞到另一圈隱藏車嘅位置，實測 4.933 秒 131.79 km/h，零接觸，之後成功貼身超車 0.37 m |
| BEFORE / AFTER EVIDENCE | [舊正式包](../../../evidence/web/evolution-20261224/r11s/live/before.log) → [新正式包](../../../evidence/web/evolution-20261224/r11s/live/after.log) · [相同路線、真實遊戲實錄](https://touge-run-five.vercel.app/sunset.html) · [跨圈對照](../../../evidence/web/evolution-20261224/r11s/notes/ring-live.md) · [正式站車流完賽畫面](../../../evidence/web/evolution-20261224/r11s/live/flag/after/traffic-finish.jpg) |
| TEST RESULTS | [版本及公開回應](../../../evidence/web/evolution-20261224/r11s/notes/web-live.md)核對 110 份內容，歷史七車影片只查長度，伺服器設定不公開。相同分頁重載車款、轉向 4、煞車 1 及關閉輔助線保持。[日落車流、橫直屏、05、07 及 GT、歷史相簿](../../../evidence/web/evolution-20261224/r11s/notes/launch-live.md)實際操作通過 |
| PERFORMANCE COMPARISON | [正式網址九車全程](../../../evidence/web/evolution-20261224/r11s/notes/official-traffic.md)各一場 6,750 幀間距，平均 60.00 → 60.00 FPS，1% Low 51.01 → 50.71，最長 22 → 29 ms，P95 / P99 同為 18 / 19 ms。兩場均無超過 50 ms。頭 4.8 秒上載 3 → 0，全場 13 → 5。首載 11.768 → 10.293 秒，無推論載入速度或整體效能有改善 |
| QUALITY SCORE CHANGES | [R11 自評](CURRENT_STATE.md)光影 55 → 77、空間 57 → 75、整體 65 → 74。最後封裝及線上核對無另加分，未經真人盲評 |
| REGRESSIONS | 19 組歷史相簿首次測試被本機網址限制拒絕。另用正式站專用程式跑相同操作後通過。整理文件時兩份驗收資料曾被意外覆寫，已由 Git 原文及成功寫入記錄逐段復原，加入最後段落之前重新得到原有 45 份文件 1,226 個連結，無遺失。發行包不含內部文檔 |
| REMAINING ISSUES | 保留 P9 首輪四場導航至起步 +56.6%、最長 1,891 ms 嘅不確定性。Mac WebKit 不能推斷 iPhone 發熱及手感。真人重玩意願、聲音偏好仍未驗證 |
| NEXT PRIORITY | [T5 實體裝置](../../IPHONE_TEST_CHECKLIST.md)先集中日間開局、市區黃昏起步、快速重開及長時間熱力。取得裝置數據前，保留畫質及現有輔助調校 |
| VERDICT | PARTIAL PASS |

## R12 • 2026-12-25 • DISCOVER / AUDIT / SPECIFY / PLAN

基準 23eaf7d + R11t，遊戲 421f311a，封裝 7aeb6c8d。目標係聽到街車方位同追上自己嘅連超成績。已完成全程實際控制、重載同三段有聲基準，未改遊戲。六次超越零碰撞，1:31.420，重載保留時間。四次貼身並排時左右差 0.23–0.51 dB。效能分開測試。無宣稱分數變化，回歸未驗，下一步 A12、G12、V34、P12 同發布複核。[原始記錄](../../../evidence/web/evolution-20261225/r12/base/) • UNVERIFIED

### R12a　VERIFY / ITERATE　23eaf7d + c03502be

目標係可分辨嘅通過聲同可重試嘅車流挑戰。頭版 [原聲比對](../../../evidence/web/evolution-20261225/r12/qa/correlation.log) 四次成功確認正確方向，接觸冇對應訊號。黃色貼身同綠色安全超車用同一個位置。首版撞車顯示 x0 旁邊仍有三格，已改為獨立達標剔號。實際有效輸入[原本 91.420 秒](../../../evidence/web/evolution-20261225/r12/base/steer/valid-finish.jpg)，[今次 91.446 秒](../../../evidence/web/evolution-20261225/r12/test2/steer/valid-finish.jpg)六次超車、零碰撞、最高貼身三連，[重載](../../../evidence/web/evolution-20261225/r12/test2/steer/goal.jpg)可以追六連。該兩次操作有差異，唔作快慢推論。246 單元同整場車流整合驗證通過。改前獨立全程 59.99 FPS，1% low 48.09，p95 19、p99 20、最長 26 ms。候選版計時同整體分數未定。原本中斷嘅批次只保留已到達嘅檢查。下一個優先 W12、最終全程同回歸。PARTIAL PASS

### R12b 試車

129af8be 候選包。T0、T1 246、T2 場景 16、路線及車款 50，其他整合、邊欄 24、出彎 48，均通過。正常操作取得 91.926 秒及連超 6 架。另一次完成 93.897 秒，貼身連超由 1 進步至 3，最快時間及乾淨連超仍保留。四次貼身並排嘅 700–4500 Hz 聲道差方向全對，中位絕對差 2.72 dB。呢啲係錄音量度，未經真機試聽。初次雨夜錄音結尾太短，最後一段事後對照缺 0.5 秒，保留原檔並延長錄製。近車水霧需要再修整。狀態 PARTIAL PASS。

### R12c–e　2026-12-26　車流、出彎同濕地

| 項目 | 已觀察到嘅結果 |
|---|---|
| ROUND / CURRENT PHASE | R12c–e，實作、實跑、獨立覆核後修正及重測 |
| CURRENT COMMIT / VERSION | Git 基底 23eaf7d 工作樹，既有 R11t 421f311a，R12 遊戲 6d621f65。當時未發布 |
| OBJECTIVE | 讓願意留空間嘅玩家都可以挑戰連超，聽到接近方向，睇得到前車點樣影響濕路。維持原本操控同計時 |
| ACTUAL IMPROVEMENTS | 實際交錯後清離先計，同一架車最多一次。分開兩類最佳，今場目標有細剔號。跟後輪同剎車嘅水霧及燈影，近車聲像、成功後嘅原創洩壓聲。未能寫入時修正假金牌，保留重試 |
| BEFORE / AFTER EVIDENCE | [前後對照、四段有聲實錄](../../../evidence/web/evolution-20261225/r12/notes/sound.md) · [舊檔、重試及三場紀錄](../../../evidence/web/evolution-20261225/r12/notes/driving.md) · [未能儲存前後](../../../evidence/web/evolution-20261225/r12/review/second.md) |
| TEST RESULTS | [完整回歸](../../../evidence/web/evolution-20261225/r12/qa/whole.log) 通過，含 250 個單元、16 個場景、50 組賽道及車款、車流整合、24 組護欄、48 組出彎，T2 引擎錯誤 0。原版做 91.333 秒，新版做 90.849 秒後下一場慢 0.650 秒，仍將兩類最高紀錄分別提升至 6 同 4。重載保留三項最佳。屬腳本操作瀏覽器測試 |
| PERFORMANCE COMPARISON | 原版日落車流首輪 59.99 FPS，1% low 48.09。P12 交替配對未完，無效能提升結論。C++ 只用作離線生成。車流包多 72,392 bytes，基本包多 16,216 bytes |
| QUALITY SCORE CHANGES | 製作人自評，駕駛決策 67 → 70，UI 79 → 81，光影 77 → 79。詳見 [現況](CURRENT_STATE.md)。無將音量、測試數量或主觀印象當作真人評分 |
| REGRESSIONS | 首版水霧太規則，已重畫。初審發現遠距車可能被錯計，另有舊版存檔寫入失敗顯示假金牌，已逐項實測及修正。第三場存檔測試曾經逾時，保留原場次，第二次跑足三場通過。兩次中途中斷嘅原生套件唔計成功，重新由頭完整執行 |
| REMAINING ISSUES | 手機外放及耳機聽感、長時發熱、真人重玩動機未驗。早期舊包 R11t 嘅長幀紀錄保留。正式網址當時仍係舊版 |
| NEXT PRIORITY | 完整配對幀時間、同一快取重載、有效試跑入口及正式版核對 |
| VERDICT | PARTIAL PASS |

### R12e　正常時鐘八對場次及雨天覆查

| 項目 | 結果 |
|---|---|
| ROUND / CURRENT PHASE | R12e / VERIFY、REVIEW |
| CURRENT COMMIT / VERSION | 23eaf7d 工作樹，官方 R11t 7aeb6c8d 對本機 6d621f65 |
| OBJECTIVE | 分開驗主畫面、完整行車、第一架街車水霧同完場轉場 |
| ACTUAL IMPROVEMENTS | 保持畫質及所有路段跑完。無證據支持 FPS 提升 |
| BEFORE / AFTER EVIDENCE | [首組原定八對](../../../evidence/web/evolution-20261225/r12/notes/pacing.md) · [加驗四對](../../../evidence/web/evolution-20261225/r12/notes/repeat.md) · [水霧及完場對時](../../../evidence/web/evolution-20261225/r12/notes/approach.md) |
| TEST RESULTS | 首組新版 6/8、舊版 5/8 逐場達標。加驗兩版各 2/4。無 WebGL 程式連結或中途降畫質 |
| PERFORMANCE COMPARISON | 首組平均 FPS 中位數約 60 → 60，1% Low 中位 46.00 → 45.17，起步 7.306 → 7.811 秒。加驗新版水霧出現範圍最長 20、19 ms，日雨完場前一秒 34、23 ms |
| QUALITY SCORE CHANGES | 無。視覺評分唔抵銷幀時間問題 |
| REGRESSIONS | 首組 R12 雨夜反序 1% Low 38.40，低於 40。加驗雨夜車流最長一幀 72 ms，於 GO 後 6.400 秒。七場車流都多兩次首次達標附近上載，與該長幀並不同時 |
| REMAINING ISSUES | 未能解釋散落唔同時段嘅長幀，真機未驗 |
| NEXT PRIORITY | P12d 控制組，P12e 字形同 G12c 賽果，另用 P12f 了解回呼時間 |
| VERDICT | FAIL |

### R12f–g　相簿、有效試跑入口同離線實錄

| 項目 | 結果 |
|---|---|
| ROUND / CURRENT PHASE | R12f–g / IMPLEMENT、VERIFY、SELF-REVIEW |
| CURRENT COMMIT / VERSION | 23eaf7d 上嘅 R12g，遊戲 6d621f65，相簿包 2ec46a73，本機 |
| OBJECTIVE | 俾玩家用手機睇到同一彎位嘅前後實錄，聽到左右方向，跟住自己開車試 |
| ACTUAL IMPROVEMENTS | 優先下載指定路段兩張相。弱網切換唔再錯配版本，斷線可以即時見到重試掣。橫屏換相及播放後完整顯示播放器，細桌面亦睇到四個路名 |
| BEFORE / AFTER EVIDENCE | [前後畫面、下載量同真正遊戲入口](../../../evidence/web/evolution-20261225/r12/notes/album.md) · [可播放嘅實錄同 14 對完整路線幀圖](../../../evidence/web/evolution-20261225/r12/notes/owner.html) |
| TEST RESULTS | 兩個引擎各 8 個尺寸。四條入口啟動指定天氣、街車及有效玩法，均加速到 68 km/h 以上再暫停。同一瀏覽器 R11t 升級重載成功。4 個尺寸驗本機實錄手記 |
| PERFORMANCE COMPARISON | 首次相片量少 44.30–50.63%，冇加入主頁請求。遊戲檔案與 R12e 完全相同。P12d 無車流雨夜四次覆查，舊版兩次、新版一次出現長幀。[逐次時間](../../../evidence/web/evolution-20261225/r12/notes/control-window.md) |
| QUALITY SCORE CHANGES | 無新增分數，觸控可見部分用實際視窗同檔案量衡量 |
| REGRESSIONS | 第一次矮桌面試驗要先捲動畫面，收窄留白後通過。手記原檢查誤報本機 blob，改為攔截外部網絡並逐項核對檔案，重測通過 |
| REMAINING ISSUES | 相簿本身通過。遊戲整體效能未達標，真機及聽感未驗，本機未部署 |
| NEXT PRIORITY | R12h 首次達標、英文甩尾得分上載及完賽連超差距 |
| VERDICT | PARTIAL PASS |

### R12h–i　兩個首次提示、賽果同市區地標

| 項目 | 結果 |
|---|---|
| ROUND / CURRENT PHASE | R12h–i · VERIFY / SELF-REVIEW，後續整場比較另列 |
| CURRENT COMMIT / VERSION | 23eaf7d 上嘅本機匯出 4e1b66f2 |
| OBJECTIVE | 避免達標同英文甩尾得分第一次出現時額外上載貼圖。賽果講清進步幅度，市區同一條路各段有自己嘅記認 |
| ACTUAL IMPROVEMENTS | 繁中達標同英文加分已經喺起步前準備。上次連超 4 今場 6，賽果由重複今場次數改成「新高 +2」。八款自繪招牌同四字直排咖啡店名，沿道路移位最多一個取樣點 |
| BEFORE / AFTER EVIDENCE | [逐項測量](../../../evidence/web/evolution-20261225/r12h/notes/glyph.md) · [舊](../../../evidence/web/evolution-20261225/r12h/qa/cards-before/zh-4-844-390/saved.png) / [新賽果](../../../evidence/web/evolution-20261225/r12h/qa/cards/zh-4-844-390/saved.png) · [市區 144 張實拍](../../../evidence/web/evolution-20261225/r12h/notes/streets.html) |
| TEST RESULTS | 254 項單元。兩個語言、六個定點片段零次貼圖上載。四場 WebKit 日間同雨夜市區由起跑到終點。74 塊牌原有 31 面入牆，修正後 0。獨立比較頁在兩個瀏覽器各五個尺寸檢查相片切換 |
| PERFORMANCE COMPARISON | 市區包淨增 214,472 bytes，低於 256 KiB 預算。主包同其他分包無新圖。定點 GL 資料唔代表全場效能 |
| QUALITY SCORE CHANGES | 呢輪無玩家盲測同主觀加分。對照視認範圍、讀數、網格同上載次數 |
| REGRESSIONS | 首版圖案泛白，支柱調位後仍受燈頭遮擋。單改背光同支架後再調整左右位置，路燈中心遮牌由 10 個位置減至 0，限交錯街燈。比較頁曾換相後只見按鈕，已補測及修正 |
| REMAINING ISSUES | 部分角度仍會被樹冠、轉彎指示短暫遮住。燈心投影唔包括雙邊射燈。視覺接受度、iPhone 散熱及音訊未驗 |
| NEXT PRIORITY | 整場效能與資源、有效舊檔重賽、最終聲畫配對、獨立審核及發布核對 |
| VERDICT | **PARTIAL PASS** |

### R13a　2026-12-26　按鍵透明度與城市近景

| 項目 | 結果 |
| --- | --- |
| ROUND | R13a U40、V37a/b、V38a、V39a/c/d/e |
| CURRENT PHASE | IMPLEMENT → VERIFY → REVIEW → ITERATE |
| CURRENT COMMIT / VERSION | 23eaf7db 加待驗工作樹。基線 R12h 4e1b66f2、正式 R11t 7aeb6c8d。按鍵測試 03:33:14 UTC，街道試跑 adc1a60b 03:44:29 UTC |
| OBJECTIVE | 清走遮住彎位嘅按鍵底色，保留盲按範圍。建立有真實進深同地面遮光嘅街道。 |
| ACTUAL IMPROVEMENTS | 透明度 0–100% 每 5% 一級，試按、預覽、取消同儲存。同一場景以隱藏鍵作背景，70% 時油門區 RGB 平均差距係原本 34.2%，軚盤 36.4%。三指輸入原值 -1 / 1 / true。四款實體舖面、九款建築形體、共享路面同護欄日照、行人路遮光同街區反光。 |
| BEFORE / AFTER EVIDENCE | [按鍵比較](../../../evidence/web/evolution-20261226/r13/notes/controls.html) · [參考分鏡](../../../evidence/web/evolution-20261226/r13/notes/frame-study.md) · [街景基線](../../../evidence/web/evolution-20261226/r13/ref/frames/street-9600.jpg) · [新舖面](../../../evidence/web/evolution-20261226/r13/market/frames/street-9600.jpg)。行車拍攝係鄰近時間，非逐幀同步對照。 |
| TEST RESULTS | 兩個瀏覽器同新舊儲存。[獨立覆核](../../../evidence/web/evolution-20261226/r13/notes/review-u40.md)後修正失焦及舊踏板亮度。三路線雙向共 74 塊路牌，再驗 988 間舖位置及外框。 |
| PERFORMANCE COMPARISON | [全程初測](../../../evidence/web/evolution-20261226/r13/pilot/drive.log)。晴天 60 對 60 FPS，P99 19 對 19 ms。雨夜舊 59.97、新 60，P99 19 對 20 ms。最慢舊 64、新 24 ms。新雨夜開頁至起步 18.668 秒，慢 9.462 秒。只限早期候選一對各景，額外[進場驗證](../../../evidence/web/evolution-20261226/r13/qa/warmshop/trace.json)唔當全圈。 |
| QUALITY SCORE CHANGES | 玩家原評 70 分。新版未有人手盲測，UNVERIFIED。 |
| REGRESSIONS | 快速重載還原舊值已重現及修復。第一輪商店外框重疊 84 個，修正站距、內彎闊度及招牌避讓後 0 個。地面及屋頂圖以無損壓縮由 3.5 MiB 減到 1,379,521 bytes。 |
| REMAINING ISSUES | 首次雨夜預熱波動、實機熱力同玩家驗收。森林新形體進行中。 |
| NEXT PRIORITY | V38b 樹木、山脊、雪景，V38c 天光反射，同版全程 P13、舊版入場及重賽驗證。 |
| VERDICT | **PARTIAL PASS** |

### R13b　中期目視複檢

- V38b 工具實測找到兩個枝尖過低，第一輪針葉樹嘅雪跟貼圖直線走，斜角有白色條紋。收短最低外枝，按葉叢在枝架上嘅高度、枝梢長度同分枝方向重新計雪。原模型、第二版、第三版診斷相片分別在 r13/qa/limbs1、limbs2、limbs3。重新算齊 63 組路面光照，r13/qa/sun-fir-pass 264/264。診斷相片只驗模型。遊戲整圈驗證進行中。
- r13/branches/frames/hills-19150.jpg 同 snow-4140.jpg 仍見到山腳方柱、大塊冇坡度嘅遠景、直紋枝梢。確認另有一個顯示山腳城市嘅獨立舊系統。呢部分另訂驗收再改，保留實際遊戲舊景。

### R13c　山峰、天際線同林相首輪退回

實際版本 04:16:47Z 嘅 r13/lift/frames/hills-19150、dusk-19150、coast-13600、snow-16500 顯示山體過尖、非雪地有亮白尖峰、港灣似漂浮。雖然山體原有兩排頂點已換成八段坡面，形狀測試由四項失敗變成通過，目視仍判 FAIL。按 Owner 指出嘅違和感改為按植被同地勢分流，清走不合地景嘅元素。

### R13d　按地區分離地景，重新核對反射

- 12 條林木同花季賽道只用低山，三條雪地保留高山，三條海岸用港灣，市區三條照用街區。TRK‑01 實際遊戲 04:25Z 至 04:29Z，非雪地白峰同地平線上嘅舊高樓消失。第一次除雪後仍有水平條紋，按測試著色逐層找出葉片遮罩干擾，移除後再驗。
- 保守淨空檢查連透明枝葉同風擺計，原先 992 棵有機會侵入欄杆之間 3.4 米淨空。離線限制靠近路邊嘅冠幅，根部不變。21 條路、36,729 棵再驗為零。重算林冠同街道 63 張道路日照圖。
- V41a 初驗 266/267。修好方位、當日光源同雨天後另遇 shader 變數重名，已修復。原先按緯度拉近光源令低雲變成白線，退回，改成旋轉迎光側雲層。Godot 原生 SKY_COORDS 與精確方位對比誤差保留。實際遊戲鏡頭同反射材質改用同一方向。七種環境、八個方向驗證。V41b 移除玻璃獨立窗格。WebKit 04:59:32Z 版本八組實際路段 94 張，完整比賽效能另驗。
- V41c 森林既有低山平滑。全路線每 2% 取實際位置同朝向，兩個方向測試可讀地貌，對照日間下坡、日落正面同彎心揀定山口。首輪朝向改好，山腰仍然平滑。下一步以同一份高程計細坡向，加入共用資源嘅 350 KiB 上限不變。

### R13e　山腰空氣透視

V41c 改用同一地形高程取細部坡向，連港口同岩材共 352,175 B。第一次行車發現暗色山峰懸空，見 r13/slopes。分層重現後統一遠山同近坡深度霧。r13/air 實際 TRK-01 綠林 13.747 秒、黃昏 13.859 秒、TRK-14 雪地 13.610 秒均見地形交接，無先前斷層。手機尺寸 WebKit，並非實物 iPhone。

### R13f　店舖、頭燈同夜間街景

TRK-04 喺 20.9% 固定鏡頭逐項熄燈。發現頭燈同時照白上層拱門。樓面同舖位改用有近光截止角嘅材質，車道照明照舊。門前使用同 988 間舖對正嘅色光，運行時只為開燈街區解碼。頭兩次資料準備中止，因為 headless 從 MultiMesh 讀回單位矩陣。改用生成實例時嘅輸入座標，三賽道同反向再次核對。初驗 268/269，修改後 269/269。實際 WebKit 候選 lamplit 行車在同一個彎 18.324 → 18.390 秒，兩次都係 48 km/h。路燈旁邊嘅樹仍然太暗，V42c 增加按方向同場館計算嘅燈光距離。單元 269/270 → 270/270，再以同一份店面圖照到附近樹木，仍要以最後版重驗。

P13 早期完整跑圈（唔係最終版）每幀 mean draw calls 晴天市區 253.2 → 256.7，雨夜 257.7 → 261.3。雪地 239.4 → 261.3（+9.15%），森林日雨車流 246.1 → 272.3（+10.65%）同反序 247.1 → 272.2（+10.16%），均高過 8%。保留樣本，唔當達標。

### P13b　05:34:23 UTC　候選 22e07d7b

21 條賽道實際分區最大外框 156 m 格為 179.22 m，168 m 格超出上限。156 m 方案由 2,133 組變成 1,287 組共 36,729 棵。新測試首次因型別推斷失敗未能載入，指定可見距離 float 後已通過 270/270。按每組實際半徑連緩衝保留原淡出距離。八對完整 WebKit 實測由雨中車流開始，測試期間唔錄影。

### P13c　雨夜樹影首次進入車燈範圍

先試 22e07d7b 雨夜，出現 316、285 ms。WebGL 再跑對照顯示 Grove 首次遇到兩種燈光組合而編譯，樹本身用獨立程式讀陽光、路燈同舖面照明，毋須引擎額外計點燈同聚光燈。將樹分層，同時修正預熱同遊戲實際光源嘅遮罩，T2 包含實際相機、光源、樹冠檢查。重新建立 41bdedb9。第一場 TRK-04 雨夜全程冇途中編譯，最慢一幀由正式版 40 至候選 34 ms。首輪日雨車流未過，交 P13d 再查。

### 41bdedb9　匯出檢查

P13c 原本去除樹木第一次遇到車燈嘅連結，但拆包發現同一 clone 較早用嚟比較嘅另一個 Web 輸出被 Godot 當作源素材；約 1.5 MB 額外輸入。唔將本包作為發行版。保留當時完整圈同結果，猶其係日雨 52 ms、晴天街 55 ms、黃昏 95 ms，未證明同包大小有關。未開始嘅追加場次移到乾淨版本，會重做全部比較。

### R13 正式候選　2026-12-26

Owner 要求封版合併。遊戲鎖定 b2b5caba，發布組合 d2f7709c。保留現有四個實錄頁，新相簿草稿同遠樹細節實驗唔隨版。Godot 匯出時嘅基底係 23eaf7d 加當時 230 份來源變更。先核對檔案再合併，唔為改版本字串重匯遊戲。45 個遊戲檔案同候選逐一相符，77 份舊媒體逐一相符，歷史頁只換此版圖示路徑。

清理匯出後主包 25,742,200 → 24,235,348 B。六組新舊 WebKit 完整賽事，預先指定嘅市區晴、雨夜、日落同山林日雨車流過關。附加雪地過關但 1% low 下跌，山路日間 37.71 FPS 低過預算。候選全六場無超出 50 ms，無途中 shader 連結。保留原始失敗，無以平均值取代。WebKit 手機尺寸模擬，真機同 Owner 體驗未驗。

### R14–15　2026-12-27　手機畫質、路樹、輔助線同圖示

由 861292c6 到 b4bacc86。原始圖對照確認提高取樣未能消除尖角，重建闊葉冠及陰影。21 條路共 42 個新版 WebKit 機位，兩場畫質驗收版全程平均 60 FPS，山路 1% low 由 48.03 降至 46.51。全局輔助線適用於單機賽道，保留真人連線例外。正式站可讀取 180×180 新圖示，已驗實際 WebGL 及飄移入彎提示。實機未驗。[逐輪報告及限制](../../../evidence/web/evolution-20261227/edges/README.md)

### R16　2026-12-27　彎前視線及東望洋研究

b4bacc86 → d3046ddf。調整指示牌、附近植被、電桿及遮牌門架，保持原有計時和行車物理。22 組同機位對照，首輪濕地燈光回歸已修正。WebKit 兩場 TRK-02 的 1% low 為 39.73 及 48.46，首次低於 40 預算，實機未驗。SELF-REVIEW，PARTIAL PASS。[R16 驗收](../../../evidence/web/evolution-20261227/sight/README.md)

另完成東望洋公開資料核查及離線米制底圖。原始候選線 6,099.71 米，官方 GT 6,120 米。未有同年賽時牆線、逐點高程及計時控制點，未作一比一宣稱或加入正式遊戲。[來源、座標及缺項](../../../evidence/web/evolution-20261227/sight/guia/README.md)

### R17　2026-12-28　澳門東望洋特別賽

d3046ddf → 583e6f8e。首頁及自選賽道加入獨立一圈 TRK-15。用真實街廓、山體、專用地標及計時路徑，修正髮夾彎兩層路臂嘅穿模同出彎落差。遊戲平面 6,097.0062 米，距官方 6,120 米差 22.99 米，坡度及個別樓宇仍有估算。兩車正反向四場有效完賽。正式站回讀版本、由首頁開車及沿線三個機位通過。四場 WebKit 全圈嘅最低 1% 分別 21.44、23.97、30.58、45.79 FPS，只有最後一場達 40 目標。沒有實機或逐點測量驗收。SELF-REVIEW，PARTIAL PASS。[15 段實景、地形及限制](../../../evidence/web/evolution-20261227/macau/README.md)

### R18　2026-12-28　東望洋沿線街景

583e6f8e → 3b475890 已發布。由世貿、葡京到松山、濠江中學、海角遊魂、舊發電廠、髮夾彎及水塘按點製作，再併入 TRK-15。四圈雙向有效，WebKit 全圈 P99 維持 20 ms，最慢 1% 47.87 → 47.28 FPS。SELF-REVIEW，PARTIAL PASS。海角入彎、水塘低視點差異小，距 1:1 仍欠全線測繪。[分段證據](../../../evidence/web/evolution-20261227/macau/r18/README.md)

### R19　2026-12-29　水塘彎及海角遊雲

3b475890 → af47b1a9 已發布。補回水塘兩段露天看台，修正無實測高度嘅兩座高塔，按裙樓及上層輪廓重建信譽天匯。四圈有效，WebKit 全圈 P99 20 ms，最慢 1% 47.44 → 47.21 FPS。SELF-REVIEW，PARTIAL PASS。真機、街景實測及 1:1 未核實。[證據](../../../evidence/web/evolution-20261227/macau/r19/README.md)

### R20　2026-12-29　東望洋起終點

以 af47b1a9 為基線，906c7bf0 加入有蓋看台觀眾、維修區窗格及天橋，正反向起步紅燈跟倒數同步，修正澳門閉合路線簡報高度差。雙向四圈有效，WebKit 兩版 P99 為 21 / 19 ms。SELF-REVIEW，測試結果見[證據](../../../evidence/web/evolution-20261227/macau/r20/README.md)。真機及全線實測未核實。

## R21 葡京彎 · PARTIAL PASS

[實測及比較](../../../evidence/web/evolution-20261227/macau/r21/README.md) · 提高圍網上方煞車牌、分開內外彎標記、補看台觀眾。四圈有效，本機通過。Vercel 團隊超出公平使用限制，正式站 402，待解封後發布及核對 5fb86770。

### R21 · GitHub Pages 復驗　2026-12-30

Owner 改用 [GitHub Pages](https://penny323mo.github.io/touge-run/)。解決 gzip 同明確 :443 連接埠嘅讀包錯誤。171962f4 已驗 129 份檔案、WebKit 開車及三個葡京彎機位。[發布證據](../../../evidence/web/evolution-20261227/macau/r21/README.md)。本輪發布 PASS，實機及完整產品質素仍未驗收。

## R22　澳門街道光影及 GitHub Pages　2026-12-30

[實測紀錄](../../../evidence/web/evolution-20261230/r22/README.md) · [新舊實拍及試跑](https://penny323mo.github.io/touge-run/guia.html#turn)。7b7d55a 遊戲，Pages 075018a。重建葡京彎門廊及鋼架、植被淨空、街區倒影同金屬護網。修正觀眾材質首次載入時嘅卡頓。WebKit 日間及夜雨全圈 P99 為 21 / 22 ms，入場比 R21 多等約半秒。188 個公開檔案、普通操控跨版紀錄及公開駕駛已驗證。兩次獨立靜態覆核。發布 PASS，產品 PARTIAL PASS。實體 iPhone、1:1 全線同盲評未核實。

## R23　2026-12-30　東方彎及行車研究

PARTIAL PASS。cc6d4adb 修復首版全線夜景變暗，兩種環境平均 60 FPS，晴天 P95 多 1 ms。提供真實影片、香港線形研究及速度比較。實機及主觀驗收未完成。 [範圍、證據及限制](../../../evidence/web/evolution-20261230/r23/README.md)

## R24　2026-12-30　友誼大馬路與松山

PARTIAL PASS。f3c11c28 已合併主線及發佈至 GitHub Pages。實際網上起步、輔助線、重開與版本核對通過。GT 和 TOFU 正反向共四圈無碰撞和重置。實測晴天平均同上輪，夜雨多次未過門檻。未宣稱 iPhone 或畫質等級驗收通過。 [本輪紀錄](../../../evidence/web/evolution-20261230/r24/README.md)

## R25　2026-12-30　澳門光照、彎道練習及手機畫質

由駕駛視角及街角光照分開驗收。星際左側鋪面的前兩版只提升 0.50 階，計算整塊鋪面至道路的距離後提升 59.45。司警局燈盤下與燈間差從 2.45 升至 11.65。高畫質天橋下的護欄已與路面同時入陰影。練彎取消、重試及回到起點在兩種語言均已實跑。已有成績而新紀錄未能寫入的情況經獨立覆核後再修正。參閱[轉場和全圈明細](../../../evidence/web/evolution-20261230/r25/README.md)。

### R25 · 公開版核對

[GitHub Pages 驗證](../../../evidence/web/evolution-20261230/r25/pages/README.md) PASS。主線 a4ef6ae1、網站 4aa87ce3、遊戲 741c3ed8。全站 427 項回應與候選目錄相同，兩個直入連結都能由起點加速，重開保留輔助線。晴天最慢 1% 為 43.89 FPS，夜雨覆測為 46.07 FPS。亦保留 32.31 及 33.01 FPS 兩次失敗，實體電話表現 UNVERIFIED。

### R26 · VERIFY / REVIEW · edebe181

[配對圖片、日夜行車影片及逐圈結果](../../../evidence/web/evolution-20261230/r26/README.md)。天橋底與星際夜間後窗變化幅度分別 47.62% 和 49.02%。獨立 Sol 程式碼審核沒有發現阻塞，一度欠缺的全圈 WebKit 手機模擬已補測。晴天與夜雨時間門檻通過，分別有 3 和 0 幀超過 50 ms。相比上輪兩次起步各多約 1.3 秒。無法從這些數據推論實體 iPhone 速度、散熱或玩家評分。拖動對照的把手原來遮住橋燈，移至底部後在兩個瀏覽器覆測。總統酒店牆身的過強車燈反應另立驗收。

### R27 · VERIFY / REVIEW · e2cf9685

本機正式匯出檔的[行車畫面與結果](../../../evidence/web/evolution-20261230/r27/README.md)包括星際至總統酒店之間補回的成和閣。分開核對酒店及住宅受光、23 組追車畫面、九組地面視角、GT 和白車正反向、WebKit 晴天和夜雨完整圈。剔出中途降解像度的簷口相片及一圈高主機負載夜雨，保留原始量度並重跑。晴天最長一幀 73 ms，約在 5.43 公里，原因未確認。獨立程式審查指出地標改名風險，已加入日夜材質綁定測試。沒有實體 iPhone 或人手辨識評分。下一項依相片調整酒店塔冠及四金閣。

### R28 · VERIFY / REVIEW · 26f0a3a3

目標為從車手位置認出總統酒店至葡京前的街區。改建住宅、藝園、酒店塔身，修正早期候選路緣侵入，保留[失敗紀錄及 35 組行車視角的核對](../../../evidence/web/evolution-20261230/r28/README.md)。原生回歸、正反四圈、雙引擎圖集及舊版開站後換包均通過。晴天和夜雨各採用第一個符合壓力條件的完整圈，最慢 1% 分別為 46.96、43.18 FPS，不推論性能增益。首個夜雨圈因主機負載獨立列出。第二圈有 102、58、61 ms 三次長幀，仍要追查。站點精簡至 632,149,977 bytes，保留上一套遊戲。視覺分數未重評。下一步驗證葡京彎及 50 米牌。**PARTIAL PASS**，手機真機待驗。

### R29–30 · VERIFY / REVIEW · a3b6295f → 5d1b26fa

封口基線及兩版較窄的試作留有[對照照片](../../../evidence/web/evolution-20261231/r30/README.md)。反跑早期只能看到側面的箭嘴，現改在迎向來車的公園欄顯示。實車以約 42 km/h 通過，提示線關閉。覆核後修正比較車、酒店台階及公園邊界，另補驗日出陰影。抽查 54,264 處，最大路面高差 1.98 毫米以下。原生回歸 278 項單元、17 項整合、50 項賽道及其餘模式均通過。

### R30 · REVIEW / ITERATE · 5d1b26fa

首次在完整圈量到 1,528–1,536 米附近分別有 55、162 ms 畫格。同物件按原本方向及原有色彩預載後，[正反向診斷](../../../evidence/web/evolution-20261231/r30/test/verified-preload.json)在日間及夜雨均無途中程式連結。獨立覆核要求補足非 headless 及乾淨版實證。兩次 GPU 啟動、13 個畫面、31 個內容包和四次診斷已對版本。全圈效能及網上換版另驗。

### R30 · VERIFY · 完整圈

晴天及夜雨各完成一圈。第 40 至 54 秒內，最慢一幀由 55 / 162 ms 變為 23 / 23 ms。全圈 P99 均為 21 ms，兩圈均無途中著色器連結或超過 50 ms 畫格。夜雨另有一次中斷，沒有完賽資料，保留樣本。這是 Mac WebKit 測試，沒有實體 iPhone 結論。相對 R28，晴天最慢 1% 由 46.96 變為 45.77 FPS，夜雨由 43.18 變為 46.68 FPS。沒有據此判定整體效能提升。

## R31　香港兩線及澳門髮夾彎

[R31](../../../evidence/web/evolution-20261231/r31/README.md) 在首版可駕駛香港場景後，覆核尖東幕牆、下通道夜雨、商業街、海旁黃格及山頂。獨立覆核指出荃錦矮壆上方仍能撞牆。按實物輪廓修改，重新測試沿邊及直撞。舊車窗燈光索引逆向偏 116.78 米，修正為正反共用物理站位。[澳門髮夾彎](../../../evidence/web/evolution-20261231/melco/README.md)兩向關閉輔助穿過原牆，另測兩部車正反各完整一圈。第二次獨立審查未發現以上項目的源碼阻塞，另要求證明最終匯出版幀時間及公開載入。

第三次獨立審查重算最終七場 WebKit 結果，確認每場符合預設門檻。178 ms 和 85 ms 的單幀停頓仍有記錄，成因未確定。覆核結論為可發布至 GitHub Pages，正式網址讀回和實體 iPhone 另驗。

## R31.1　澳門髮夾彎接地

純地面兩次試驗都未達單格 60 mm，亦揭示 4,023 米另一處顛簸。合併較小的橫坡修正和有條件的接地檢查，四組同設定實跑最大圈時差 0.20 秒。獨立覆核後補測原欄外走線及彎外變化，重錄內置領跑圈。[原型試驗](../../../evidence/web/evolution-20261231/melco-grade/test/prototypes.json)分開記錄，車庫未隨本輪上線。

## R31.3　東望洋外線、葡京及香港路肩

`e383d18` 夜雨及 `d924875` 反向慢 1% 曾未達標。獨立審查指出跨賽道共用橫坡和欠缺真正飄移試驗。後續 `eab29f1` 修正香港支承面並用隔離存檔重播，包括舊欄外連續計分和真撞欄中斷兩種結果。修正後的最終檢查屬 SELF-REVIEW，不能把前輪的審查當成本輪簽核。

## R32　東京首都高 C1

重建路線及樓宇後，原生視角揭露幾個具體錯誤。採用雙方向反光路牌後，迎光箭嘴出現連片白色。第一版修正又令隧道箭嘴過暗。最終把開放街道日照、隧道反射及樹冠受光分開，並以一致驅動訊號重錄四段實跑。暖機時間另外列出，避免把載入改善誤報為整場提速。[測試結果和未驗收範圍](../../../evidence/web/evolution-20261231/r32/README.md)。

## R33　十六車車庫及高速入彎

四架有下壓力的新車首組澳門全油圈共 11 次撞牆，只延後煞車後增至 15 次。重做轉向時的制動餘量，再收窄經典組介入，最終 100 個主測圈和 6 個關閉自動漂移的補測圈均無接觸或重置。保留失敗樣本，另列近似車寬最窄點。公開網站九次起步及舊客戶端交接成功。東京反向第一輪最慢 1% 為 38.4 fps，低於原有門檻。[完整結果與限制](../../../evidence/web/evolution-20261231/r33/README.md)。

## R34　東京 C1 沿河街景及實跑驗證

R34 遊戲版 073ae1e。GitHub Pages a05ad54。晴天、逆向晴天、雨夜三圈皆符合既定畫質和幀距門檻，零接觸及罰時。另兩圈診斷觀察到長幀主要在瀏覽器回呼之間，根因未確認。順向 120 米牌面仍受遮擋。實機 iPhone 評價未取得，整體 PARTIAL PASS。詳見[證據](../../../evidence/web/evolution-20261231/r34/README.md)。

## R35　首次選車及進入 360° 車房

R35 遊戲版 6c88e360。首次判讀只量到地台，覆核後另測車身提交、玻璃、車漆及載入提示。獨立覆核前三組的一般選車、開房目標通過。連按仍可看見地台先出現，模式頁的停頓未解決。澳門整圈畫質維持，未證明有幀率提升。整體 PARTIAL PASS。[測試結果](../../../evidence/web/evolution-20261231/r35/README.md)

R35 發佈後回讀已完成。[Pages 核對及限制](../../../evidence/web/evolution-20261231/r35/README.md#github-pages-回讀)涵蓋 497 個公開回應、更新前已開分頁、四條特別路線起步及觸控、兩個試駕入口和相簿。部署 97c0bc11，實際遊戲 6c88e360。發佈驗證 PASS，快速連按及實體裝置保留原判。

## R36　CONCEPT GT

ROUND R36 · VERIFY / REVIEW · 遊戲 3ae301ad · 比較頁 10d174f2 · PARTIAL PASS

同一架 GT 在展廳、澳門、香港及首都高重新拍攝。修正前唇、尾燈、尾翼、玻璃及大幅俯仰時車身穿地風險。[舊版](../../../evidence/web/evolution-20261231/r36/views/before/nose.png) · [新版](../../../evidence/web/evolution-20261231/r36/views/after/nose.png) · [行駛對照及測量](../../../evidence/web/evolution-20261231/r36/README.md)。五段固定輸入成績不變，抽樣車殼最低由 12.54 升至 39.54 mm。實體手機與玩家分數變化 UNVERIFIED。瀏覽器新舊版都曾在負載高時出現超過 50 ms 的幀，新版雨夜單幀最長 170.4 ms，追加重跑未重現。從選單入 GT 車庫到下一幀回調中位延遲增加 1.75–8 ms，直接網址增加 71–107 ms。兩次樣本不能證明長期幅度。獨立覆核的淨空、入口及封裝問題已更新驗證。下一輪從澳門起步區及水塘彎着手。

R36 發佈後回讀完成。[Pages 核對及限制](../../../evidence/web/evolution-20261231/r36/README.md#github-pages-回讀)涵蓋 514 個公開檔案、舊版分頁續跑、四條特別路線起步及觸控、GT 展廳與三個環境試駕、兩個方程式入口。靜態分支 bbfd9956，遊戲 3ae301ad。發佈驗證 PASS，圈速和幀距仍採用本機量度，實體裝置未驗收。

## R37　東望洋起步、水塘看台與外港

由上線遊戲 `3ae301ad` 對照 `a194cb8c` 的場景改造及 `b757e011` 的起步修正。[實際錄影](../../../evidence/web/evolution-20261231/r37/Guia.mp4)及[前後對照](../../../evidence/web/evolution-20261231/r37/)顯示維修區、彎外看台及外港；逆向黃昏第 30 幀車道高光超過 220/255 的像素由 1,876 降至 30，同一太陽範圍仍為 2,024。兩個樹冠程式轉到載入階段。[五組固定輸入](../../../evidence/web/evolution-20261231/r37/laps/results.json)共 62,600 個物理更新，軌跡、計時和分段一致。實體 iPhone 和玩家主觀評分 UNVERIFIED。

R37 [GitHub Pages 發佈](https://github.com/penny323mo/touge-run/actions/runs/53104149892)及[回讀](../../../evidence/web/evolution-20261231/r37/pages/) PASS。主分支的發佈點 b944b514，遊戲 b757e011，Pages 562089a7。514 項公開檔案、原有分頁、四線起步、觸控及試駕入口已核對。

## R38　尖東梳士巴利道、行車地道與海濱夜景

R38 尖東梳士巴利道，R37 `b757e011` → `2eae8149`。地道對向路由單色改為同類瀝青，燈光在洞口過渡。海濱樹列保留出口和梯段，街舖及矮燈照到近處地面與枝幹。對照[24 秒同步錄影](../../../evidence/web/evolution-20261231/r38/Salisbury.mp4)和[原圖、全圈及測試](../../../evidence/web/evolution-20261231/r38/README.md)。原生和 8 圈網頁回歸達標，四圈新版平均 60 FPS，最慢 1% 為 43.11–47.91 FPS。首輪 Chromium 新版雨夜起步 26.47 秒，第二輪 10.05 秒，保留首次慢起步紀錄。沒有實體 iPhone 長時間或主觀評分資料。

R38 [GitHub Pages 發佈](https://github.com/penny323mo/touge-run/actions/runs/53108831515)及[回讀](../../../evidence/web/evolution-20261231/r38/pages/) PASS。主分支的發佈點 ac97d350，遊戲 2eae8149，Pages 4cc65eb1。514 項公開檔案、原有分頁、四線起步、觸控及試駕入口已核對。

R38 [直接開局及首都高重開](../../../evidence/web/evolution-20261231/r38/README.md#公開連結開局及重開) PARTIAL PASS。公開版尖東雨夜同時進行其他測試時需 47.810 秒起步，兩次獨立重測為 22.096 及 21.673 秒。保留一次瀏覽器啟動失敗及一次 WebKit 首都高倒數後黑屏。四線重測正常，另在同一分頁連續重開首都高三次，3.056–3.076 秒回到駕駛，均有畫面並能再加速至 43.88 km/h。首次異常原因未明。

R38 [同解像度全圈補測](../../../evidence/web/evolution-20261231/r38/common/) PASS。兩個瀏覽器均用 1584 × 732，原來八圈全部保留。新增四對新舊版全圈，新版四圈最慢 1% 為 43.0–48.94 FPS，P99 為 19.9–23 ms。未發現新版本中途降畫質、撞牆或超過 50 ms 的幀。WebKit 晴天最慢 1% 略低於舊版，沒有據此推算效能提升。Sol 獨立覆核的範圍為原本八圈及公開啟動與重開紀錄。本組補測為 SELF-REVIEW。

## R39　特別賽道進場

|項目|本機交付前檢查|
|---|---|
|ROUND / CURRENT PHASE|R39 · VERIFY / REVIEW / ITERATE|
|CURRENT COMMIT / VERSION|來源基線 27a52e11，公開遊戲 2eae8149，交付版 f3e70d88|
|OBJECTIVE|修正接收完整回應後仍然不能起步，保留取消、重試和畫質|
|ACTUAL IMPROVEMENTS|澳門和東京原本四次失敗，現四次均能以踏板操控。共用限速三局沒有中止重複下載|
|BEFORE / AFTER EVIDENCE|[真實畫面、按鍵與數據](../../../evidence/web/evolution-20270101/r39/second/README.md)|
|TEST RESULTS|四線入口、下載中改選、斷線、取消及東京連續重開三次通過。八場完整比賽到終點，另有 458 項原生回歸|
|PERFORMANCE COMPARISON|尖東雨夜冷啟動中位數 Chromium 24.135 → 7.657 秒，WebKit 8.420 → 7.442 秒。交付版四場最慢 1% 43.62–49.78 FPS，P99 19.5–22 ms，超過 50 ms 共 0 幀。晴天 WebKit 開局未證穩定加快|
|QUALITY SCORE CHANGES|UNVERIFIED。此輪沒有新的玩家評分|
|REGRESSIONS|曾淘汰 d8abf655，原因是兩次都中止後重載東京，浪費約 23 MB。交付版未再重現|
|REMAINING ISSUES|實體 iPhone、長時間溫度、曾有的黑屏未能確證。慢線冷開局仍超過半分鐘|
|NEXT PRIORITY|核對 GitHub Pages 舊頁籤和新局，另查荃錦草坡與林線|
|VERDICT|PASS（只限已完成的本機交付門檻）|

## R39 公開版覆核

|項目|結果|
|---|---|
|ROUND / CURRENT PHASE|R39 · VERIFY / REVIEW|
|CURRENT COMMIT / VERSION|交付 main 624bb7a8、Pages 3dcf5455、遊戲 f3e70d88|
|OBJECTIVE|公開站實際開車、重開同跨版續用|
|ACTUAL IMPROVEMENTS|東京及澳門雨夜可以直入加速再煞停。切換之前開啟嘅分頁亦成功用舊版進入澳門|
|BEFORE / AFTER EVIDENCE|[舊版、公開版直入及實拍](../../../evidence/web/evolution-20270101/r39/second/README.md#github-pages-公開版)|
|TEST RESULTS|四線主頁、輔助線開關與復原、倒數重開三次通過。第二輪 HTTP 全部 514 個檔案相符|
|PERFORMANCE COMPARISON|尖東 GT 雨夜 Chromium 原一次 23.076 秒，本次 13.575、13.173 秒。WebKit 原一次 17.327 秒，本次 13.496、15.390 秒。非受控網絡，唔推算百分比|
|QUALITY SCORE CHANGES|UNVERIFIED，無新玩家評分|
|REGRESSIONS|一次舊版 TRK-07L 傳輸中斷，即時重取及全站重驗皆相符|
|REMAINING ISSUES|iPhone 真機、發熱、未能重現嘅黑屏仍待核實|
|NEXT PRIORITY|荃錦公路石坡、路樹及遠山層次|
|VERDICT|PASS，限上述公開站自動化操作及檔案核對，SELF-REVIEW|

## R40　荃錦公路邊坡與林線

|項目|結果|
|---|---|
|ROUND / CURRENT PHASE|R40 · VERIFY / REVIEW / ITERATE|
|CURRENT COMMIT / VERSION|遊戲 cf132e1c，比較 f3e70d88|
|OBJECTIVE|荃錦公路近坡、樹群、天空同車漆反射連貫，夜雨可辨認路肩|
|ACTUAL IMPROVEMENTS|按路樹登記及斜坡資料重建林線、切坡、植被受光同路燈反光，保留路徑與控制|
|BEFORE / AFTER EVIDENCE|[52 對原圖](../../../evidence/web/evolution-20270101/r40/gallery.md) · [31.5 秒連續對照](../../../evidence/web/evolution-20270101/r40/film/Twisk.mp4)|
|TEST RESULTS|原生、分包、路樹淨空、真實場景鍵盤及模擬觸控通過。兩輪全程效能未過|
|PERFORMANCE COMPARISON|[全程](../../../evidence/web/evolution-20270101/r40/README.md) WebKit B1/2 最慢 1% 為 36.27/39.62，A1/2 為 41.51/41.50。Chromium B1/2 達標，B3/4 未過|
|QUALITY SCORE CHANGES|主觀山景 54 → 72/100。未有玩家評分|
|REGRESSIONS|全程候選版只有 3/8 保持畫質及達標。有主機高壓時間重疊，未釐清原因|
|REMAINING ISSUES|真機幀距、發熱、持續低幀保護與重試清晰度|
|NEXT PRIORITY|處理重試後解像度，重建荃灣至川龍近景建築，實測手機導航及續跑|
|VERDICT|PARTIAL PASS|

## R41　實景續跑、路段導覽與荃錦街景

|欄位|實際結果|
|---|---|
|ROUND|R41|
|CURRENT PHASE|VERIFY → REVIEW，公開站獨立記錄|
|CURRENT COMMIT / VERSION|R39 f3e70d88，街景基準 R40 cf132e1c，街景及導航 f9115af5，修正起步後 f6b8f12a|
|OBJECTIVE|令各段位置清楚、完賽可以一按續跑、雨夜仍睇得出村落層次，重試時保護清晰度|
|ACTUAL IMPROVEMENTS|實景計時賽完賽後可直接去下一站，四條實景路線按進度顯示目前路段、下一個地點同餘下距離。荃錦公路補回住宅退台、露台、簷口、山景反射及夜間外牆受光。窄螢幕移開會遮住車尾嘅提示，修正回選單後預下載未停止。|
|BEFORE / AFTER EVIDENCE|[R41 實跑報告](../../../evidence/web/evolution-20270101/r41/README.md) · [同機位影片](../../../evidence/web/evolution-20270101/r41/film/Architecture.mp4) · [手機行車](../../../evidence/web/evolution-20270101/r41/film/Seafront.mp4)|
|TEST RESULTS|原生 465 項、分包、51 段定位、945 對錄影片格、四次轉場與斷線復原。獨立 Sol 覆核程式及畫面，效能逐場另驗。|
|PERFORMANCE COMPARISON|配對中位數按平均 FPS、1% low FPS、P95 ms、P99 ms 排列。晴天 WebKit 59.99 / 43.7 / 21.0 / 22.0 → 59.98 / 43.15 / 21.0 / 22.0。雨夜 Chromium 60.0 / 49.7 / 18.6 / 19.55 → 60.0 / 48.39 / 18.9 / 19.95。候選版 4/4 次保持畫質兼達到幀距標準。2 場有全機壓力，無法單獨歸因。|
|QUALITY SCORE CHANGES|UNVERIFIED。未做玩家盲測，無新評分。|
|REGRESSIONS|晴天 B1 有 7 幀超過 50 ms，最長 94 ms，B2 全程最長 29 ms。雨夜兩程最長 31.3 及 30.1 ms，先前的即場編譯沒有重現。晴天和雨夜最慢 1% 中位數均略低，未證實速度提升。|
|REMAINING ISSUES|桌面 WebKit 及 Chromium 未能驗收實體 iPhone 發熱、觸控延時、長時間穩定性或玩家觀感。主機負載有差異，晴天第一程卡頓成因未能獨立分辨。|
|NEXT PRIORITY|先驗收 Pages 舊頁面轉接及實際操控，再驗收尖東海旁行人和巴士對場景比例、光線和導航可讀性的影響。|
|VERDICT|PASS|

## R41　GitHub Pages 公開驗收

|欄目|結果|
|---|---|
|ROUND|R41|
|CURRENT PHASE|公開版驗收，SELF-REVIEW|
|CURRENT COMMIT / VERSION|遊戲 f6b8f12a，發布來源 5f046325，Pages 71ce54bd|
|OBJECTIVE|新開分頁和換版前已開分頁均可進入實景賽。|
|ACTUAL IMPROVEMENTS|改版前已經打開嘅分頁喺部署後揀 TRK-17，保留上版引擎及內容包，入賽後實際開到 42.15 km/h。|
|BEFORE / AFTER EVIDENCE|[換版前](../../../evidence/web/evolution-20270101/r41/pages/handoff/before-phone.png) · [換版後](../../../evidence/web/evolution-20270101/r41/pages/handoff/moving-phone.png) · [公開站實測](../../../evidence/web/evolution-20270101/r41/README.md)|
|TEST RESULTS|514 項公開檔案一致，兩瀏覽器各兩次油門及煞車，四站主頁起步、輔助線及三次 TRK-17 重開通過。|
|PERFORMANCE COMPARISON|完整行車比較見上。公開站重開含倒數為 3.271、3.062、3.048 秒，各取樣一次，無同網路加速結論。|
|QUALITY SCORE CHANGES|UNVERIFIED，無新玩家分數。|
|REGRESSIONS|公開站流程未發現中斷。完整測試仍保留晴天 B1 七幀超過 50 ms 的記錄。|
|REMAINING ISSUES|實體手機、發熱及玩家觀感未驗。|
|NEXT PRIORITY|驗收海旁行人、巴士、梳士巴利道隧道嘅連續車尾畫面。|
|VERDICT|PASS|

## R42　尖東海旁嘅街道比例

|欄目|結果|
|---|---|
|ROUND|R42|
|CURRENT PHASE|本機 REVIEW，公開站另列|
|CURRENT COMMIT / VERSION|f6b8f12a → 77cf8a2a|
|OBJECTIVE|起步、永安廣場同帝國中心外，讓玩家一眼讀到車速、路旁行人同建築物嘅比例，留出乾淨嘅賽道視線。|
|ACTUAL IMPROVEMENTS|起步、永安廣場同帝國中心有十個獨立步態嘅行人，巴士停喺對面站位。雨夜兩組行人交接，連續清楚可見時間由 517 增至 617 毫秒。|
|BEFORE / AFTER EVIDENCE|[同機位影片](../../../evidence/web/evolution-20270102/r42/film/Harbour.mp4) · [網頁雨夜](../../../evidence/web/evolution-20270102/r42/film/HarbourNight.mp4) · [實跑報告](../../../evidence/web/evolution-20270102/r42/README.md)|
|TEST RESULTS|引擎測試 465 項、打包測試 10 項、網頁檢查、正反向圖形場景、16 對手機尺寸畫面、四站選單及觸控、雙瀏覽器油門與煞車。|
|PERFORMANCE COMPARISON|平均及最慢 1% FPS、P95 及 P99 ms 嘅中位數。晴天 WebKit 60.0 / 45.87 / 20.0 / 21.0 → 60.0 / 45.8 / 20.0 / 21.0。雨夜 Chromium 60.0 / 48.68 / 18.8 / 19.95 → 60.0 / 49.08 / 18.75 / 19.8。候選版 4/4 次達到畫質及幀距門檻，行駛中編譯或連結 0 次。|
|QUALITY SCORE CHANGES|UNVERIFIED，無新玩家評分。|
|REGRESSIONS|四對完整行車同雙瀏覽器觸控未見新增撞牆、行駛中編譯、降畫質或反覆卡頓。晴天最慢 1% FPS 中位數略跌約 0.07，唔宣稱效能提升。|
|REMAINING ISSUES|原速經過海旁時兩組人交接嘅觀察餘量僅 16.642 毫秒。單一組唔夠 600 毫秒。實體 iPhone、發熱、玩家主觀感受同外置碟事件成因未驗證。|
|NEXT PRIORITY|核對梳士巴利道地道進出時嘅天光、反射、路界同對手車燈。|
|VERDICT|PASS|

## R42　GitHub Pages 公開驗收

|欄目|結果|
|---|---|
|ROUND|R42|
|CURRENT PHASE|公開版驗收，SELF-REVIEW|
|CURRENT COMMIT / VERSION|遊戲 77cf8a2a，發布來源 c35723d0，Pages 5127b96d|
|OBJECTIVE|新開分頁和換版前已開分頁均可進入實景賽。|
|ACTUAL IMPROVEMENTS|改版前已經打開嘅分頁喺部署後揀 TRK-16，保留上版引擎及內容包，入賽後實際開到 43.98 km/h。|
|BEFORE / AFTER EVIDENCE|[換版前](../../../evidence/web/evolution-20270102/r42/pages/handoff/before-phone.png) · [換版後](../../../evidence/web/evolution-20270102/r42/pages/handoff/moving-phone.png) · [公開站實測](../../../evidence/web/evolution-20270102/r42/README.md)|
|TEST RESULTS|514 項公開檔案一致，兩瀏覽器各兩次油門及煞車，四站主頁起步、輔助線及三次 TRK-16 重開通過。|
|PERFORMANCE COMPARISON|完整行車比較見上。公開站重開含倒數為 3.070、3.053、3.050 秒，各取樣一次，無同網路加速結論。|
|QUALITY SCORE CHANGES|UNVERIFIED，無新玩家分數。|
|REGRESSIONS|舊分頁、新分頁、四條特殊路線同重開操作未見新增故障。首次香港主頁組別嘅中斷唔計成通過。|
|REMAINING ISSUES|實體手機、發熱及玩家觀感未驗。|
|NEXT PRIORITY|對照梳士巴利道地道入口、燈槽、天花反射、對手車燈同出洞嘅明暗變化。|
|VERDICT|PASS|
