# TRK-17 荃錦公路場景

[製作規格](SPEC.md) · [地形、橋樑及地標研究](../../../docs/specs/hong-kong/TWISK_FIELD.md)

呢套離線工具由已下載嘅地形、地圖、站點同主場景道路生成四層幾何、兩層植被位置及一份量測報告。只讀原始資料。重建期間唔需要網絡、Godot 或玩家存檔。

## 輸入同重算

用 Python 3.11.15、NumPy 2.4.6、Shapely 2.2.0、GEOS 3.14.1 測試。固定隨機種子。相同輸入及依賴版本重跑兩次，七份檔案逐 byte 一致。GEOS 或浮點運算庫版本改變時，三角網排序、網格拓撲同雜湊可能有變。

喺 repo 根目錄執行。環境變數 `B` 指向包含以下三項嘅現有外置工作批次，`HP` 指向已備妥依賴嘅 Python。重算會建立獨立輸出資料夾，唔覆寫正用緊嘅場景。

- `twisk-study/` 包括十九幅 CEDD 壓縮包、`ib1000/` 嘅十九幅 GML 壓縮包，同 `survey/` 嘅 `SHA256SUMS`、`dtm_sources.csv`、`buildings.csv`、`landmarks.csv`、`nearby.csv`、`kmb51.json`、`sight.csv`。來源表同採樣方法見該批次嘅 `survey/README.md`。
- `hk-compare/dtm.zip` 內有 `Whole_HK_DTM_5m.asc`，SHA-256 為 `785718f462ae6de3c9e1fed2bf9fe5affe1c1d739c0a969fd62cf3680b4b33ab`。
- `hk-build/road/trk17.csv` 係實際場景道路，欄位包括 `s,x,y,z,w,h,d`。本輪 SHA-256 為 `b796559b654d8413b2c522acf9ffa28913a359db9bb7dbfb72da70783d3b5160`。以運輸署原平面里程 `s` 定位，範圍 0–11,436.279 m。遊戲里程 `d` 約 11,384 m。兩者唔可以互換。

```zsh
(
  /sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
  export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
  export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv
  export HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
  mkdir -p "$TMPDIR" || exit 1
  set -eu
  : "${B:?Set B to the external survey batch}" "${HP:?Set HP to the Python executable}"
  python3 -c "import shutil; u=shutil.disk_usage('/'); print(round(u.used/u.total*100, 1), '%')"
  out=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/twisk-check.XXXXXXXX)
  export TMPDIR="$out"
  road="$B/hk-build/road/trk17.csv"
  study="$B/twisk-study"
  "$HP" -B tools/hk/twisk/test_geometry.py -v
  "$HP" -B tools/hk/twisk/test_forest_edge.py -v
  "$HP" -B tools/hk/twisk/compile_scene.py --study "$study" \
    --wide "$B/hk-compare/dtm.zip" --road "$road" --out "$out"
  "$HP" -B tools/hk/twisk/verify.py --study "$study" --road "$road" --out "$out"
  "$HP" -B tools/hk/twisk/test_towers.py --survey "$study" "$road" "$out" -v
  "$HP" -B tools/hk/twisk/test_terraces.py --survey "$study" "$road" "$out" -v
  printf 'Verified files in %s\n' "$out"
)
```

## 輸出同範圍

世界座標以米計。香港 1980 方格 EPSG:2326 轉成 `X = E − 830452.067`、`Z = 826301.741 − N`，`Y` 為 mPD。正向由荃灣往石崗，正橫距向右。NPZ 內 `p`、`n`、`uv`、`c` 均為 float32，`i` 為 int32 三角形索引。由正面望為順時針。RGB 係 sRGB 色調，第四個分量為整數材質代碼。接縫或硬邊處可有共位頂點。

