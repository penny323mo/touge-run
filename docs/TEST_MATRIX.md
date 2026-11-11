# TEST MATRIX

更新：2026-11-11 · Build `0.1.0-m0+afd99139` · Reviewer：Coordinator（**SELF_REVIEW**，未有獨立審核）

## 層級結果（最新一次：`evidence/tests/B01b-final-20261111T012729Z/`）
| 層級 | 內容 | 結果 | 環境 |
|---|---|---|---|
| T0 | import / parse | PASS | Godot 4.7.2 headless，macOS 27.0，Mac mini |
| T1 | 單元（輸入、觸控狀態、CarDynamics 劇本、TRK-01 規格） | 21 PASS / 21 RUN / 21 TOTAL | 同上 |
| T2 | 場景整合（測試場：落地、直線、復位、撞牆、上落坡、漂移、暫停） | 7 PASS / 7 RUN / 7 TOTAL | 同上，真 Godot 物理 |
| T2 | TRK-01 端到端（自動駕駛全程 + 撞欄 + 卡欄脫困） | 1 PASS / 1 RUN / 1 TOTAL | 同上 |
| T3 | Web export + manifest | PASS | build SHA256 `9dd3317db7c0bdb13bbce8e0544126b56d14cdd9e3a41966a6b58825acd68b41` |
| T4 | 桌面瀏覽器 E2E（Playwright Chromium 157：載入、鍵盤、CDP 多點觸控、blur 暫停、直向遮罩） | 人手驅動腳本，全部符合預期；**未做成可重跑嘅自動化腳本** | Apple M6，ANGLE Metal |
| T5 | iPhone 真機 | **NOT_RUN — DEVICE_UNVERIFIED** | — |
| T6 | 用戶試玩 | **NOT_RUN** | — |

## 18 個 AC
**6 PASS / 6 RUN / 18 TOTAL · 12 NOT_RUN**（PASS 只代表「喺列明嘅層級通過」，唔代表 iPhone 通過）

| AC | 內容 | 狀態 | 已有證據 / 欠缺 |
|---|---|---|---|
| AC-001 | iPhone Safari 入到遊戲冇黑畫面 | NOT_RUN | 桌面 Chromium 載入 OK、0 console error；欠 T5。註：未有主選單（M2） |
| AC-002 | iPhone 多指油門 + 轉向 + 漂移 | NOT_RUN | T1 邏輯 PASS；T4 CDP 三指 PASS（1280×720 同 844×390）；欠 T5 |
| AC-003 | 入彎、漂移、反軚、回正，冇無限 spin | PASS（T1/T2/T4 桌面） | drift 劇本、120 s 亂數輸入 fuzz：yaw ≤ 2.6 rad/s、slip 有界 |
| AC-004 | 30 / 60 FPS 物理冇重大差異 | PASS（T1/T2） | 30/60/120 Hz 終點差 ≤ 0.6%；引擎內 30 vs 60 Hz 差 1.18 m |
| AC-005 | 護欄碰撞：唔穿、唔彈飛、唔永久卡死 | PASS（T2） | 測試場牆 + TRK-01 護欄 + 卡欄脫困回歸測試 |
| AC-006 | 上落坡貼地，唔穿路面 | PASS（T2） | 7° 坡 0 幀騰空；TRK-01 全程 0 幀騰空、最大低於路面 0.12 m |
| AC-007 | Checkpoint 順序 | NOT_RUN | 未實作（M2） |
| AC-008 | 倒數→計時→終點→結果→重試 | NOT_RUN | 未實作（M2） |
| AC-009 | 復位到合法位置 + 懲罰 | NOT_RUN | M0 只有回起點復位（T2 PASS）；最近合法點 + 5 s 懲罰未實作（M2） |
| AC-010 | Safari 背景 / 返回：暫停、油門唔卡 | NOT_RUN | T2 + T4（blur 事件）PASS；欠 T5 真實切 App |
| AC-011 | 橫直切換冇錯位 | NOT_RUN | T4 模擬視口：直向出遮罩並暫停；欠 T5 |
| AC-012 | 候選版連續 5 次全流程 | NOT_RUN | 未有比賽流程 |
| AC-013 | Build 可追溯到 commit | PASS（T3） | `evidence/builds/BUILD_MANIFEST-afd9913.json`；HUD / console 顯示 commit |
| AC-014 | 非自製資產有授權 | PASS | 冇任何第三方美術 / 音效；見 `licenses/LICENSE_LEDGER.md` |
| AC-015 | 用戶認可手感 | NOT_RUN | 等 Penny 試車 |
| AC-016 | 完整首版視覺，唔用白模 | NOT_RUN | 已有程序化山路同車（過渡版）；Blender 正式模型未做（M4）；等 Penny 判斷 |
| AC-017 | iPhone + 桌面性能達標 | NOT_RUN | 桌面：中位 120 FPS、p95 8.33 ms（舊測試場 120 s；TRK-01 只量咗 10 s）；iPhone 未量 |
| AC-018 | 新玩家 30 秒內識玩 | NOT_RUN | 未有人手測試 |
