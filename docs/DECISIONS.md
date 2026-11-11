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
