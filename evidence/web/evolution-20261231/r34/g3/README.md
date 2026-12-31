# 日本橋至江戶橋 · G3 實跑鏡位

[實景來源及驗收方法](../../../../../docs/specs/shuto/EDOBASHI.md) · [第一輪實拍與當時問題](../g1/README.md) · [相機及檔案指紋](samples.json)

**9,020 米，晴天**　同一輛紅 GT 在同一條主線。右邊低牆上方露出野村舊館，遠處有分層的日本橋ダイヤ大樓。門架只標示本線，不引導玩家轉入封閉出口。

![R33](../before/TRK-18-day-clear-fwd-9020.png)
![G3](TRK-18-day-clear-fwd-9020.png)

**9,180 米，雨夜**　第一輪中大樓中央亮、兩側像整塊黑色膠板。現在按房間分組，低座拱窗和窗台有實際厚度，路面和車身保持相同曝光。

![R33](../before/TRK-18-night-rain-fwd-9180.png)
![G3](TRK-18-night-rain-fwd-9180.png)

| 路段 | 改前 | G3 |
|---|---|---|
| 8,960 米，舊匯入口與圍網 | [原圖](../before/TRK-18-day-clear-fwd-8960.png) | [原圖](TRK-18-day-clear-fwd-8960.png) |
| 9,050 米，白色門架及本線指示 | [原圖](../before/TRK-18-day-clear-fwd-9050.png) | [原圖](TRK-18-day-clear-fwd-9050.png) |

## 驗收紀錄

| 項目 | 結果 |
|---|---|
| ROUND · CURRENT PHASE | R34.3 · VERIFY / REVIEW。階段驗收限定在原生遊戲、生成器及固定視角。 |
| CURRENT COMMIT / VERSION | 基準 5f1cae89。候選 G3 在相同遊戲副本換入東京數據，副本仍有基準的程式標記。[19 個工具或資料檔和 15 個模型](inputs.json)的摘要用以區分兩次。 |
| OBJECTIVE | 從駕駛位辨認日本銀行、常盤橋、野村舊館、日本橋及沿岸新舊樓宇。 |
| ACTUAL IMPROVEMENTS | 兩段右側隔音板改為開放金屬護欄，保留下方防撞牆。依據量得的地塊及分層生成低座、屋頂、窗拱及街道側面，增加橋名和道路元標、前方本線確認牌。立面細節有推定，沒有移植遊戲素材。 |
| BEFORE / AFTER EVIDENCE | 47 個 1584 × 732 原生視角，4× MSAA，紅 GT、車身和鏡頭變換、天氣、時段和方向相同。上方四對原圖均可查核。[比對程式](../recipe/paired.py)。 |
| TEST RESULTS | [乾淨重建](offline.log)的十層場景、四組反光和太陽資料一致。[建築](architecture.json)保留 4,905 個標識、428,032 個三角面，上限 440,000。[道路](clearance.json)有 13,848 個護欄斷面。[路牌](audit.json)原有雙向 24 牌未刪，兩個方向的最小淨高均為 5.46 米。 |
| TEST RESULTS · 駕駛 | [308 項單元驗證](unit.log)和[晴天及雨夜正逆向 GT 全圈](drives.log)均通過。四圈有效，零接觸、零重置。兩個晴天圈與[東京初版](../../r32/test/g4-runs.log)同為 374.633、374.649 秒。這是固定物理步進的模擬成績。 |
| PERFORMANCE COMPARISON | 模型合計增加 502,661 bytes，變更車道及高程為零。尚未量度 G3 發布包全圈幀距。 |
| QUALITY SCORE CHANGES | 主觀評分 UNVERIFIED。實體 iPhone 及玩家觀感未驗收。 |
| REGRESSIONS | G2 側牌伸入車道淨空，已移至外側。G2c 漏重建一格遠景遮光，已重烘三層建築和反光。獨立覆核指橙色斜撐過似工地，G3 已清除。 |
| REVIEW | 獨立 Sol reviewer 只讀檢查源碼、模型、離線報告和 47 對原圖。結論為 Approved with minor notes。新增確認牌正向在 35、60、90 米兩個高度均通過，120 米為 0/2。反向多至 120 米均通過。[位置](placements.json)。 |
| REMAINING ISSUES · NEXT PRIORITY | 以乾淨發布包再拍攝，檢視移動中的畫面、瀏覽器全圈和內容包相容性，保留前輪逆向異常作比較。 |
| VERDICT | PARTIAL PASS |
