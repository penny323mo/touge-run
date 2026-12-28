# 東望洋特別賽資料烘焙

Godot Web 版本使用已經生成嘅資源。平日匯出毋須 GTAmo、Python GIS 套件、地圖服務或連線取圖。以下只適用於重新製作資源。

## 輸入

- [路線快照及重建步驟](../../evidence/web/evolution-20261227/sight/guia/README.md)內 380 行 OSM 節點，含閉合點。使用 2026-12-26 Geofabrik 澳門 PBF。另按 OSM 面物件讀取水塘、炮台、醫院及山體範圍。程式會校驗快照雜湊。
- GTAmo 公開地圖資料 macao.json.gz，來源快照時間 2026-12-25 21:21:35 UTC。地標來自同一項目五個自製模型，用 Three.js 計出世界座標，匯出頂點、顏色、法線及索引。只讀取原項目。在有權使用該項目原始碼嘅環境重建。
- [Copernicus GLO-30 N22 E113](https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N22_00_E113_00_DEM/Copernicus_DSM_COG_10_N22_00_E113_00_DEM.tif) 只用於山體及周邊地勢。地表資料包括樹頂與屋頂，經過濾及道路切坡。道路縱坡由控制點插值，未有逐點實測。
- 工具版本見 [requirements.txt](requirements.txt)。Node 需支援直接讀取 GTAmo TypeScript 模組。Godot 使用 repo 固定工具鏈。

## 重建次序

依照 repo 的磁碟指示掛載 Ext、配置暫存路徑。由 repo 根目錄設定 GTA 指向有依賴嘅 GTAmo 專案，P 指向資料處理環境嘅 Python。GUIA_SCRATCH 指向本批次外置工作區，放入原有快照 macau.pbf 及 guia.tif。腳本會更新工作樹中澳門資源，先保留舊版本。

~~~zsh
root="$PWD"
export PYTHONPYCACHEPREFIX="$GUIA_SCRATCH/bytecode"
"$P" tools/guia/compile.py evidence/web/evolution-20261227/sight/guia/osm "$GTA/public/macao.json.gz" "$GUIA_SCRATCH"
(cd "$GTA" && node "$root/tools/guia/landmarks.mjs" "$GUIA_SCRATCH/landmarks.json")
./tools/godot.sh --headless --path . --import
./tools/godot.sh --headless --path . --script tools/guia/bake.gd
~~~

如果賽道形狀、寬度或路面高度變更，要在獨立測試副本及一次性 HOME 重新製作正反向參考車。原有 bake_ghosts.gd 會清除測試存檔，切勿使用玩家帳戶嘅 user://。獨立副本準備好並核對隔離之後，分別傳入 GHOST_TRACK=TRK-15 及 GHOST_DIR=fwd 或 rev。tests/integration/run_guia.gd 同樣需要隔離，指定環境變數 GUIA_TEST_PROFILE=isolated 及 --headless --fixed-fps 60。

## 資料界線

路網、地段、地點及周邊向量資料 © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)，以 [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) 提供。可重用資料庫隨版本發放至 /guia.json。遊戲用嘅縮減版只含路線。美術、程式、存檔同下列地表圖層分開處理。

Surrounding terrain produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. [Licence](https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf)

參考片、街道相、賽事相、贊助標誌及商用遊戲素材均未放入遊戲。地圖、路寬、坡度、彎位及計時不可用作導航或賽事測量。

## 只更新澳門街區及樹木

保留上一版 woods.res 作為輸入備份。喺有 Godot 匯入快取嘅隔離工作副本執行以下指令。參數 --district-only 會重建 trk15_district.res，同時按原有樹木位置移除擋住入口同路側平台嘅樹，再寫回 trk15_woods.res。要恢復已刪樹木須由原版樹木資源或完整 GIS 輸入重建。字型只喺烘焙時計算字面三角形。

```zsh
export GUIA_FONT="$PWD/../_toolchain/assets_src/fonts/NotoSansTC-wght.ttf"
./tools/godot.sh --headless --path . --script tools/guia/bake.gd -- --district-only
```

[R18 對位來源、實際畫面及限制](../../evidence/web/evolution-20261227/macau/r18/README.md)
