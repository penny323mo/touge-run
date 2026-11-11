# T5 iPhone 真機回報（第一次）— 2026-11-11

來源：Penny 親手測試並提供截圖（同目錄 3 張 PNG）。Agent 冇操作裝置。
URL：https://touge-run-five.vercel.app/ · Build：`0.1.0-m0+b50c4969`（截圖底部可見 `b50c4969`）
裝置：iPhone（**型號 / iOS 版本未提供**），Safari，5G 網絡。

| 項目 | 結果 | 證據 |
|---|---|---|
| 載入到選單，冇黑畫面 | PASS | `iphone-20261111-menu.png` |
| 載入時間 | **FAIL：約 1 分鐘以上**（目標 ≤ 20 s；當時傳輸量約 44 MB，5G） | Penny 口述；`iphone-20261111-loading.png` |
| 選單顯示（橫向） | PASS（版面完整，掣可見） | `iphone-20261111-menu.png` |
| 入到賽道並行車 | PASS：MOUNTAIN PASS，121 km/h | `iphone-20261111-driving-trk01.png` |
| FPS | 畫面顯示 `FPS 60.0  p95 18.06 ms`（單一時刻讀數，唔係 120 s 量度） | 同上 |
| 觸控 | 顯示 `1 finger(s) GAS`（單指）。**多指同時輸入未有證據** | 同上 |
| Penny 嘅意見 | 「視角架車太遠」「車輪轉動時變型」「載入 1 分鐘多」 | 對話 |

未測：多指組合、切 App 返回、橫直切換、復位、其餘三條賽道、120 s 性能。
