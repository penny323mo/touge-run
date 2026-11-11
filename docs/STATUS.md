# STATUS

更新：2026-11-11 · 最新 build：`0.1.0-m0+12445723`（commit 1244572，build SHA256 9b7f54b1528315b9f9f42b31eb36b30925cb0c717f43ff0df09faad93677f563；之後嘅 commit 只有文件同證據）

## Batch 狀態
| Batch | 範圍 | 狀態 | 備註 |
|---|---|---|---|
| B00 | 環境、repo、SDD 文件基線 | IMPLEMENTED | Master Plan 逐字原文待 Penny 存入；Blender 未裝（M4 先需要） |
| B01 | 最小 Web 3D demo | IMPLEMENTED · TESTED_LOCAL · WEB_EXPORTED · **DEVICE_UNVERIFIED** | 超出原定範圍：已升級為 TRK-01 山路 + 程序化車模（見 SPEC-M0-001 v1.1） |
| B02 | 物理架構實驗 | IMPLEMENTED（實驗 v2）· ADR-PHY-001 = **Proposed** | 有列明嘅實驗限制；最終決定等試車 |
| M0 Gate | iPhone 可顯示、可操作、可復位 | **BLOCKED on T5** | 需要 Penny 用真機跑 `docs/IPHONE_TEST_CHECKLIST.md` |

未部署任何嘢（冇 Vercel 專案、冇 preview、冇 production）。

## 執行者紀錄
Master Plan 指定 Coordinator = Claude Fable 5.2。本 session 前半（環境、B01 第一版、commit 64a94d4 / 28a95ea）由 Claude Opus 5.5 執行，後半（review、TRK-01、B02、文件，commit 0ed24ea 起）由 Claude Fable 5.2 執行。全部審核屬 SELF_REVIEW，冇獨立審核。冇用 subagent。

## Known Issues
| ID | 級別 | 問題 | 處置 |
|---|---|---|---|
| KI-01 | P1（Gate） | iPhone Safari 完全未驗證（顯示、觸控、性能、音效限制、安全區） | 等 T5 |
| KI-02 | P2 | 冇比賽流程：冇主選單、倒數、計時、檢查點、終點判定、成績（M2） | 按里程碑 |
| KI-03 | P2 | 冇音效（M4） | 按里程碑 |
| KI-04 | P2 | UI 全英文；Web build 冇 CJK 字型（R-011） | M3 bundle OFL 字型 |
| KI-05 | P2 | 車模同場景係程序生成嘅過渡美術，唔係 Blender 正式模型；車身冇輪拱開孔 | M4；等 Penny 對現時畫面嘅意見 |
| KI-06 | P2 | 手感數值全部由自動測試定，冇人試過 | AC-015 |
| KI-07 | P3 | 長時間磨護欄時「撞牆次數」會跳好多次（接觸抖動），磨欄減速偏重 | M1 調校 |
| KI-08 | P3 | 自動駕駛 85 s 跑完 TRK-01；人手估計 100–130 s，可能短過 §6.2 目標 2–4 分鐘 | 試車後決定加長定接受 |
| KI-09 | P3 | T4 瀏覽器測試係人手驅動 Playwright，未入 repo 做可重跑腳本 | M3 前補 tests/e2e |
| KI-10 | P3 | 車頭燈 SpotLight 同地形 34.6k 三角 + 1900 棵樹對 iPhone 嘅性能影響未知 | T5 量度後決定要唔要 Low 畫質 |
| KI-11 | P3 | `../_toolchain/godot-4.7.2/tpl/`（解壓咗嘅全套 export templates，約 1.9 GB）係多餘嘅，Agent 嘅刪除被安全檢查擋咗 | Penny 可以自己刪 |

## 下一個 Batch（需要 Penny 先做 T5 / 答 Q-01–Q-03）
見交付報告 §H。

## B01c（2026-11-11）按 Penny 參考圖改視覺方向
日間、程序生成寫實貼圖、闊葉樹 + 灌木牆 + 長草、平滑車身、街機 HUD（轉速錶 / 檔位 / 小地圖 / 自由行計時）。只跟風格，冇用參考遊戲素材或真實車款。
測試：T1 22/22、T2 7/7、T2-track 1/1（`evidence/tests/B01c-20261111T014307Z/`）。截圖：`evidence/web/B01c-day-*.png`。
**未更新**：TEST_MATRIX / EVIDENCE_INDEX / SPEC-M0-001 / DECISIONS / LICENSE_LEDGER 仍然寫住 B01b（afd9913）嘅資料——session 用量到頂，下次補。
新增已知問題：車模仍係程序生成，未達參考圖質素（要 Blender 或有授權車模）；植被 alpha 卡片 overdraw 同未壓縮貼圖對 iPhone 性能未知；轉速 / 檔位只係顯示；冇速度模糊。
