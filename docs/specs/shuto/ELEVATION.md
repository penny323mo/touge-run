# 首都高 C1 外回り · 行車面縱斷圖

配合[平面路線 v1](ALIGNMENT.md)，按順時針主線每約 2 米求行車面高程。起點浜崎橋 JCT 後嘅西行直路約為 T.P. +12.95 m，河面約為 −0.14 m。遊戲車道、路肩、護欄、鏡頭跟 `y_m`。河面、地面、上跨橋同內環各有獨立標高，唔可以直接代替車道。

## 交接及覆蓋

| 量度 | 結果 |
| --- | --- |
| 取樣 | 6,923 個獨立位置及重複起點，水平里程 13,846.59317 m，含高差嘅 3D 折線 13,850.65 m |
| 車道路面有航空雷射回波 | 5,049 點，佔 72.93%。當中 533 點採用被其他路層遮擋嘅較低一層 |
| 其他位置 | 136 點按國立劇場地段縱斷圖，314 點按歷史工程坡度推算，513 點接駁洞口，911 點以鄰近行車面延續 |
| 可信程度 | 高 4,516 點，中 1,070 點，低 1,337 點。低置信範圍約 19.31%，重建報告逐段列出 |
| 上下層 | 1,230 點有上層路面，最小層面高差 5.52 m。另有 177 點可估算實際橋底淨空，最小值約 5.13 m |
| 標高及坡度 | 選出嘅雷射路面由 −8.66 至 +26.91 m。平滑後全線由約 −9.44 至 +27.06 m，兩個極點都位於估算段。最大上坡 +5.99%，往寶町最大落斜 −7.35% |
| 接縫及平順度 | 頭尾位置、高度及坡度一致。每約 2 m 相鄰坡度最大變化 0.3693 個百分點 |

`profile.csv` 可離線由精簡表重建。首尾與 `centre.csv` 同序。原始東京平面坐標為 EPSG:6677。按東京灣平均海面 T.P. 表達標高，保留資料各自嘅測量年代，無將所有資料改算成單一新版大地基準。呢個係遊戲用縱斷面，未經全線工程測量或實機行車驗收。

| 欄位 | 意義 |
| --- | --- |
| `s_m, e, n, y_m` | 沿線水平米數、東、北、外環行車面標高。代入遊戲可用 X = e − e₀，Y = y_m，Z = n₀ − n |
| `grade` | dy/ds，比率。0.05 即上坡 5% |
| `kind` | deck 高架、surface 地面、cutting 明塹或下穿、tunnel 連續覆蓋。描述行車視野，與養護設施分界有別 |
| `cover` | 空白代表無上蓋證據。stacked 為長段重疊行車面，overpass 為局部橋或匝道，enclosed 為連續封閉段 |
| `source, confidence` | laser 或 laser_lower 有直接取樣。theatre_section 係已定位工程縱斷圖。historical_grade、portal_blend 同 interpolated 都有估算。high 為直接選出嘅主要路面，medium 為下層回波、定位工程圖或距實測點 20 m 內，其他為 low。標記描述資料支持程度，無統計置信區間嘅含義 |
| `estimated_clearance_m` | 只喺橋頂同獨立雷射高度相差不足 1 m、可配對同位置橋底、層厚 0.25–3.5 m、淨空至少 3.5 m，同時無其他封閉頂時填入。其餘留空，唔代表無障礙 |
| `upper_y_m, terrain_m` | 上層表面及地形參考。上層表面可能係上方另一條行車線，並非車頂可用淨空。DEM 亦可能係水位或隧道頂上方地表 |

## 分層核對

