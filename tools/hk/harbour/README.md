# 尖沙咀建築離線編譯器

由港府公開幾何重建 TRK-16 九龍一側嘅建築同樹木。賽線、地面、海面、橋、隧道、車道設施、遊戲著色器及空間分區由其他工序處理。範圍同輸出約定見 [SPEC.md](SPEC.md)，路段同參考資料見[車手視線路書](../../../docs/specs/hong-kong/HARBOUR_FIELD.md)。

## 資料來源與用途

原始空間資料及知識產權 © 香港特別行政區政府、地政總署、路政署、運輸署及有關機構，經 [CSDI Portal](https://portal.csdi.gov.hk/csdi-webpage/doc/TNC) 及 [DATA.GOV.HK](https://data.gov.hk/en/terms-and-conditions) 提供。模型選擇、修整、材質同位置估算由本項目獨立處理，並非官方製作。另行分發時請保留出處及條款連結。

- [iB1000](https://portal.csdi.gov.hk/csdi-webpage/dataset/landsd_rcd_1637223748322_25497) 提供樓宇、平台、外伸簷篷、海岸線、入口同部分樹木位置。[地政總署無紋理三維地圖](https://data.gov.hk/en-data/dataset/hk-landsd-openmap-3d-visualisation-map-non-textured-models)提供裸幾何。跨資料集嘅樓宇配對按平面同標高推斷，並無官方 ID 對照。
- [運輸署路網](https://portal.csdi.gov.hk/csdi-webpage/dataset/td_rcd_1638949160594_2844)作里程基準。[路政署路面](https://portal.csdi.gov.hk/csdi-webpage/dataset/hyd_rcd_1632210918434_60749)、[行人網](https://portal.csdi.gov.hk/csdi-webpage/dataset/landsd_rcd_1637222018065_52265)同五座過路橋模型用作樹木避讓。
- 建築參考包括[海旁 K11 及瑰麗酒店](https://www.kpf.com/project/rosewood-hong-kong)、[彌敦道 20 號裙樓及酒店外牆](https://www.saint-gobain.hk/en/case-study/sheraton-hotel-hong-kong)、[喜來登門廊及大堂](https://www.marriott.com/en-us/hotels/hkgsi-sheraton-hong-kong-hotel-and-towers/photos/)、[帝國中心](https://www.tsimshatsuicentre.com.hk/en/about-us/empire-centre/)、[理大紅磚柱廊](https://www.polyu.edu.hk/publications/excelximpact/issue/202212/feature-story/embarking-on-a-new-journey-as-the-main-entrance-is-unveiled)、[美麗都大廈裁縫店](https://www.discoverhongkong.com/eng/neighbourhoods/yau-tsim-mong/tsim-sha-tsui-s-must-visit-malls.html)、[重慶大廈地舖](https://www.discoverhongkong.com/eng/place-to-go/travel.guide-chungking-mansions.html)、[金馬倫道街舖](https://centralionrock.com/hong-kong-tst-park-hotel/)、[太空館入口](https://www.gohk.gov.hk/en/spots/spot_detail.php?spot=Hong+Kong+Space+Museum)、[太空館曲頂分縫](https://www.discoverhongkong.com/eng/place-to-go/travel.guide-hong-kong-space-museum.html)及[藝術館外牆](https://hk.art.museum/documents/About-Us/HKMoA_Booklet_2023_ENG.pdf#page=9)。
- 店名、所有字形筆劃、櫥窗內容、招牌、站口外觀及樓宇表面均為獨立繪製或程式建模。雙語路牌標示附近街名，安裝位置、入口闊度、櫥窗組合、樹列及燈光屬場景設計。無嵌入街景相片、廣告、商標貼圖或其他遊戲素材。

## 輸入及重建

由 repo 根目錄執行。需要本項目尖沙咀 250 米走廊工作包，包含同一批次嘅 `survey/` 同 `nt/`。原始下載及大型暫存獨立存放。只有 repo 內嘅路線 CSV 未足夠重算建築。

| 位置 | 所需內容 |
| --- | --- |
| `survey/` | `buildings.geojson`、`canopies.geojson`、`points.geojson`、`pavement_hyd.geojson`、`pedestrian_lines.geojson`、`shore.geojson`，EPSG:2326 |
| `survey/` | `model_index.csv`、`named_buildings.csv`、`nt_sources.csv`、`nt_geometry.csv`、`footbridges.csv`、`engineering_meshes.csv` |
| `survey/engineering/` | 五份過路橋 NPZ，按 `footbridges.csv` 嘅模型 ID 命名，內含 `enu` 及 `indices` |
| `nt/` | 八幅來源嘅 ZIP 中央目錄 `*.central`、結尾 `*.eocd` 及按 `nt_geometry.csv` 列出嘅 `*.slice` |
| 遊戲車線 | `trk16.csv` 需要 `s,x,y,z,w`，`w` 係車線中心至內欄嘅半闊。原始 TD 里程 `s` 與比賽里程 `d` 分開 |

準備 Python 3.11 同獨立依賴目錄。先按 repo 磁碟規則設定外置暫存及快取，再將 `HK_PYTHON` 指向 Python 執行檔，`HK_DEPS` 指向依賴目錄，`HK_STUDY` 指向工作包根目錄，`HK_ROAD` 指向車線檔，`HK_OUT` 指向工作包以外嘅專用輸出目錄。以下依賴版本配合 GEOS 3.14.1 驗證過。

```sh
uv pip install --python "$HK_PYTHON" --target "$HK_DEPS" \
  'numpy==2.4.6' 'shapely==2.2.0' 'fast-simplification==0.2.0'
export PYTHONPATH="$HK_DEPS"
"$HK_PYTHON" -B tools/hk/harbour/test_architecture.py -v
"$HK_PYTHON" -B tools/hk/harbour/compile.py \
  --study "$HK_STUDY" --road "$HK_ROAD" --out "$HK_OUT"
"$HK_PYTHON" -B tools/hk/harbour/compile.py \
  --study "$HK_STUDY" --road "$HK_ROAD" --out "$HK_OUT" --verify-only
```

編譯期間全程離線。每次先喺輸出目錄內嘅臨時子目錄完成檢查，成功後逐檔取代同名輸出。由 `architecture.json` 對照路線、各輸入檔、輸出摘要及模型配對表。要預覽原始斷面，可改用工作包 `survey/guide.csv` 加另一個輸出目錄，記錄會標為 `guide`。正式檢查用 `trk16.csv`，舊資料或其他車線嘅摘要會遭拒絕。

## 模型層同驗證

- `survey.py` 離線讀取官方 glTF 嘅位置、層級矩陣及三角索引，核對目錄、分段 SHA-256 及成員 CRC。先以雙精度套用香港 1980 方格網原點，再轉成遊戲座標。全程使用公尺，X 向東、Y 向上、Z 向南。
- `district.py` 按 iB1000 輪廓及樓層標高處理裙樓、塔樓、內院同車道退縮。將已配對模型向上嘅屋頂面投影到平面，切出機房、升降機頂層同退台輪廓。合併實測簷篷邊線後才估算厚度及高度。
- `landmarks.py` 保留十二組實際建築外殼，簡化時鎖定開口邊界。逐個相連平面判斷材質，避免同一窗格被對角線分色。太空館曲頂嘅角度加權法線同接縫由 `planetarium.py` 處理。依實測蛋形外殼求出 874 段斜向分縫，保留原來嘅入口高牆，加上連接大堂、雙語館名、紅階同低座。分縫間距及入口飾面參照相片估算。商場名鑄隨 `district.npz` 輸出，其餘十一組隨 `landmarks.npz` 輸出。
- `street.py`、`shopfronts.py` 根據可見度、街角方位及剩餘路闊分配細節。凹入式櫥窗有後牆、側牆、地台、天花、展示物及斜門框。彌敦道同金馬倫道有垂直招牌、橫牌、簷篷、窗台及分體冷氣機。酒店另有高門廊、金屬簷底同櫃台。彌敦道 20 號嘅高門廊同梳士巴利道路面陳列窗分開建模。理大教學樓有 55 段深色橫窗帶，校門設後退式樓梯同紅色桁架。金馬倫道 43 格按樓宇安排嘅店舖包括布行、茶室、藥房及金行。
- `mesh.py` 產生 `p,n,uv,c` 四組 float32 及順時針 int32 三角索引 `i`。硬邊、材質變更、UV 接縫使用獨立頂點。RGB 係 sRGB，第四通道係 0–12 整數材質代碼。窗格重複單位係 15 × 12 米。
- `trees.py` 以固定種子放置樹冠，檢查路面、海岸、簷篷、建築實體同天橋。輸出 `trees.csv` 嘅 `x,y,z,height,width,turn,r,g,b`，`width` 係直徑，`turn` 用弧度。
- `verify.py` 重開輸出，核對索引、退化面、單位法線、繞序、顏色同材質。將完整三角面投影，包括垂直面投成嘅線段，同閉合路線每一段比較。兩端取較大半闊，額外至少保留 0.75 m。連車頂以上嘅建築投影都納入測試。另計樓底接地、平台承托、樹冠距離同每 250 米最近樓宇距離。

### 2026-12-31 遊戲車線驗證記錄

本批車線 SHA-256 為 `3632ea79e75b1731ce8411fb46a1294891fb82e3abaa726f71a2176e24a0325d`。使用 Python 3.11.15，同批資料兩次獨立編譯，兩份 NPZ、樹木 CSV、`architecture_sources.csv` 同 `architecture.json` 逐位元組相同。`--verify-only` 重讀一致。

| 項目 | 結果 |
| --- | --- |
| 樓宇輪廓 | 962 筆中保留 894 個組件。33 筆欠可用高度，35 個細小附屬構築物省略，5 處因比賽路幅作局部退縮 |
| 建築接地 | 628 個地面組件、262 個平台承托組件通過。四個特殊上層模型嘅支承投影覆蓋率最低 91.91% |
| 官方模型 | 讀取 296 個候選，203 個實際採用。十二個外殼，另由 191 個模型取得 240 級屋頂輪廓 |
| 幾何對照 | 工作包獨立讀取器比對 203 個來源共 564,008 個原始面，索引完全相同，局部座標最大差值 0 m |
| 路旁細節 | 120 段凹入舖面、387 格店舖、7 個酒店門廊、11 個商場入口、14 個轉角側面、8 塊雙語路牌 |
| `district.npz` | 179,885 面，364,663 頂點，最窄離欄 0.88783 m |
| `landmarks.npz` | 76,066 面，179,350 頂點，離欄至少 6 m |
| 樹木 | 230 棵，11 個實測位置、137 棵設計樹列、82 棵設計樹叢。樹冠離欄至少 1.66126 m，離建築及天橋投影至少 0.26995 m |
| 分段覆蓋 | 原始約 2.73 km 沿線 11 段都有資料，全部採樣點距最近樓宇輪廓最多 34.508 m |

兩張網格合共 255,951 面。分別用 zlib 壓縮原始 NPZ 合共約 5.545 MB，最終遊戲封包大小由整合工序另行量度。

十二組建築按八個方位比較簡化前後嘅正面輪廓。以 128 × 128 像素中心取樣，最大缺失 0.1173%，最大新增 0.0626%。呢項檢查只量度外輪廓差異，無法證明所有細縫都密合。樓底檢查核對每個組件接地或承托，唔代替實機行車對光影、遮擋、相機同路面接縫嘅驗收。
