# EVIDENCE INDEX

更新：2026-11-12（build `0.1.0-m0+6fe4a879`）

| 證據 | 路徑 | 對應 |
|---|---|---|
| Toolchain | `../_toolchain/godot-4.7.2/`（SHA512-SUMS.txt 驗證 OK；`4.7.2.stable.official.ed1daf0bf`） | B00 |
| T0–T2 日誌 + JSON | `evidence/tests/<批次>-<UTC>/`（最新 `B14-20261112T013255Z`；每個目錄有 `commit.txt` + `worktree_dirty.txt`） | T0–T2 |
| Build manifest | `evidence/builds/BUILD_MANIFEST-<commit>.json`（最新 `6fe4a87`，build SHA256 `257c8f98150cbadd181fb6912460d69f8c1a05fb2da5cfb3e201adacc9c74d74`） | AC-013 |
| 正式網址 smoke | `evidence/web/PROD-smoke-*.json`（最新 `-20261112-j`）、截圖 `evidence/web/PROD*.png` | T4 |
| iPhone 真機（一次，B03 build） | `evidence/device/iphone-20261111-*.png` | T5（部分） |
| CDP 多點觸控（舊 build） | `evidence/web/B01-desktop-chromium-cdp-touch.json` | AC-002（T4） |
| 桌面 120 s 性能（舊測試場） | `evidence/web/B01-desktop-chromium-perf-120s.json` | AC-017（桌面部分） |
| 物理架構實驗 | `evidence/b02/phy001_compare.json`（v2）、`..._v1_flawed.json`（作廢留檔） | ADR-PHY-001 |
| 第三方資產授權 | `licenses/LICENSE_LEDGER.md`、`licenses/polyhaven_manifest.json`、`web/CREDITS.txt` | AC-014 |

Build 位置：`build/web/`（gitignore；用 `tools/build_web.sh release` 由 commit 重建）。
注意：`evidence/tests/` 入面 boot 行顯示嘅 build_id 係當時 `build_info.gen.json` 嘅值，測試實際跑嘅 commit 以同目錄 `commit.txt` + `worktree_dirty.txt` 為準。
B13 之前有部分 manifest 冇逐次存入 `evidence/builds/`；嗰啲 build 以 git commit + `PROD-smoke-*.json` 入面嘅 build_id 追溯。