| 里程約值 | 實際證據及處理 |
| --- | --- |
| 1,445–3,105 m 一之橋、飯倉、谷町 | 航測最密一層原本突然升高約 8 m 再降返。按下層車道回波、[麻布通地下橫斷步道實景](https://azabu-guide.jp/katamachi-underpass/)及[首都高設施表第 14 頁](https://www.shutoko.co.jp/-/media/pdf/responsive/corporate/efforts/safety/infrastructure/2507_infrastructure.pdf#page=14)覆核。車道由下層高架入塹，2,290–2,652 m 連續遮擋區以兩端坡度平滑連接。該段包括覆蓋路，設施表登記飯倉隧道本體 109 m，個別入口界線仍待確認 |
| 3,754–4,535 m 霞が関 | 首端可見下層回波延至約 3,764 m，大致吻合設施表 781 m。用兩端高度同切線估算中央隧道，低置信。唔跟上面官廳街地形起伏 |
| 4,845–6,011 m 三宅坂、千代田 | 入口前交疊兩層，4,820 m 車道約 +10.6 m，上層約 +21.5 m。中間已由工程圖定位下層，兩端形狀仍有推算。設施表列出嘅 2,360 m 唔當作外環單向連續封閉距離 |
| 6,485–6,643 m 北の丸 | 從實際遮擋前後嘅路面判斷。入口兩側斜跨，較設施表 186 m 短，坡道最低點用鄰近坡度過渡。約 6,720 m 另有短橋 |
| 9,232–9,266 m 及 9,784–9,856 m | PLATEAU 垂直射線打中其他層或過度簡化嘅橋面，局部偏差超過 3 m。9,252 m 附近下方約 6 m 嘅橋面不可取代約 18 m 嘅外環。寶町落斜採用連續嘅實測坡度，無加入虛假橫橋 |
| 9,933–11,952 m 京橋、銀座、築地川 | 按下層明塹延續，唔爬上橫街。約 11,301–11,402 m 係連續橋蓋，以封閉段處理。官表無另列同名行車隧道 |
| 11,970–12,416 m 汐留 | 11,970 m 約 −8.66 m，直到 12,370 m 左右先再見下層回波。按設施表 286 m 暫定 12,256 m 由隧道轉成匝道下穿。12,256–12,376 m 仍有上蓋，出洞前後標高、最低點及覆蓋界線屬估算。12,416 m 起回到高架 |

### 工程圖定位

[日本藝術文化振興會地下道路參考圖則](https://www.ntj.jac.go.jp/assets/files/04_about/procurement/redevelopment/2025/20260331/s2_2_20260331.pdf#page=9)第 5、6 頁平面控制點 1–10 對應世界測地系。將平面圖 No.10 橫斷線投射到外環，交點約為里程 5,306.23 m，圖上每號 20 m，方向與車手相反。第 9 頁外環下層標示 No.20 為 12.903、No.8+16 為 9.435、No.6+6.95 為 8.927 m。相應下坡約 1.548% 同 1.035%。呢三個位置嘅重建值各自與圖示相差少於 0.08 m，唔代表其餘隧道有相同精度。

北段參考[日立評論 1965 年 2 月第 4 圖](https://www.hitachihyoron.com/jp/pdf/1965/02/1965_02_08.pdf#page=2)。用圖中 B 線下層及同一方向嘅縱坡，按圖示樁距同千鳥ヶ淵出口現有回波接駁。南北連接位、歷史走線同今日外環嘅對位及垂直曲線屬推算。工程圖文件同街景相片只作核對，無收錄原圖。

## 離線重建及核驗

按 repo 磁碟指示先確認外置卷，再指定一個新嘅外置批次目錄為 `$WORK`。平面工具依賴見 [ALIGNMENT.md](ALIGNMENT.md)。已有原版 `centre.csv` 時，後兩步只需 Python 3 標準庫。

```sh
python3 -B tools/shuto/alignment/route.py "$WORK"
python3 -B tools/shuto/elevation/profile_c1.py "$WORK/centre.csv" "$WORK/profile.csv"
python3 -B tools/shuto/elevation/verify.py "$WORK/centre.csv" "$WORK/profile.csv" --report "$WORK/elevation.json"
```

- `data/observations.csv` 逐點保存篩選後測量值。單位以整數毫米記錄，唔代表毫米精度。重建器會核對平面原檔 SHA-256，避免新舊中心線錯位。完整輸出 SHA-256 為 `fe265270013180c0dbd902692a368d15b5063d8eebfcdff222733268f47ac459`。
- 將縱斷面擬合成閉合曲線，按回波、下層候選或工程資料分配權重，限制相鄰坡度急變，並為過大離差降權。無回波嘅空段保留空白輸入，依鄰近高程及坡度接駁。實測回波對最終擬合嘅絕對偏差中位數 0.008 m、P95 0.034 m，屬擬合殘差。
- 另將連續有雷射支持嘅 90 個 30 m 視窗整段抽起重建，對中間 270 個點核對，中位數偏差 0.018 m、P95 0.109 m、最大 0.217 m。此項檢驗有資料嘅短缺口，無驗證長隧道內部。另與 PLATEAU 2,609 個直接高架樣本比較，差異中位數 0.475 m、P95 1.828 m、最大 12.328 m。異常集中喺表列嘅兩段上下層或坡道。
- `verify.py` 會檢查重建結果、閉合、連續坡度、量度支持、主要路段上下層、工程圖高程及留出樣本，並列出所有 low 里程。遊戲內鏡頭穿插、橋底模型、可駕駛性及手機效能另由整合驗收。

## 資料授權及選取

- [東京都デジタルサービス局 · 東京都デジタルツイン実現プロジェクト 区部点群データ](https://catalog.data.metro.tokyo.lg.jp/dataset/t000029d0000000024)，[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)，另見[東京都使用規約](https://gic-tokyo.s3.ap-northeast-1.amazonaws.com/2023/dig/doc/license.pdf)。按[公開圖幅索引](https://search.ckan.jp/datasets/www.geospatial.jp__ckan__dataset%3Atokyopc-23ku-2024)揀出 43 幅 1/500 LAS，原檔合計 4,712,497,372 bytes。由 254,810,584 個回波裁出距軸約 16 m 內嘅 17,369,635 點。對每站使用最密 24 cm 高程帶擬合局部平面，三輪剔除偏離平面超過 11.5 cm 嘅回波。多層段另用 `layer_bands.csv` 指定檢索範圍。檢索中心本身唔會當成路面觀測值。
- [產總研地質調查綜合中心 GSJ seamless elevation v2](https://tiles.gsj.jp/tiles/elev2/index.html#h_tokyo)，東京都、全国Q地図提供嘅 CC BY 地形資料，經 GSJ 處理 2025 標高改定。只抽地形參考，無用改定後 DEM 覆蓋原始路面。已記錄周邊 82 幅 WebP 雜湊，重抽只讀中心點所需圖幅。
- [國土交通省 Project PLATEAU 2025 東京都三區橋梁模型](https://api.plateauview.mlit.go.jp/datacatalog/plateau-datasets)，按[使用條款](https://www.mlit.go.jp/plateau/site-policy/)及 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)抽取千代田、中央、港區 21 個 CityGML 分幅。按橋梁 ID 去重，對 OuterFloorSurface、OuterCeilingSurface 三角面作垂直交線。未處理嘅非三角面不推定淨空，亦無用 tran:Road 嘅零值高度。水平路軸嘅 GSI、N06 及 PLATEAU 出處見[平面說明](ALIGNMENT.md)。
- 原始重抽另需 numpy 2.4.6、scipy 1.17.1、laspy 2.6.1、shapely 2.2.0、pyproj 3.7.2、Pillow 13.0.0 同 requests。只喺有需要更新來源時先用下列指令，須預留約 4.8 GB 下載流量，資料及臨時 ZIP 只寫入新外置批次。核對雜湊後逐幅裁切，原 ZIP 隨即移除。重抽只輸出比對檔，唔會直接覆寫已有測量表。移除 `--fetch` 就只讀可用嘅外置快取。

```sh
python3 -B tools/shuto/elevation/acquire.py "$WORK/centre.csv" "$WORK/c1-survey" --fetch
```
