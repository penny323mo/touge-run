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

### 成和閣及總統酒店

[地圖、相片及推斷範圍](../../evidence/web/evolution-20261230/r27/REFERENCES.md)。使用原有的澳門 PBF 快照執行 `python3 tools/guia/frontages.py <PBF檔案>`。腳本會核對來源摘要。保留成和閣原始輪廓及 20 層資料，建模使用讓出行車空間後的輪廓。最高機房蓋已算在 62.7 米之內。不要將後移後的輪廓回填為實測位置。

用區域烘焙指令重製輪廓，其後重建門廊、街區光照、直射日照與倒影。對成品執行 `./tools/godot.sh --headless --path . --script tests/integration/check_guia_seng_vo.gd`，核對住宅窗帶、簷口淨空、天台、附近樹冠及交疊。總統酒店的金屬接縫以外牆邊緣定位，若更換網格，亦須重測車燈和板縫的對齊。

### 藝園、四金閣及總統酒店上座

[相片尺度、行車視角與限制](../../evidence/web/evolution-20261230/r28/SPEC.md)及[藝園和看台](../../evidence/web/evolution-20261230/r28/park/SPEC.md)。完整烘焙會在原始地標製成後配準總統酒店，亦可以在隔離副本中用下列兩步只改地標、街區和樹木。保留原有地標和樹木作回退用。第一步以裙樓網格作基準，無法識別原本的裙樓時應停止。第二步把園路按東西兩區切開，更新樹木時會先移除相同位置的舊樹。字型與區域烘焙共用。

```zsh
./tools/godot.sh --headless --path . --script tools/guia/bake.gd -- --presidente-only
./tools/godot.sh --headless --path . --script tools/guia/bake.gd -- --district-only
```

依次重建門廊和天橋照明、街區光照、直射日照、車身倒影。用成品重新執行下列檢查及原有賽道回歸測試。藝園的貼地檢查另覆蓋賽道外沿 0.85 米，能捉到低於車身檢查高度的路壆。

```zsh
for part in presidente kam arts hotel seng_vo frontage; do
  ./tools/godot.sh --headless --path . --script "tests/integration/check_guia_${part}.gd" || exit 1
done
```

### 街區光照同倒影

只更新已收錄嘅澳門幾何時，先執行上面嘅區域烘焙。樹木按路寬同坡度修整橫向枝葉，再次烘焙唔會重複收窄。以下指令要喺同一隔離工作副本、已掛載外置卷及設定外置暫存後執行。只需 C++17 編譯器、Python 3 同項目嘅 Godot。更改東望洋嘅地形、樹木、街區、地標、看台、太陽方向之後，重跑呢步。

```zsh
(
  set -eu
  : "${TMPDIR:?Set an external temporary directory first}"
  export GUIA_LIGHT_DIR="$(mktemp -d "$TMPDIR/guia-light.XXXXXXXX")"
  clang++ -std=c++17 -O3 -ffp-contract=off -Wall -Wextra -Wpedantic -Werror tools/guia/light_field.cpp -o "$GUIA_LIGHT_DIR/field"
  python3 tools/guia/check_light.py "$GUIA_LIGHT_DIR/field"
  ./tools/godot.sh --headless --path . --script tools/guia/light_field.gd
  (cd "$GUIA_LIGHT_DIR" && ./field)
  ./tools/godot.sh --headless --path . --script tools/guia/light_field.gd -- --pack
  rm "$GUIA_LIGHT_DIR"/{field,geometry.bin,roofs.rgba,pavement.rgba}
  rmdir "$GUIA_LIGHT_DIR"
)
```

`trk15_light.res` 儲存兩份 1536 × 896 RGBA 圖，每格 1.5 米。第一份記樓頂高度、立面顏色索引、地面高度同樹冠覆蓋。第二份記遮蔽同日間、日落、日出三個方向嘅影界高度。以同一個世界座標取樣，正跑同逆跑共用。兩圖解碼後合計 10.5 MiB。開燈時會按該方向燈柱另外計算一張 768 × 448 R8 圖。坡道上下層重疊、玻璃後面嘅室內、細過一格嘅物件只屬近似。瀝青陰影繼續用原有道路圖，車窗及雨地以高度圖估算反射，未做完整場景光線追蹤。

### 地形及護網

由 R22 起，完整地形烘焙會先喺整個網格生成法線，再將原來三角形按中心位置分成 504 米見方嘅區域。輸出仍為 trk15_terrain.res，類型改為 MeshLibrary。每個區域共用地面材質，按相機視野裁剪。圖中嘅頂點位置使用世界座標，唔可以另加區域偏移或者逐區重新計算法線。光照工具把全體區域讀成同一層地面。驗證時將 REFERENCE_TERRAIN 設為 R21 原始 ArrayMesh 嘅外置絕對路徑，於隔離副本執行以下檢查。

~~~zsh
qa="$PWD/evidence/web/evolution-20261230/r22/recipe"
./tools/godot.sh --headless --path . --script "$qa/check_ground.gd"
./tools/godot.sh --headless --path . --script "$qa/boards.gd"
~~~

