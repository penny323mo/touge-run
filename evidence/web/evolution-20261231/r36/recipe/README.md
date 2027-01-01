# R36 數據重算與重拍

先依 repo 的磁碟規則掛載外置卷、設定環境。在專案根目錄用 Python 3.9 或以上重算。這些指令不需重新開遊戲。

```sh
D=evidence/web/evolution-20261231/r36
python3 -B "$D/recipe/check_laps.py" "$D/road"
python3 -B "$D/recipe/check_entry.py" "$D/entry"
python3 -B "$D/recipe/check_clearance.py" "$D/clearance" "$TMPDIR/clearance-recheck.json"
cmp "$D/clearance/summary.json" "$TMPDIR/clearance-recheck.json"
```

## 兩個本機版本

A 是 `6c88e360`，B 是 `3ae301ad`。各自用乾淨遊戲原始碼、原有匯入資產、相同 Godot 與網頁範本，編譯資料在 [toolchain](../test/toolchain.txt)、[版本雜湊](../road/builds.json)。包裝工具和展示圖採用 `10d174f2`，以 R35 已發布目錄和 B 遊戲匯出做輸入。`tools/package_update.py <A站> <B匯出> <全新目錄> --add-concept` 重建網頁。封裝檢查驗證來源及成品內容，不保證不同時間重做含有建置時間的 Godot 匯出會產生相同檔名。

## 原生版

Godot 4.7.2、GL Compatibility、Dummy 音效、固定 60 Hz、視窗 1584 × 732。每一個程序在獨立的全新資料夾設定 `HOME`、`CFFIXED_USER_HOME` 及 `TMPDIR`，並傳入 `GARAGE_TEST_PROFILE=isolated`。用絕對路徑傳入 `--path` 及這裡的 `--script`，不要以日常存檔執行。每一版用相同的測試指令碼。

|工具|輸出及輸入|
|---|---|
|`garage.gd`|`CONCEPT_STILLS` 指向空資料夾，攝影棚和戶外同樣機位。`check.py showroom` 接兩版輸出資料夾。|
|`rolling.gd`|`GT_FRAMES` 為每次獨立的空資料夾，依次放進 `before`、`after` 的 `macau`、`city`、`shuto`。在 Godot 的 `--` 後分別傳 `TRK-15 day clear 0 6.8 120 2`、`TRK-16 dusk clear 2 2.9 120 2`、`TRK-18 night rain 3 1.9 120 2`。|
|`check.py motion`|傳入兩版的行駛資料夾，重算完整逐幀資料和原圖雜湊。`paired.sh <兩版的上層目錄> <新影片路徑>` 重查並用 ffmpeg 並列。|
|`webviews.py`|從專案根目錄傳入展廳及行駛的上層資料夾和全新輸出路徑。需要 Pillow。用原始像素核對選圖，再輸出 WebP。|
|`ground.gd`、`check_suspension.gd`|無畫面模式。前者掃描視覺行程，後者呼叫現有車庫動態測試。|
|`support.gd`|`GT_PROOF` 為新 JSON 路徑。`--` 後輸入 `TRK-15 fwd` 或 `TRK-15 rev`，另跑 16、17、18 正向。在全程每六個物理時刻檢查網格低點。|

完整重拍需要另存全部 PNG。庫內保留選圖、逐幀資料、對照影片與離地記錄，沒有保存所有中間 PNG。影片和地址選圖的用途是比較外觀，同一台機的完整即時圈才用作比較效能。

## 網頁版

用兩個獨立的回環地址提供 A、B 兩個完整靜態站，設定 Playwright、Node、clang++ 及瀏覽器可執行檔。每次換全新外置的暫存和瀏覽器 profile，不與其他測量並行。

- 完整圈沿用 [R35 啟動器](../../r35/recipe/web_lap.sh) 和 [計算方式](../../r35/recipe/pace.py)。設定 `REPLAY_CAR=gt`。`LAP_DEVICE=webkit` 時傳入網址、空輸出資料夾和 `macau`。`LAP_DEVICE=chromium` 時換用 `guiaWet`。次序為 WebKit A1 B1、Chromium B1 A1、WebKit B2 A2、Chromium A2 B2。第二次雨夜有明顯長幀，待主機壓力回落後以同一腳本追加 Chromium B3 A3，保留首兩輪。每次留原始時間、完成畫面、主機每秒負載及摘要。`check_laps.py` 會重新讀取數據核對摘要。
- 第一次入展廳跑 `bash "$D/recipe/entry-pair.sh" "$A" "$B" "$OUT"`。`menu-gt` 在選單選模式、等候後點開預設 GT 展廳。`direct-gt` 用 `?lang=zh&garage=gt` 由導航開始計時，沒有虛構一次點擊。每個瀏覽器及入口用 A1 B1 B2 A2 順序。另開 A1 B1 做畫面回讀。`check_entry.py` 分開兩類證據。
- `tests/web/concept.cjs` 和 `tests/web/concept_drive.cjs` 測相簿、展廳及駕駛連結。舊車庫的 COUPE 測試仍保留，與預設 GT 的測量分開。
