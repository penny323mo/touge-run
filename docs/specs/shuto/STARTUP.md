# 進入東京的等待時間

三個東京 G2 基準場次先以網頁原有的起步標記量度。晴天正向開頁至行車 21.7 秒，夜雨 32.3 秒。兩次從引擎就緒到掛載賽道包都超過 8 秒。之後建立場景約半秒。夜雨第一次預熱另外花了 19.6 秒。測試採用本機 HTTP，不能把整段延時歸因於網絡。

## 先驗證分包讀取

單執行緒網頁版逐幀等候 HTTPRequest。[Godot 的預設緩衝](https://docs.godotengine.org/en/stable/classes/class_httprequest.html#class-httprequest-property-download-chunk-size)是 65,536 bytes。對照 [4.7 的瀏覽器讀取端](https://github.com/godotengine/godot/blob/4.7-stable/platform/web/http_client_web.cpp) 和 [Fetch 接口](https://github.com/godotengine/godot/blob/4.7-stable/platform/web/js/libs/library_godot_fetch.js)，當瀏覽器已收到大段資源，讀取端仍可能跨多幀才消化完。小塊送達時，單純加大緩衝未必有效。

1. 在相同 G4 畫面、內容包及瀏覽器下，對照現有版及每次最多 512 KiB 的候選版。用實際開頁至正常行車的時間標記，分開列出引擎、分包、場景、預熱和倒數。記錄錯誤、所需檔案、下載量和時間，檢查是否把等待移到另一個步驟。
2. 以本機 WebKit 連續新頁對比，要求正常掛載，分包中位數至少縮短 25%。若讀取次數仍受小塊到達限制，另評估有限緩衝。保留原本逐包掛載、上限、檔頭、長度核對、舊版暫存及完整重試路徑。驗證壓縮和未壓縮、錯誤回應、重試及取消。
3. 預熱時間另立項。記錄各輪真實數字。禁止藉停用光照、降低解像度、跳過場景或把首次編譯推到行車期間來達標。正式候選版仍須跑完整三圈並核對頁面升級。