|檔案|本輪數目|內容|
|---|---:|---|
|terrain.npz|176,832 面|較近公路嘅地形、站灣、支路、河岸及切坡|
|hills.npz|35,815 面|同一幅三角網約 195 m 以外嘅山脊、溪谷同水面|
|district.npz|46,576 面|349 個近景建築 ID 同 696 個較遠 ID，村屋、棚、窗框、冷氣機、簷篷及屋苑|
|landmarks.npz|80,483 面|四座亭、27 個站位、11 座站棚、兩組行山徑梯級、路口、隔音屏、村閘、護土牆同邊坡植物|
|trees.csv|9,783 棵|其中 6,506 棵離路邊 15 m 內，冠徑中位 7.64 m|
|understory.csv|13,919 叢|其中 10,934 叢離路邊 8 m 內，中位高 1.81 m，使用低冠灌叢模型|
|twisk.json|一份|來源指紋、版本、測站、各分項面數、路面淨空、視線、校驗結果及輸出 SHA-256|

四層共 **339,706 面**。樹、灌叢由主場景按 CSV 實例化，面數另計。兩份 CSV 欄位同為 `x,y,z,height,width,turn,r,g,b`，位置係落根點，`width` 係總冠徑，`turn` 以弧度計。樹冠可以喺夠高嘅上坡伸向路肩。低幹同樹冠按 `foliage.gd` 嘅闊葉樹比例分開驗算，低幹半徑以冠徑嘅 13.5% 包圍，下方 15% 樹高以上用 61.5% 冠徑。灌木全高用 61% 冠徑。轉換模型或增加風擺幅度後要重驗。

## 荃灣至川龍嘅建築

[地點、相片同驗收角度](../../../docs/specs/hong-kong/TWISK_ARCHITECTURE.md)。12 幢高樓同 28 間村屋按 iB1000 ID 建模。高樓測試重讀 district，檢查特定材質所有頂點嘅位置，另外核對牆身接縫、實際屋頂投影同臨路淨空。村屋測試用實際地形同車道路廊重建每一間屋，核對退台、高差、簷口同遮擋。室內、裝修同個別窗戶嘅開關屬藝術估算。

- 材質 22–27 用於南豐中心、政府合署兩種立面及三組住宅，28–32 用於村屋。低層窗戶嘅 UV 係每格 0–1，高樓以各樓座平台作垂直原點，每單位一米。材質 6 同 8 保留一般樓房，亦按所屬平台高度分層。
- `frontage.rgba` 嘅四個通道為牆、玻璃、框同透光係數，512 × 256，共八格。與 768 × 288 嘅近、中、遠三層反射場 `skyline.rgba` 一起當線性數據烘焙。跑完下節嘅指令後，兩張圖同區內幾何都必須可由資源檔讀返。
- 南豐中心反射以同一批模型嘅實際三角面遮擋，分三層近似視差。只取距參考點 64 m 外嘅地形同建築，唔會映出自己。每層儲存山坡、建築、霧同覆蓋率，空位由遊戲即時天空補返。層界有重疊。視差以每層固定距離估算，未包括車輛、樹木、活動燈光及逐窗內景。原始圖 864 KiB，編譯後由 Godot 逐個位元組回讀。
- 喺乾淨外置工作樹按主專案流程匯出 Web 後執行 `python3 -B tools/hk/twisk/check_pack.py build/web`。只檢查同一次匯出嘅基礎包同其版本目錄。荃錦公路所有資源須逐個位元組對應、只出現一次，並且只屬於 `course_trk17.pck`。唔掃描為舊分頁保留嘅歷史版本。

## 擋牆同近路植被

`landmarks.npz` 嘅材質 **17** 專用於 26 段擋牆嘅正面同壓頂，共 487 塊、1,948 面。每段 U 由零開始，沿壓頂累計真實距離，V 由牆腳沿斜面向上再延伸至壓頂背緣，單位均為米。石紋可跨段內每塊接縫延續。牆端、後方泥邊、排水明槽、鑄鐵蓋及植物另用啞色或金屬。檢查程式比對所有指定面嘅平面投影，並驗證共位頂點嘅 UV 連續。

