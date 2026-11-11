# DECISIONS（決策同假設紀錄）

| ID | 日期 | 決策 | 理由 | 可回滾 |
|---|---|---|---|---|
| D-001 | 2026-11-11 | Godot 4.7.2-stable 官方 build（`4.7.2.stable.official.ed1daf0bf`），放 `../_toolchain/godot-4.7.2/`；`tools/godot.sh` 拒絕其他版本 | §3.1 版本鎖定、R-010 | 係 |
| D-002 | 2026-11-11 | Web export templates 只裝 web_* 到 `~/Library/Application Support/Godot/export_templates/4.7.2.stable/` | Godot 標準位置；最細改動 | 刪目錄 |
| D-003 | 2026-11-11 | Renderer = gl_compatibility；Web preset `thread_support=false`、`extensions_support=false` | §3.3/§3.4 | 係 |
| D-004 | 2026-11-11 | M0 demo 用 CharacterBody3D host + 純函數 `CarDynamics`；最終架構待 ADR-PHY-001 | §4.1 | 係（host 可換，模型唔變） |
| D-005 | 2026-11-11 | CarSpec 縱向參數用加速度（m/s²） | arcade 模型唔需要力/質量；易調 | 係 |
| D-006 | 2026-11-11 | `reset`/`pause` 邊沿觸發 | 避免長按重複復位 | 係 |
| D-007 | 2026-11-11 | UI：1280×720 基準、canvas_items + expand；觸控掣按視口高度比例 | 唔同比例螢幕一致 | 係 |
| D-008 | 2026-11-11 | M0 HUD 全 ASCII；CJK 字型留 M3 | 冇已授權字型；唔阻 M0 gate | 係 |
| D-009 | 2026-11-11 | physics 60 Hz 固定 tick、`max_physics_steps_per_frame=8`；模型全部用 exp(-k·dt) | AC-004 | 係 |
| D-010 | 2026-11-11 | M0 復位：手動 + y<-30 自動；冇時間懲罰（M2 做） | M0 冇比賽系統 | 係 |
| D-011 | 2026-11-11 | 測試唔用第三方框架（GUT 等），自寫 headless runner | 零外部依賴、零授權問題 | 係 |
| D-012 | 2026-11-11 | 車自己持有權威速度向量；engine 嘅 post-slide velocity 只用嚟做碰撞輸出；過坡頂用 `apply_floor_snap()` | 實測：回讀 engine velocity 落斜每 tick 蝕 ~0.75% 速度；Godot 喺速度有向上分量時停用 floor snap | 係 |
| D-013 | 2026-11-11 | 地面接觸用兩條縱向 capsule，車身 box 抬高 0.3 m 只負責撞牆 | 平底 box 邊對面接觸斜面會被當成牆 | 係 |
| D-014 | 2026-11-11 | Git commit 作者用 `-c user.name/user.email`（repo 冇設定 identity）；只限本地，未 push | 保留 Git 歷史（§0.10） | 係 |
| D-015 | 2026-11-11 | 視覺方向：日間寫實 + 街機 HUD（按 Penny 參考圖）；取代黃昏低多邊形風格 | Penny 明確指示 | 係 |
| D-018 | 2026-11-11 | 觸控掣只喺觸控裝置（或第一次觸控後）顯示；HUD 有桌面 / 觸控兩套版面 | 手機轉速錶唔可以壓喺拇指位 | 係 |
| D-019 | 2026-11-11 | 改用 Poly Haven CC0 掃描素材（路面 PBR、地面、HDRI 天空、樹木 impostor）；取代程序生成貼圖 | Penny 要求更高寫實度；CC0 免費、可核實、毋須帳戶 | 係（`tools/fetch_assets.py` 可重現） |
| D-020 | 2026-11-11 | 樹 = 由掃描模型（31 萬 / 176 萬面）渲染嘅雙視角交叉卡片，唔放原模型 | 原模型手機跑唔郁；卡片每棵 4 個三角形 | 係 |
| D-021 | 2026-11-11 | 貼圖行 Godot 匯入管線，VRAM 壓縮（ETC2 + S3TC）+ mipmaps；天空用 lossy、唔壓 VRAM | iPhone GPU 記憶體 | 係 |
| D-022 | 2026-11-11 | 開實時太陽陰影（單一正交 split、95 m）；中位 FPS < 40 自動熄並改用烘焙樹影，< 28 再降渲染解像度到 0.75 | 畫面質素 vs 手機性能；`?shadows=0` 可強制熄 | 係 |
| D-023 | 2026-11-11 | 車改用現成授權模型 "Car Concept"（CC BY 4.0，虛構概念車，21.3 萬面）；程式放樣車身保留做 fallback | Penny 批准用現成高質車模；呢個來源授權可核實、唔使帳戶、唔係真車商標 | 係（刪 .glb 即回退） |
| D-024 | 2026-11-11 | CarSpec 尺寸跟車模：長 3.9、闊 1.94、軸距 2.52、輪半徑 0.343（之前 4.2 / 1.75 / 2.45 / 0.32） | 碰撞體同視覺一致（R-005） | 係 |
| D-025 | 2026-11-11 | 隱藏內飾 / 引擎 / 雨刷（約 6.5 萬面），玻璃用深色反射代替透明 | 追尾鏡頭睇唔到；引擎唔支援 glTF transmission；慳性能 | 係 |
| D-026 | 2026-11-11 | 四條可選賽道 + 主題系統（`TrackCatalog` / `TrackTheme`）：山路、森林、雪地（抓地 ×0.72）、城市夜景；`tools/bake_tracks.gd` 一次烘晒 | Penny 要求城市 / 雪地 / 山路 / 森林 | 係 |
| D-027 | 2026-11-11 | 四架可選車（`CarCatalog`）：三架 CONCEPT 係同一授權車身配唔同塗裝同調校，RETRO COUPE 用自家程式車身 | 搵唔到更多「免帳戶 + 授權清晰 + 高質」嘅車模；如實標示 | 係 |
| D-028 | 2026-11-11 | 選單做主場景（展示廳旋轉車輛、規格條、賽道輪廓、最佳時間）；風格參考 Gran Turismo 系列嘅簡潔呈現，冇用其標誌 / 素材 | Penny 指示參考 GT 系列 | 係 |
| D-029 | 2026-11-11 | 本機最佳時間 `SaveService`（user://，按賽道 + 車）；只有由起點出發嘅完整一圈先計 | 提前做 M3 嘅「本機最佳時間」 | 係 |
| D-030 | 2026-11-11 | 車身 / 鏡頭方向平滑由 slerp 改為 nlerp | slerp 喺近乎平行向量時旋轉軸數值唔穩，每幀報錯（新賽道先暴露）；`tools/test.sh` 而家見到引擎 ERROR 就當 fail | 係 |
| D-031 | 2026-11-11 | 每條賽道可揀順行 / 逆行（`TrackPath.reversed()`）；最佳時間按方向分開 | Penny 要求；原計劃 P1「山路上下行」 | 係 |
| D-032 | 2026-11-11 | 城市主題由深夜改為黃昏，外牆用 CC0 掃描材質 + 反射玻璃 + 地舖招牌，加天際線同行道樹 | Penny：「城市景太低級」；深夜令材質完全睇唔到 | 係 |
| D-033 | 2026-11-11 | 部署到 Vercel 新專案 `touge-run`；第一次部署被 Vercel 自動當 production | Penny 指示部署；iPhone 測試需要 HTTPS | 可用 `vercel remove` 移除 |
| D-034 | 2026-11-11 | 匯出只帶 ETC2 貼圖（唔帶 S3TC） | iPhone 載入 1 分鐘；兩套格式令資源包大一倍。代價：唔支援 ETC2 嘅桌面 GPU 要靠引擎 CPU 解壓（**Windows 桌面未測**） | 係（export preset 一個開關） |
| D-035 | 2026-11-11 | 發佈嘅車模由 `tools/strip_car.gd` 由原檔生成：剔走睇唔到嘅零件同所有發光 / 車牌 / 胎壁貼圖 | 瘦身；而且原檔將 Khronos 商標用發光貼圖印喺卡鉗、倒後鏡、門把、輪圈上，授權唔包括呢啲商標 | 係 |
| D-036 | 2026-11-11 | 引擎 / 資源檔名帶 commit + 時間（`g_<commit>_<time>.*`），只有呢啲檔案用 immutable 快取；`index.html` no-cache | 之前 `index.wasm` / `index.pck` 用固定檔名 + 一年 immutable，重新部署後舊裝置會攞錯版本（§15.2 明確要避免） | 係 |
| D-037 | 2026-11-11 | 鏡頭位置先跟目標速度平移再平滑；車輪顯示轉速上限 14 rad/s + 模糊輪；車模 lod_bias 3（車輪 6） | 真機回報：車太遠、車輪變形 | 係 |
| D-038 | 2026-11-11 | 前輪**顯示**轉角封頂 0.3 rad（物理轉角不變）；模糊盤收窄到輪胎以內（0.16 m）；車輪 lod_bias 64（等同唔簡化） | 真機第二次回報「前輪仲係變型」。量度證實網格變換完全剛性（冇歪斜、縮放一致），問題係：31.5° 打盡時前輪穿出輪拱；上一輪加嘅模糊盤（0.30 m）比輪胎（0.25 m）闊，轉向時露出灰色圓柱 | 係 |
| D-039 | 2026-11-11 | 觸控轉向由左 / 右兩個數碼掣改為**浮動類比搖桿**（左 46% 畫面任何位置落指即出現；死區 7%、曲線 1.35、拖過邊緣時底座跟住走）；`TouchState` 加 `STICK`，鍵盤同舊 LEFT/RIGHT 介面不變 | Penny 要求（參考 MOBA 手遊搖桿）；類比輸入亦解決「低速一撳就打盡」 | 係 |
