# R25　公開站覆測

2026-12-30 14:30:49 UTC [GitHub Pages 發布成功](https://github.com/penny323mo/touge-run/actions/runs/52770162301)。[發布時版本](remote-refs.txt)為 main a4ef6ae1、網站 4aa87ce3。[遊戲匯出](manifest.json)為 741c3ed8。網站其後可更新，網址參數只作識別，未鎖定舊版。

| 檢查 | 實際結果 |
|---|---|
| [所有公開檔案](http.json) | 427 個 HTTP 回應的內容摘要與本機發布目錄相符。包含清單與校驗表，排除 GitHub 內部的 .nojekyll |
| [由首頁進入](home/launcher.json) | WebKit 27.2 手機模擬。進入澳門、改輔助線、行車至 49.21 km/h，重開仍保留設定。無程式錯誤 |
| [晴天起步](day/direct-lap.json) · [夜間起步](night/direct-lap.json) | 紅色 GT 由起點倒數，鍵盤加速至 67.87 和 67.40 km/h，觸控暫停時維持有效計時，非練習 |
| [星際](starPodMoon.json) · [入口](portico.json) · [司警日](police1204.json) · [司警夜](policeBlue.json) | 實際公開版載入指定靜止位置，版本一致，沒有網頁錯誤 |
| R25 光照頁 [WebKit](light/webkit.json) · [Chromium](light/chromium.json) | 八組實拍 × 兩個語言；觸控移至 80% 並可操作前後景及原圖連結 |
| R24 街景頁 [WebKit](streets/webkit.json) · [Chromium](streets/chromium.json) | 七組實拍、五次跳播，兩者都播至片尾 |

發佈驗證 **PASS**。公開站的起步測試與[本機完整圈](../README.md)使用不同流程。沒有實體 iPhone 或人工地標辨識數據。