路肩有 94 組小葉垂藤同苔斑、515 簇細草。喺近路斜坡上，有 1,781 棵樹朝低側加咗逐點貼地嘅樹根，樹幹底使用褐色收窄面，延伸入山坡。座標仍以 CSV 嘅地面接觸點為準，無整體下移植樹位置。

## 幾何檢查

- 喺同一個平面三角網按每點最近道路段整坡。十九幅 0.5 m DTM 接入全港 5 m DTM，圖幅外緣以 24 m 過渡。公路近處加密，髮夾彎兩臂唔會各自拉出一幅穿過另一邊嘅山坡。用匯出嘅頂點重建覆蓋網，檢查缺口、重疊、法線、材質、索引同共邊，最近外邊界距道路 6,463 m。
- 將 11,384 個路面三角形逐一同地形裁切。兩個平面喺每個交集多邊形內嘅高度差為仿射函數，逐個交點驗算足以涵蓋內部。全路面差 0.24151–0.34204 m。每邊多計 0.75 m 後，302,907 個交點嘅差為 0.20908–0.35070 m。建築及地標所有三角形嘅平面投影均在該範圍外，包括投影縮成線嘅直牆。
- 五處過水位置附近引入 17 段圖上河岸，牆腳、排水坑、橋台同站灣邊沿逐段按地形交點落地。26 段擋牆配合共 1,278 m 排水槽。由匯出模型另核 1,461 條牆腳、前緣及背緣，避免直牆喺兩端之間懸空。
- 喬木同灌木根部最大高度誤差小於 0.00002 m。359 個樹冠嘅加闊投影接近擴展路面，下緣對所有涉及道路三角形嘅保守垂直淨空至少 5.587 m。13 組地形視線取三個橫距、三種高度，117 個正負判定同參考剖面相符。呢項量度只比較地面遮擋。樹葉、欄杆、燈柱、車身同鏡頭要喺主場景另測。
- 十二個幾何測試涵蓋岩坡平台、草岩共邊、對面坡地不變、道路內部隆起、兩個支點之間嘅牆腳、垂直面越界、樹根及低樹冠、相鄰急彎臂、順時針與材質接縫、擋牆專用材質、建築材質適用範圍同斜坡樹根入土。完整資料檢查另由 `verify.py` 讀回匯出檔執行。

## 資料來源同設計判斷