彎頂護網用正向路線放置，倒轉行車保持相同位置。兩段路臂相接嘅 4,568 至 4,620 米保留原本缺口。鋼柱獨立於碰撞面，每兩個樣本一支。距離牌同箭嘴安裝高度以牌底計算，並以該側護欄嘅道路高程為基準。全新重建時要同步發布主程式同版本化嘅賽道內容包。

### 入口、車道與天橋底

完成街區模型後，以區內實際三角面重建次要 UV 及光照圖。每個平面按自己方向尋找天空、日照同簷底光源。影子遮擋來自同區幾何，東望洋逆向共用。天空遮擋佔第一通道。日間用餘下三個通道記錄正午、黃昏及清晨，夜間用獨立雙通道圖記錄天空同燈具。兩圖都係 1536 × 1536，遊戲按時段載入其中一幅。一般燈盤、光束較集中的射燈與招牌分開標記。只有真正朝下的燈面會投光，最遠 12 米。

以下程序重建地圖資源。要純粹核對現有匯出結果，可省略第一條執行 arcades.gd 的指令，只保留帶有 --check 的那條。完成後再重建區域光照和道路投影。

```zsh
(
  set -eu
  : "${TMPDIR:?Set an external temporary directory first}"
  export GUIA_LIGHT_DIR="$(mktemp -d "$TMPDIR/guia-porch.XXXXXXXX")"
  clang++ -std=c++17 -O3 -ffp-contract=off -Wall -Wextra -Wpedantic -Werror tools/guia/arcades.cpp -o "$GUIA_LIGHT_DIR/arcades"
  ./tools/godot.sh --headless --path . --script tools/guia/arcades.gd
  ./tools/godot.sh --headless --path . --script tools/guia/arcades.gd -- --check
  rm "$GUIA_LIGHT_DIR"/{arcades,plates.bin,panels.bin}
  rmdir "$GUIA_LIGHT_DIR"
)
```

核對時須得到 0 個 UV 有變的分區以及兩幅圖逐像素相同。原始資料檔不可當作遊戲資源發佈。入口通道另外執行 tests/integration/check_guia_frontage.gd 驗證，護欄和車身的日照開關見 tests/integration/run_guia.gd。

## 澳門的車身環境反射

必須先製作完整賽道的 district、landmarks、terrain、woods。重建地標、山地、比賽設施、道路、樹林或材質後，也應重新檢查沿途玻璃及車漆會看見甚麼。使用與專案相符的 Godot 版本，所有輸出均在外置工作區。

~~~zsh
export GUIA_REFLECTION_DIR="$(mktemp -d "$GUIA_SCRATCH/reflection.XXXXXXXX")"
clang++ -O3 -std=c++17 -ffp-contract=off -Wall -Wextra -Wpedantic -Werror tools/guia/reflections.cpp -o "$GUIA_REFLECTION_DIR/reflections"
"$GUIA_REFLECTION_DIR/reflections" --test
./tools/godot.sh --headless --path . --script tools/guia/reflections.gd
./tools/godot.sh --headless --path . --script tools/guia/reflections.gd -- --check
~~~

最後一步重新計算整條物理賽道，不得修改遊戲資源。日照、亮燈的清晨及黃昏、夜間各有一份按同一順序排列的資料，必須逐一相符。影像的左上角是第一個探針，橫軸為世界 X+Z，縱軸為 X−Z。RGB 已乘上可見面積，A 表示非天空部分。賽道包只包含壓縮的正式資源。world.bin、方向取樣和診斷表屬離線產物，核對後按外置暫存規則清理。

上半球取樣並不包含其他車輛、觀眾動畫、透明圍網或車身自身。在近距離物件上使用近似視差和樹冠輪廓。玻璃及車漆依照即時觀察方向讀取世界座標，因此反向比賽不需要另一份資源。舊內容包缺少反射圖層時保留既有屋頂輪廓。

## 起跑區及水塘彎

[起跑區資料及驗收](../../docs/specs/guia/guide.md)收錄建築、里程及視角選擇。六段看台同會動的觀眾共用 `game/scripts/core/guia_seating.gd` 裡的里程、級距及排數。`grid_inventory.gd` 要求街區庫有 41 件起跑區模型。路面投影及體積光源採用同一批真實的三角面，無須另列看台和車房外框。澳門輸入用 GL03，香港保留 HL02 格式，兩者都以 `check_light.py` 的已知幾何驗證。

在同一個隔離副本重建時，先執行區域烘焙 `--district-only`，再執行騎樓烘焙 `arcades.gd`、光場烘焙 `light_field.gd`、環境反射 `reflections.gd` 及 `bash tools/sunlight/build.sh --guia --write`。騎樓烘焙會將第二組貼圖座標寫入街區模型，必須在此之後才作最終幾何檢查。在外置的全新輸出目錄執行以下步驟。

~~~zsh
qa="$PWD/evidence/web/evolution-20261231/r37/recipe"
./tools/godot.sh --headless --path . --script "$qa/check_grid.gd" -- "$GUIA_SCRATCH/final-grid"
shasum -a 256 game/assets/models/trk15_district.res
~~~

核對 `grid.json` 狀態、區域與調查檔雜湊，並執行實際場景的車燈分層和觀眾座位檢查。幾何檢查不包含比賽中獨立繪製的起跑燈架及觀眾，也不代表實體裝置的畫面或效能驗收。
