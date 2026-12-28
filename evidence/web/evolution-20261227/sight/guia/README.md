# 東望洋賽道 · 一比一重現資料核查

2026-12-27　Touge Run　｜　[互動地圖](map.html)　[全圈圖](overview.png)　[髮夾彎](melco.png)　[核對結果](validation.txt)　[索取測量資料清單](SURVEY.md)

**結論**　有足夠公開資料重建米制平面草模、做沿途建築量體同彎位辨認。暫時未有足夠證據聲稱已重建賽日 1:1。建議目標鎖定 **2026 第 73 屆澳門 GT 盃**，其他年份同電單車計時資料分開記錄。全份研究離線可用，未放入遊戲或正式站。

## 先用邊份

| 檔案 | 用途及限制 |
|---|---|
| [保留彎位的米制 CSV](osm/knots_max2m.csv) | 首選。3,251 行，含首尾閉合點，保留每個原始折點，間距 ≤2 米且不等距。Godot 要按 s_raw_m 找位置，唔可以用索引乘 2。 |
| [原始節點](osm/vertices.csv) · [GeoJSON](osm/candidate.geojson) · [GPX](osm/candidate.gpx) | 同一條順時針候選線，379 個不同節點。GPX 無高度、時間或實車 GPS。 |
| [固定兩米](osm/samples_2m.csv) | 3,051 行，最後一段 1.71 米。把點重新連成直線會切彎，相對原折線平面最大偏差約 0.36 米。只作比對。 |
| [維修通道](osm/pit.geojson) · [原關係各段](osm/relation_8877949_v54.geojson) | 分開保存 5 段 pit 同 73 段來源。每段附次序、方向、用途及 node IDs，可以追查選線。 |
| [建築輪廓](osm/buildings_120m.geojson) · [街道環境](osm/streets_120m.geojson) | 距主線最近點 ≤120 米的完整地物，部分延伸到範圍外。375 個建築或構件，296 個有 height，53 個有樓層，兩者可重疊。只取有效封閉 way，無組合多邊形補洞。唔係逐幢實測。 |
| [彎位定位](osm/landmarks.csv) · [原始量度](osm/metrics.json) | 地圖上供辨認嘅附近 OSM 節點，並非賽事測量彎心。地圖可放大、拖移、點選，或用拉桿沿線讀座標。 |
| [官方控制值](official/controls.csv) · [2025 五段計時](official/2025_moto_timing.csv) | 手動核讀數值，保留組別及年份。原始文件見下面。無把官方圖形矢量化後混入 OSM。 |
| [申請覆蓋範圍](osm/coverage_request_120m.geojson) | 主線及維修通道向外 120 米的多邊形，供確認所需圖幅。無假設已買到官方資料。 |

## 三項影響駕駛的差異