© 香港特別行政區政府。運輸署[道路網](https://portal.csdi.gov.hk/csdi-webpage/dataset/td_rcd_1638949160594_2844)、土木工程拓展署 [2020 LiDAR 地形](https://portal.csdi.gov.hk/csdi-webpage/dataset/cedd_rcd_1629267205233_87895)、地政總署 [iB1000](https://portal.csdi.gov.hk/csdi-webpage/dataset/landsd_rcd_1637223748322_25497) 經 [CSDI](https://portal.csdi.gov.hk/csdi-webpage/doc/TNC) 提供。遠景用[地政總署全港 5 m 數碼地形模型](https://www.landsd.gov.hk/en/spatial-data/open-data/kf_dtm.html)。站區同次序參考[九巴 51 線開放資料](https://data.etabus.gov.hk/v1/transport/kmb/route-stop/51/outbound/1)。此批九巴記錄為循環線，兩程均標成 outbound，按轉折站前後嘅站序分左右。

地形像元大小唔代表高程精度。橋分層、路肩、支路口同泊位配合遊戲路面調整，五處橋位處理橋邊同澗谷，未重建可通行嘅橋底。近景有 204 個建築 ID 同時有基座及屋頂標高，其餘按地形同類型估算。五個圖斑為保障賽道淨空而裁短。站柱、站棚、切坡範圍、排水、植物、店面、亭頂、匾額同簷飾細節屬美術重建。大帽山道、元朗界牌、英雄亭同 51 線站牌由自繪幾何筆畫製作。無貼入照片、遊戲截圖、第三方遊戲模型、字型或商標。呢份資料只用於封路遊戲場景，唔作導航、工程量度或道路安全依據。

## R40 林緣及 R41 建築建置

見[林緣、日照同石坡規格](../../../docs/specs/hong-kong/TWISK_VERGES.md)。原始登記同道路測站嘅座標系相同。[離線管線](../data/README.md)固定篩選 3,481 棵，當中 1,035 個位置可用，731 棵保留原尺寸。另有 977 棵依同區登記縮放。沿 7SW-C/C362 切坡嘅平台移走下段石面 16 叢灌木，並喺平台上安放 35 叢。其餘路段喺原本高程網選址，以免局部加密改變其他地點嘅隨機次序。所有根部再落到最終三角面。植被分佈包含藝術估算。

由上段 Python 建置完成嘅資料夾繼續。需要獨立工作樹、Godot 4.7.2、C++17、外置暫存環境同專用空白測試帳戶目錄。`stone` 指向以下三個本地 CC0 原檔嘅目錄，`out` 指向上段輸出。下載網址前綴為 [Poly Haven 1k](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rock_face_04/)。

|檔名|SHA-256|
|---|---|
|rock_face_04_diff_1k.jpg|`c6be671d52946f04a270ba721b0dc5b00a3cd0ad88bd812c205fadcf642b1a75`|
|rock_face_04_nor_gl_1k.jpg|`11bff093f11f837fdb7667a40098d7b9ace0413cd480114c1063c5c48cb6fd47`|
|rock_face_04_arm_1k.jpg|`2e1d9e433ced812c6a8331a0b1a26ff0d05edd96d492337759911a9d2a0f7338`|
|匯出 trk17_granite.res|`7ccdfe65e14c4c2b01cefcd34d04e7babdfedd7a6b937b46f292c8aa83fcf424`|

```zsh
(
  /sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
  export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
  export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv
  export HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
  mkdir -p "$TMPDIR" || exit 1
  set -eu
  : "${out:?external survey output}" "${stone:?source maps folder}" "${HP:?python with numpy and shapely}"
  test -f "$out/twisk.json"
  export TMPDIR="$out" HOME="$out/home" CFFIXED_USER_HOME="$out/home" CLANG_MODULE_CACHE_PATH="$out/cache"
  mkdir -p "$HOME"
  "$HP" -B tools/hk/cells.py "$out" "$out" terrain hills landmarks district
  clang++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror tools/hk/twisk/frontage.cpp -o "$out/frontage"
  "$out/frontage" "$out/frontage.rgba"
  "$HP" -B tools/hk/twisk/skyline.py "$out" "$out/skyline.rgba"
  "$HP" -B tools/hk/twisk/test_frontage.py --fields "$out/frontage.rgba" "$out/skyline.rgba" -v
  tools/godot.sh --headless --editor --import --path .
  tools/godot.sh --headless --path . --script tools/hk/bake.gd -- trk17 "$out" terrain hills landmarks district woods understory
  clang++ -O3 -std=c++17 -ffp-contract=off tools/hk/twisk/canopy.cpp -o "$out/canopy"
  "$out/canopy" "$out/canopy.rgb"
  tools/godot.sh --headless --path . --script tools/hk/twisk/relief.gd -- "$stone" "$out/canopy.rgb"
  tools/godot.sh --headless --path . --script tools/hk/twisk/frontage.gd -- "$out/frontage.rgba" "$out/skyline.rgba"
  tools/godot.sh --headless --path . --script tools/hk/twisk/test_resources.gd
  bash tools/sunlight/build.sh --hong-kong --write
  bash tools/sunlight/build.sh --hong-kong --check
)
```

`test_resources.gd` 會由儲存後嘅兩個網格逐面核對枝幹、風擺同圖集範圍，再檢查頂部遮光圖有冇漏樹。樹影按清晨、正午、黃昏分開建置，灌叢唔參與離線公路日照圖。天光遮蔽同車漆倒影共用同一張米制樹冠圖。雨夜燈光取自已避開路牌嘅實際燈頭，冷色天光、暖色路燈同車燈方向分開控制。
