# R27 · GitHub Pages 公開站覆測

2026-12-30 16:28:59 UTC [部署完成](https://github.com/penny323mo/touge-run/actions/runs/52791430573)。[當刻分支](remote-refs.txt) main 208db16、gh-pages 0f51dce。[遊戲](manifest.json) e2cf9685，15:49:19 UTC 的乾淨版本。[影片、海報及原圖](proof.json)另從 main 的固定版本取回驗證。主頁會跟隨新版本更新。

| 覆測 | 結果 |
|---|---|
| [逐一取回公開網址](http.json) | 446 項內容雜湊符合，包括版本清單、校驗表及日夜影片，不含 .nojekyll |
| [主頁入場](home/launcher.json) · [起步](home/moving-phone.png) | WebKit 27.2 手機模擬。主頁選澳門、關閉輔助線、開至 43 km/h，重開回到倒數並保留設定。無程式錯誤 |
| [晴天](day/direct-lap.json) · [晴夜](night/direct-lap.json) | 正常倒數，紅色 GT 鍵盤加速至 67.87、67.87 km/h，觸控暫停。有效計時 |
| [倒影對照 WebKit](gallery/webkit.json) · [Chromium](gallery/chromium.json) | 各驗 12 個畫面，調分界至 80%，試播放及定位，無錯誤 |
| [保留的街景影片 WebKit](streets/webkit.json) · [Chromium](streets/chromium.json) | 各驗 7 對畫面、5 個定位，播至結尾 |

公開站測到入場、操控、重開、相片及影片，完整圈用[同一版本的本機發布包](../README.md)。實體 iPhone 及人手驗收未測。
