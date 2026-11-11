# Master Plan v1.0 審核（B00）

審核日期：2026-11-11 · 審核者：Coordinator（SELF_REVIEW，非獨立審核）

## 1. 結論
規格可以執行，冇阻止 M0 開工嘅矛盾。以下缺口用「可回滾預設」處理，全部記入 `DECISIONS.md`。

## 2. 規格缺口同採用嘅預設
| # | 缺口 | 預設（可回滾） | 記錄 |
|---|---|---|---|
| G-01 | §3.1 指定 Godot 4.7.2，但本機冇裝 | 由官方 GitHub release 下載 4.7.2-stable，SHA512 驗證，放 repo 外 `_toolchain/` | D-001 |
| G-02 | §4.1 首選 CharacterBody3D 但要求 ADR 先定 | B01 用 CharacterBody3D + 純函數 CarDynamics 做 M0 demo；B02 實驗後出 ADR-PHY-001，狀態 Proposed | D-004 |
| G-03 | §4.8 `brake_force` 冇講單位 | 全部用加速度（m/s²），唔用牛頓；mass_estimate 暫時只係資料 | D-005 |
| G-04 | §8.1 `reset`/`pause` 係電平定邊沿冇講 | 邊沿觸發（只喺請求嗰個 tick 為 true） | D-006 |
| G-05 | §8.5「56×56 CSS px」同 Godot canvas 單位嘅換算冇講 | stretch=canvas_items/expand，掣大小 = 視口高度 24%（iPhone 橫向 390 CSS px 高 ≈ 94 CSS px） | D-007 |
| G-06 | §10 要繁中 UI，但 Godot Web 冇系統字型 fallback | M0 HUD 用 ASCII；M3 前要 bundle 一隻 OFL 授權 CJK 字型（子集化）。新風險 R-011 | D-008 |
| G-07 | §14.1 FPS 門檻冇指定 iPhone 型號 | 待 Penny 提供實測機型；Test Matrix 記錄機型同 iOS 版本 | 待決 Q-01 |
| G-08 | §15.3 Preview 部署算唔算「需要批准」唔清晰 | 當作需要批准：建立 Vercel 專案 = 外部帳戶動作。未做 | 待決 Q-02 |
| G-09 | §4.5/AC-004「30 vs 60 FPS」指 render FPS 定 physics tick 冇講 | physics 固定 60 Hz tick（render FPS 唔影響）；另外測 30/60/120 Hz tick 收斂性 | D-009 |
| G-10 | §9.5 自動復位條件（翻車/卡死）嘅判定門檻冇定 | M0 只做手動復位 + 跌出世界（y < -30）自動復位；其餘 M2 定 | D-010 |
| G-11 | 文件 §0/§18 指定 Coordinator = Claude Fable 5.2 | 本 session 前半（B00 環境 + B01 實作）實際由 Claude Opus 5.5 執行，後半轉 Fable 5.2。如實記錄 | STATUS |

## 3. 新增 / 修訂風險
- **R-011（新）CJK 字型**：Web build 冇字型 fallback，繁中會變豆腐字。M3 前解決。
- **R-012（新）wasm 體積**：引擎 wasm 39.5 MB（gzip ≈ 10 MB）。達 ≤80 MB 目標，但 iPhone 上解壓 + 編譯時間未量度。
- **R-001/R-004**：仍然 OPEN，只可以由 iPhone 真機關閉。

## 4. 建議修訂（待 Penny 決定，未自行改動產品方向）
1. §4.2 模組清單加一句：`CarDynamics`（純函數模型）同 body host 分離，方便 headless 測試。已實作，屬架構細節。
2. §16.2 加一條 AC：「Web build 喺 iPhone 冷啟動到可操作 ≤ 20 s」（而家只喺 §14.3 提及，冇 AC 編號）。
3. §8.3 手機轉向建議日後試「滑桿式」類比轉向；M0 先用數碼左右掣。

## 5. 待 Penny 決定
- Q-01：驗收用邊部 iPhone（型號 / iOS 版本）？
- Q-02：可唔可以開一個**新**嘅 Vercel 專案做 Preview（唔掂任何現有專案）？iPhone 真機測試最直接嘅 HTTPS 途徑。
- Q-03：Blender 未裝（M4 先需要）。到時用 `brew install --cask blender`（5.3.0）可以嗎？
