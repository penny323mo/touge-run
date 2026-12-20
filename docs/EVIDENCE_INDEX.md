# EVIDENCE INDEX

> 2026-12-20　[Touge Run EVO 1 · R10 實拍及驗收](specs/evolution/EVIDENCE_INDEX.md)　以下保留舊版紀錄。


更新：2026-11-24（build `0.1.0-m0+7797e5a0`；最新測試 `B160-20261124-053805`）

| 證據 | 路徑 | 對應 |
|---|---|---|
| Toolchain | `../_toolchain/godot-4.7.2/`（SHA512-SUMS.txt 驗證 OK；`4.7.2.stable.official.ed1daf0bf`） | B00 |
| T0–T2 日誌 + JSON | `evidence/tests/<批次>-<UTC>/`（最新 `B160-20261124-053805`；每個目錄有 `commit.txt` + `worktree_dirty.txt`） | T0–T2 |
| Build manifest | `evidence/builds/BUILD_MANIFEST-<commit>.json`（B13 起每次部署一個；最新 `7797e5a0`） | AC-013 |
| 正式網址 smoke | `evidence/web/PROD-smoke-*.json`（至 2026-11-12-l）、`PROD-smoke-*.txt`（之後，含 `tools/smoke_prod.sh` 輸出）；截圖 `evidence/web/PROD*.png` | T4 |
| 實際傳輸量 | `evidence/web/PROD-transfer-size-20261113.txt`（33.4 MB，七條賽道；之前六條時 32.7 MB） | §14.3 |
| 自動降級實測（CPU 節流） | `evidence/web/B23-cpu-throttle-20x.json` | AC-017（部分） |
| iPhone 真機（一次，B03 build） | `evidence/device/iphone-20261111-*.png` | T5（部分） |
| CDP 多點觸控（舊 build） | `evidence/web/B01-desktop-chromium-cdp-touch.json` | AC-002（T4） |
| 桌面 120 s 性能（舊測試場） | `evidence/web/B01-desktop-chromium-perf-120s.json` | AC-017（桌面部分） |
| 效能量度（draw call／三角形、手機模擬、長賽道卡頓） | `docs/STATUS.md` B144–B158 及「量度記錄」段；`window.__tougeRun.perf` 有 draw_calls / objects / primitives | AC-017（桌面部分） |
| 車漆前後對比 | `evidence/web/B148-paint-before-after.png`、`evidence/web/B160-paint-rear-glow.png` | AC-016 |
| 物理架構實驗 | `evidence/b02/phy001_compare.json`（v2）、`..._v1_flawed.json`（作廢留檔） | ADR-PHY-001 |
| 第三方資產授權 | `licenses/LICENSE_LEDGER.md`、`licenses/polyhaven_manifest.json`、`web/CREDITS.txt` | AC-014 |

Build 位置：`build/web/`（gitignore；用 `tools/build_web.sh release` 由 commit 重建）。
注意：`evidence/tests/` 入面 boot 行顯示嘅 build_id 係當時 `build_info.gen.json` 嘅值，測試實際跑嘅 commit 以同目錄 `commit.txt` + `worktree_dirty.txt` 為準。
B13 之前有部分 manifest 冇逐次存入 `evidence/builds/`；嗰啲 build 以 git commit + `PROD-smoke-*.json` 入面嘅 build_id 追溯。
