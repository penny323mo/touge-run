# R26 · GitHub Pages 公開站覆測

2026-12-30 15:31:01 UTC [發布成功](https://github.com/penny323mo/touge-run/actions/runs/52780982747)。[當刻分支](remote-refs.txt) main 2fb9c1e、gh-pages 6c3317b。[遊戲](manifest.json) edebe181，14:46:24 UTC 的乾淨版本。文檔提交不會改動遊戲版本號。網站會隨後續推出的版本更新。

| 覆測 | 結果 |
|---|---|
| [逐一取回公開網址](http.json) | 444 項內容雜湊符合，含版本清單、校驗表及日夜影片，不含 GitHub 內部的 .nojekyll |
| [主頁進入](home/launcher.json) · [開車](home/moving-phone.png) | WebKit 27.2 手機模擬，由主頁進入澳門，改輔助線，開至 42.48 km/h，重開後保留設定，回到倒數。無程式錯誤 |
| [晴天](day/direct-lap.json) · [晴夜](night/direct-lap.json) | 由起點正常倒數，GT 鍵盤加速至 67.40、67.87 km/h，觸控暫停。有效計時，非練習 |
| [倒影對照 WebKit](gallery/webkit.json) · [Chromium](gallery/chromium.json) | 各驗 12 個畫面，調分界至 80%，試播放和定位，無錯誤 |
| [保留的街景影片 WebKit](streets/webkit.json) · [Chromium](streets/chromium.json) | 各抽查 7 對畫面、5 個定位和結尾播放 |

正式站只驗起步、操作、相片和影片，沒有用公開網址測試完整圈。完整圈及主機壓力測試使用同遊戲版本的[本機發布包](../README.md)。沒有實體 iPhone 的觸控、散熱或人手評級。
