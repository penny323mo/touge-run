# C1 東京近景地形與橋構

依[水平路線](../../../docs/specs/shuto/ALIGNMENT.md)與[行車面縱斷圖](../../../docs/specs/shuto/ELEVATION.md)嘅樁號、淨空及層次生成。遊戲坐標 X 朝東、Z 朝南、Y 為 T.P. 米。主線橋底按行車面低 1 米接駁。呢一層負責地面、護城河、河岸、橋墩、其他道路、跨線橋及樹木。主線車面、隧道頂、明塹內牆、護欄、指示牌及燈具由主線模型提供。

## 重建範圍

* 地形取路軸兩側約 310 米。3 米格網預留至約 340 米。地面、道路及堤岸共用 34 米分格，再按路邊、水際線、公園及明塹切面。按水體分別設定水位，處理古川、日本橋川、皇居各段護城河及濱離宮。32 片水域合計約 57.4 公頃。沿公園、河岸、大道及路側設 3,911 個樹位，避開主線、建築輪廓及橋面。水位、行道樹及配色為景觀估算。
* GSI 路網移除外環後有 106 段支線，選用 [79 段匝道與支線](branches.csv)，另建 8 段內環、16 座跨河橋、14 座一般跨線橋、2 座步道及 4 段高架鐵路。涵蓋浜崎橋、芝公園、一ノ橋、谷町、三宅坂、竹橋、神田橋、日本橋、江戶橋、銀座、汐留。另設 618 個普通橋墩，當中 178 個承托主線，另有 51 個門架或懸臂框。
* 支線表嘅高度點依平面線長等分。P 代表使用 PLATEAU 橋面作引導，46 段共 6,693 個候選樣本，5,531 個與導引高差少於 0.81 米，向該觀測值移近 62%。S 代表依主線縱斷面及上層觀測引導三宅坂交會。D 為其餘 32 段嘅設計標高。按合流、分岔位置修正側移及坡度，無把支線當作可駛路線。鐵路從 GSI 軌道群擬合位置，按[東京單軌電車](https://www.tokyo-monorail.co.jp/csr/pdf/safety2021.pdf#page=29)及[百合海鷗線](https://www.yurikamome.co.jp/feature/comfortable/system.html)嘅結構分開建模。梁、欄杆、橋墩、鋼架及跨街高度均經遊戲化取捨。

## 近場第二輪

首輪遊戲畫面喺 835 米嘅塔腳漏出矮樓，1,620 米嘅上層鋼梁暗成一片，6,390 米同 13,460 米嘅匝道欠路肩標線，10,420 米前方嘅街橋側面則露出天空。參照芝公園、弾正橋、采女橋同汐留沿途影像，補上樹冠、橋台及護欄反光件，按側路寬度分配實線、虛線同合流路肩。保留 24 萬三角面上限，護欄、橋底及河面共用一個東京專用材質。上層模型要通過原有淨空同加寬測試，亦要保留 981 個上蓋站點同全部地面射線覆蓋。

* 14 座跨線橋分別跟橋樑邊線同主線嘅交點建橋台及護欄，京橋另做外側翼牆。[采女橋](https://tokuhain.chuo-kanko.or.jp/detail.php?id=4371)參照[中央區嘅橋史](https://www.chuoku-machikadotenjikan.jp/feature/special10_ginza_kyobashi03.html)同現場照片建雙拱，樁號按路線交叉點配對。為咗車手鏡頭淨空，主跨採用較平嘅拱底。橋面車道數、支柱間距、拱形、反光件同樹木高度屬視覺近似。芝公園 812 至 909 米沿路肩、內環同地面街道外側加 23 棵樹，保留原有樹位。
* terrain.npz 要配搭 [c1_ground.gdshader](../../../game/assets/shaders/c1_ground.gdshader)，沿用 SurveyScenery.ground_material 嘅 20 個光照、天氣及貼圖參數。只喺東京嘅 terrain 材質選用佢，與 guia_light.gdshaderinc 同 horizon.gdshaderinc 放喺同一 game shader 目錄。5 號瀝青材質嘅地面街道 UV 為零，使用隨地形鋪設嘅獨立白線。其餘 117 段橋面 U 為局部樁號米數，V 為每條名義車道橫距 3.4 米，以 32 乘車道數為中線。路肩、分線及排水邊斜紋由 shader 描畫，順逆向共用。橋側同橋底按局部米制 UV 生成接縫、螺栓及鋼梁。水面用岸距及橋底陰影調低反光，取天空同對岸屋頂高度作近似倒影。

## 第三輪驗收

* 以 8,070 米日本橋川同 12,590 米汐留嘅右側空地為近場檢查點。由實際車手鏡頭投射到地形，逐點核對水際、街道、綠地同建築。橋下須有跟隨橋面嘅遮蔭、可辨識嘅岸線同街坊尺度，唔可以將河面當空地填平。地面細節不可用兩層重疊平面。
* 6,390 米千鳥ヶ淵兩岸要有高低層次，樹冠唔可以擋住主線、壓入橋面或遮去 835 米東京塔嘅主要輪廓。新增植栽須按已輸出地面落腳，避開水面、道路同建築物。植栽密度、地面鋪裝同欄杆細部均屬景觀近似。
* 保留 24 萬面上限、兩組全幅淨空、981 個上蓋站點、20,772 條地面射線同原有橋面標線 UV。離線檢查包括重建一致性同分區讀回。實際遊戲鏡頭、移動時閃爍、手機效能由整合測試另驗。

## 離線重建及檢查

按 repo 磁碟指示先確認外置卷、設定暫存目錄，將 WORK 指向本次外置批次嘅空目錄。HP 指向 Python 3.11.15。重建用 NumPy 2.4.6、SciPy 1.17.1、Shapely 2.2.0、pyproj 3.7.2。測試及來源重抽另用 Pillow 13.0.0、mapbox-vector-tile 2.3.0、requests 2.34.2、pmtiles 3.8.2。

~~~sh
: "${HP:?}" "${WORK:?}"
S=tools/shuto/structures
"$HP" -B tools/shuto/alignment/route.py "$WORK"
"$HP" -B tools/shuto/elevation/profile_c1.py "$WORK/centre.csv" "$WORK/profile.csv"
"$HP" -B "$S/test_structures.py"
"$HP" -B "$S/build.py" "$WORK/centre.csv" "$WORK/profile.csv" "$S/data" "$WORK/out"
"$HP" -B "$S/verify.py" "$WORK/centre.csv" "$WORK/profile.csv" "$WORK/out/terrain.npz" \
  --trees "$WORK/out/trees.csv" --report "$WORK/out/verify.json"
~~~

[五份精簡輸入](data/sha256.json)合共約 1.7 MiB。道路、地面及橋構輸出為 terrain.npz，按 p、n、uv、c、i 保存米制坐標、法線、UV、sRGB 及材質編號、順時針索引。trees.csv 記錄樹根、樹高、總冠幅、弧度及色調。report.json 記錄材質、橋面及水體清單、覆蓋與淨高區間。10 個回歸測試覆蓋斜面、三角面橫穿、直立面、獨立射線、坡度、法線、色碼、缺值、輸入版本、斜橋淨空同漸窄路段嘅標線 UV。

| 項目 | 本次讀回 |
|---|---|
| 全圈幾何 | 234,408 面、339,808 頂點，最長邊 63.022 米。三角面目標 14 至 24 萬。過濾 7 個過小碎面 |
| 全幅淨空 | 6,923 段分成連續斜棱柱，逐三角形做分離軸測試。每邊另加 0.75 米、向上 5.3 米、向下 0.1 米，零穿插。擴至每邊 1 米、上 5.5 米、下 0.5 米再測亦零穿插 |
| 上蓋與地面 | 中線逐站向上檢測，疊層 670/670、跨線橋 311/311，最小中心淨高 5.664 米。中線及兩側路邊 20,772 條下射線全部有承接面。樹冠距加寬 0.75 米後嘅走廊最少再餘 1.045 米 |
| 京橋、銀座、汐留 | 9,934 至 11,950 米嘅 13 座短橋中心淨高 6.09 至 11.64 米。12,256 至 12,388 米嘅上層匝道及獨立步道為 7.53 至 13.46 米。所有支線及橋面最大坡度 9.3% |
| 分區與著色器 | 225 個 HKM1 分區讀回共 234,408 面，當中 7,696 面帶有橋面車道資料。Godot 4.7.2 獨立載入 shader 並核對 20 個參數 |
| 重建 | 以相同輸入重建兩次，地形、樹位及著色器逐位元相同。terrain.npz 嘅 SHA-256 為 `bfd7687151d67d15e2a67ad042f0f3e2191d7bdf605d33f92a047f167b2f3b92` |

上蓋與實測樁號並非逐點重合。report.json 嘅 checks.additional_cover 列出超出疊層、短橋標記嘅實際遮擋，包括飯倉封閉段上方嘅道路、洞口外伸梁、汐留步道及約 13,691 米嘅單軌橋。enclosed 段仍須主線隧道頂。第二輪嘅 12 個車手機位用離線幾何預覽，配合主線護欄、明塹、周邊建築同簡化樹冠核對遮擋。正式鏡頭、日夜同雨天材質、載入及手機效能由遊戲整合測試驗收。

## 資料出處與重抽

* [國土地理院最適化向量圖磚](https://github.com/gsi-cyberjapan/optimal_bvmap)及[使用規約](https://www.gsi.go.jp/kikakuchousei/kikakuchousei40182.html)。依[水平線來源清單](../alignment/data/sources.json)核對 47 幅圖磚，抽取 RdCL、RailTrCL、BldA。一般道路寬度取分類代表值。
* 東京都 3D 都市モデル（Project PLATEAU、2025 年度、千代田区・中央区・港区）を加工して作成。[資料目錄](https://api.plateauview.mlit.go.jp/datacatalog/plateau-datasets)、[授權說明](https://www.mlit.go.jp/plateau/faq/)及 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。21 個橋梁圖幅提供 107 座橋共 7,494 個上表面三角形供測高，另抽水體、土地利用各 4 幅。
* 東京都デジタルサービス局・東京都デジタルツイン実現プロジェクト区部点群データ、全国Q地図、国土地理院基盤地図情報を基に、[産総研地質調査総合センター シームレス標高タイル v2](https://tiles.gsj.jp/tiles/elev2/index.html#h_tokyo) を加工。東京都資料採 CC BY。81 幅東京標高有效，1 幅缺失。透明像素及缺幅依次用 10 幅 DEM5A、4 幅 DEM10B 補足，餘下區外缺值用鄰近樣本。按站位最近格網權重統計，86 站用了後備 DEM，無站缺值。厘米差分只用於壓縮，無改動主線標高。

需要覆核原始資料時才執行下列重抽，預留至少 2 GiB 外置空間。CACHE 可設為既有平面工具快取或新空目錄。只讀 PLATEAU 指定 ZIP 成員及 GSI 指定圖磚。來源版本同[記錄](sources.json)有分別時須先核對，程式不會改寫 repo 內嘅輸入。

~~~sh
: "${HP:?}" "${WORK:?}" "${S:?}" "${CACHE:?}"
"$HP" -B "$S/fetch_city.py" "$WORK/centre.csv" "$CACHE" "$WORK/raw"
"$HP" -B "$S/survey.py" "$WORK/centre.csv" "$WORK/profile.csv" "$WORK/raw" "$WORK/reduced"
"$HP" -B "$S/build.py" "$WORK/centre.csv" "$WORK/profile.csv" "$WORK/reduced" "$WORK/review"
~~~