1. **路線長度**　[2026 GT 世界盃排位賽最終成績 Doc 67](https://cdn.macau.grandprix.gov.mo/uploads/attachment/2026-11/21a882d1f26c34f9f525e9ae43009ca7.pdf#page=1) 列 6.12 km，[2025 官方計時圖第 12 頁](https://www.macau.grandprix.gov.mo/uploads/attachment/2025-11/392c8d606c0f8ccd061e6beca474a063.pdf#page=12) 列 6,120 米。同期[第 73 屆場刊第 13 頁](https://www.macau.grandprix.gov.mo/uploads/media/official_programme/73mgp_programme.pdf#page=13)則列 6.2 km、最窄 7 米、最闊 14 米。以賽事計時長度為對照。候選線依 WGS84 橢球合計 6,099.710 米，差 −20.290 米（−0.332%）。無統一放大，因為路口、雙線分隔、折線切角、實際護欄及里程定義都要逐段查。總差唔代表各點誤差只有 0.332%。
2. **計時原點**　里程零點係漁翁彎後節點 5732202943。2025 計時圖標 Pit In 5,825、Pit Out 308、兩者跨線 603、經 pit 一圈 6,132 米。把 OSM 維修道首尾投影到主線，各離主線約 7 米。由入口推算 A 為 494.437 ＋ 295 ＝ 789.437 米，由出口推算 B 為 1,126.625 − 308 ＝ 818.625 米。兩者差 29.188 米。路網端點未必係計時感應線，兩個推算點無構成誤差上下限，亦未取中點當真值。OSM pit 長 660.78 米，端點定義不同，不能直接代入 603 米。
3. **路寬與高程**　43 個主線 way 全部無 width 標籤。[FIA 的賽道資料](https://www.fia.com/news/macau-grand-prix-fast-facts)記錄髮夾彎最窄 7 米、全程高差 30 米。無法由總高差反推每個坡頂、路拱及外傾角。所有逐點高度、左右寬及橫坡保持空白。[2019 FIA 車手指引第 14、18 頁](https://www.fia.com/sites/default/files/binder_-_f3_document_log_macau_2019.pdf#page=14)記錄漁翁彎護欄後移兩米、葡京逃生路加闊、其他多處改線，並有 pit、燈號及安全車位置。當年漁翁彎叫 T20，2025 計時圖標 T22，不能用彎號跨年硬配。

### 如何接線及量距

由 [Geofabrik 澳門](https://download.geofabrik.de/asia/china/macau.html) 取得 [2026-12-26 快照](https://download.geofabrik.de/asia/china/macau/macau-261226.osm.pbf)（輪替檔案可能下架，見 [最新檔](https://download.geofabrik.de/asia/china/macau-latest.osm.pbf)）。核對 [OSM 關係 8877949](https://www.openstreetmap.org/relation/8877949) v54。直接加總全部 73 段係 8,750.599 米，因為有兩側車道、維修道及非單圈支線。按原次序由 0 開始編號，取 34–46、72 倒序至 53、0–9。第 53 段只取最初三點，於節點 6061022902 轉去 178446356，保留Dona Maria 路段。各段按接點轉向，無強行補線。10–33 平行路、47 延線只留作參考。52–48 另組維修道。屬研究選線，友誼大馬路只取一邊，現場比賽可能跨過平日道路分隔。

GeoJSON 用 WGS84 經度、緯度。米制以 113.56°E、22.20°N 作方位等距投影中心，Godot X 向東、Z 向南，Y 未知。里程為原始折線逐段橢球距離，無地形高度修正。[核對](validation.txt)包括重組路線、交叉檢查 GPX 及 CSV、閉合、自交、彎位保留、建築相交及里程。重投影毫米級差距只量度輸出捨入，唔係現場精度。

## 建築、道路及地形的優先數據

| 資料及入口 | 可以用嚟做乜 | 限制 |
|---|---|---|
| 澳門特別行政區政府土地工務局 [數碼地圖目錄](https://geomatics.dsscu.gov.mo/zh-hant/geographical_typeMap.html) · [申請及價目](https://www.gov.mo/zh-hant/services/ps-2237/ps-2237a/) · [1:1000 圖幅](https://geomatics.dsscu.gov.mo/images/map/type/mtc-grid1000.jpg) | 優先用覆蓋多邊形問所需圖幅。A、B 類有千分之一 CAD，**C 類**先有千分之一 SHP。申請頁列部分圖幅 MOP 180，各類整碟 MOP 3,800。 | 圖幅供應格式、更新日、實際總額同重用權要另行核實。未購買。 |
| [CAD 圖層表](https://geomatics.dsscu.gov.mo/images/map/type/nivel_c.pdf) · [DWG 樣本](https://geomatics.dsscu.gov.mo/images/map/type/sample.dwg) · [DGN 樣本](https://geomatics.dsscu.gov.mo/images/map/type/sample.dgn) | LV05 行車道、07 行人道、08–10 橋隧、12 樓界、23–28 斜坡牆／護土牆／圍欄、33–38 等高線、39 高程點。 | 優先確認高程點係路面、橋面定地面，以及標高儲存方式。路拱需要左右多點。 |
| [SHP 圖層表](https://geomatics.dsscu.gov.mo/images/map/type/shp_Info_c_1000.pdf) · [公開樣本](https://geomatics.dsscu.gov.mo/images/map/type/shp_sample_1000.zip) | Centerline、Rua、Monte.ELEVATION、Ponte、Predio、Tower、Lote、Verde、Lake 分層使用。查過樣本，有漁翁街，2016 年檔案含 167 條 Centerline、231 個 Rua、468 個 Predio 記錄。 | 樣本只覆蓋局部。樓宇及塔樓表無通用樓高欄。Rua 係市政道路邊界，賽時牆須另量。 |
| [座標及高程測量](https://www.gov.mo/zh-hant/services/ps-2239/) · [MoSRef](https://mosref.dsscu.gov.mo/) · [測繪常見問題](https://geomatics.dsscu.gov.mo/zh-hant/question_and_answer.html) | 查控制點、GNSS 基站、澳門方格網及平均海平面高程，統一 WGS84 與本地成果。 | 先確認轉換參數同高程基準。GNSS 橢球高不可直接當路面海拔。 |
| [澳門三維地圖](https://map3d.gis.gov.mo/) · [政府介紹](https://www.gov.mo/zh-hant/news/334236/) · [航空攝影](https://www.gov.mo/zh-hant/services/ps-2236/) | 比對建築量體、天際線、山坡、樹木、行車天橋同地標視線。歷史航空相只用於歷史版本。 | 可以瀏覽同可下載再發布係兩件事。無擷取第三方網格或貼圖。 |
| [2026 基建顧問招標文件](https://www.icm.gov.mo/C/announcement2/ViewFile/1220#page=26) | 追查金屬欄、看台、重鋪、輪胎牆、TecPro 同圍網四組工程。索取 2026 實際竣工圖及臨時布置圖。 | 招標文件交代工種，唔足以定出每段牆。 |
| [GlobalBuildingAtlas](https://github.com/zhu-xlab/GlobalBuildingAtlas) · [Copernicus DEM](https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM) | 遠景量體、地形大勢的備用參考。 | GBA 高度及 LoD1 有非商用條款，無混入本包。GLO-30 為 30 米地表格網，會受樓頂及樹冠影響，唔適合還原 7 米道路。 |

### 影像、駕駛及計時交叉核對

- [2026 場刊地圖](https://www.macau.grandprix.gov.mo/uploads/media/official_programme/73mgp_programme.pdf#page=13)同[官方雜誌](https://www.macau.grandprix.gov.mo/uploads/media/official_magazine/73mgp_magazine.pdf#page=12)供核對看台、pit、彎名及辨認地標。[FIA 車手介紹](https://www.fia.com/news/macau-grand-prix-circuit-focus)及[彎位說明](https://api.fia.com/news/macau-grand-prix-top-three)可用作高速段、盲彎、髮夾彎的駕駛體驗驗收。
- [FIA 360° 車載](https://www.youtube.com/watch?v=kFvPpoiLzig) · [911 GT3 R 車載](https://www.youtube.com/watch?v=aNO8JQrM8ys) · [2025 GT 排位轉播](https://www.youtube.com/watch?v=h7fbNcxnc1A) · [排位賽轉播](https://www.youtube.com/watch?v=FbzvBMDVZgw)。供日後比對路旁樓層、路面接縫、反光、護欄、燈柱同剎車標記。今次只定位片源，無逐幀標定或轉載影片。
- [FIA GT 指南](https://api.fia.com/sites/default/files/fia_gt_world_cup_spotter_guide.pdf#page=1)列葡京及髮夾彎嘅示例速度和檔位。2026 GT 排位賽頭車最快一圈 2:15.665，只可用作相似 GT 車設定參考。唔應藉強制煞車或修改賽道去湊圈速。[VBOX 更新紀錄](https://vboxmotorsport.co.uk/en/component/content/article/336-track-map-database-updates-since-2018)有 Macau 賽道計時線調整線索，未取得已授權當屆坐標。
- [2025 五段表](official/2025_moto_timing.csv)累積 1,600、2,716、3,726、4,671、6,120 米。只係該張計時圖的 23 個編號彎，唔代表所有年份及車種劃法一致。

### 重現及授權

[程式](recipe/build.py)鎖定原始 PBF 的 SHA-256。用 Python 3.9、[套件版本](recipe/requirements.txt)及同一份 PBF。從資料包目錄執行以下命令，將 PBF 路徑換成已保存的外置碟檔案。若只檢驗本包，只需最後一行。來源更版時先重新檢查關係成員次序。

~~~sh
python3 recipe/build.py /path/to/macau-261226.osm.pbf osm
python3 recipe/map.py .
python3 recipe/verify.py .
~~~

地圖及 osm/ 衍生數據 © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)，依 [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) 提供。若公開使用要保留署名並核對衍生資料庫提供義務。政府地圖及圖層資料來源為澳門特別行政區政府土地工務局。按[官方說明](https://geomatics.dsscu.gov.mo/zh-hant/question_and_answer.html)，涉及複製及公開發布要先向局方確認所需許可。未將政府底圖、賽事商標、影片、遊戲素材或售賣資料放入包內。
