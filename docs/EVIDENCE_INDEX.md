# EVIDENCE INDEX

| 證據 | 路徑 | 對應 |
|---|---|---|
| Toolchain | `../_toolchain/godot-4.7.2/`（SHA512-SUMS.txt 驗證 OK；`4.7.2.stable.official.ed1daf0bf`；Team ID 6K46PWY5DM） | B00 |
| T0–T2 日誌 + JSON | `evidence/tests/<stamp>/`（最新 `B01b-final-20261111T012729Z`） | T0–T2 |
| Build manifest（commit afd9913） | `evidence/builds/BUILD_MANIFEST-afd9913.json` · build SHA256 `9dd3317db7c0bdb13bbce8e0544126b56d14cdd9e3a41966a6b58825acd68b41` | AC-013 |
| CDP 多點觸控結果 | `evidence/web/B01-desktop-chromium-cdp-touch.json` | AC-002（T4） |
| 桌面 120 s 性能（舊測試場） | `evidence/web/B01-desktop-chromium-perf-120s.json` | AC-017（桌面部分） |
| TRK-01 截圖 | `evidence/web/B01b-trk01-*.png`、`B01b-844x390-*.png` | AC-016（過渡） |
| 舊方塊場景截圖（已被取代） | `evidence/web/B01-*.png` | 歷史 |
| 物理架構實驗 | `evidence/b02/phy001_compare.json`（v2）、`..._v1_flawed.json`（作廢留檔） | ADR-PHY-001 |

Build 位置：`build/web/`（gitignore；用 `tools/build_web.sh release` 由 commit 重建）。
注意：`evidence/tests/` 入面 boot 行顯示嘅 build_id 係當時 `build_info.gen.json` 嘅值，測試實際跑嘅 commit 以同目錄 `commit.txt` + `worktree_dirty.txt` 為準。
