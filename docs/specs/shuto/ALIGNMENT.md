# C1 都心環狀線外回り · 水平路線 v1

[首都高網絡圖](https://www.shutoko.jp/driving/navi-map/)及[首都高外回り行車影像](https://www.shutoko.jp/ss/shutokonews/archive2022/drive360/2023_03.html)用作路序核對。賽事沿主線順時針封閉一圈，所有分支只作環境參照。浜崎橋 JCT 後往芝公園嘅西行直路起步，起點 E −7062.64212、N −38497.32124。平面單位為米，JGD2011 日本平面直角 IX，EPSG:6677，always_xy=True。遊戲可用 X = E − E₀、Z = N₀ − N。高度依獨立 TP 縱斷面。

## 成果與驗收界線

- 首尾相同，共 6,924 行，6,923 段。水平樁號長 13,846.59317 m，2 m 取樣折線實長 13,846.53678 m。最小局部半徑約 43.5 m。保留來源比例，無拉伸去湊[官方路線表](https://www.shutoko.co.jp/activities/database/route/)嘅路線延長。
- GSI 兩期路網獨立尋環。2023 路軸 13,903.138 m，2026 路軸 13,902.730 m。離散雙向 Hausdorff 距離 0.3673 m（每邊十等分），只反映兩期路軸差異。唔代表真實道路測量精度。2026 有六對圖幅邊緣單端點相差一個格位，約 12 cm，合併後避免錯入霞が関另一條管道。
- 2025 東京三區 34 個交通分幅合共 434 塊去重 C1 面。沿 2023 路軸每米做橫斷面，12,417 個用車道面，766 個用連續區域，698 個霞が関重疊段跟隨 GSI 同校正表，另 23 個缺口插值。校正表記錄共用中線、分隔行車面同交織位嘅橫移設計，正數向車手左側。以週期平滑處理樁號接縫，再重新量距。
- 6,923 個獨立中心點當中，6,571 個落喺 PLATEAU 車道或交叉口，零個入交通島。其餘 352 個對應約 3,832–4,534 m 地下無面層段。呢個檢驗只涵蓋點位，無驗證路肩或上蓋淨空。
- 五段 GSI 隧道索引約為 3714–4536、4844–6010、6460–6642、11290–11412、11971–12409 m。飯倉上下疊層約 1450–3110 m 喺平面可能只見上層，必須以獨立縱斷面覆核下層同隧道。切勿把平面代碼直接當上蓋或高度。
- 離線測試覆蓋封閉方向、閉合切線、取樣、半徑、寬度、兩期圖幅、島位、地下缺口、出入口現況同分段連續。未包含遊戲操控、實機視覺或玩家驗收。

## 重建與輸出

從 repo 根目錄執行。先按 AGENTS.md 核實外置碟並設定 TMPDIR。Python 3.11 配 numpy 2.4.6、shapely 2.2.0、pyproj 3.7.2。重建遊戲資料毋須上網。

```sh
python3 -B tools/shuto/alignment/route.py "$TMPDIR/c1-alignment"
python3 -B tools/shuto/alignment/test_alignment.py -v
```

| 檔案 | 用途 |
| --- | --- |
| centre.csv | s_m 由起點遞增，e、n 平面位置，code 及 level 為 GSI 地物類別及階層順，w_m 為整幅單向遊戲可駛寬度 7.50–12.35 m，gsi_s_m 為未移起點嘅原路軸里程。lanes 係遊戲名義 2 或 3 線。路寬同線數經設計，並非實測斷面。 |
| sections.csv | 起點含、終點不含。[GSI 道路代碼](https://maps.gsi.go.jp/help/pdf/vector/optbv_featurecodes.pdf) 2701 通常部、2703 橋或高架、2704 隧道。 |
| junctions.csv | 2025 年 N06 點名、投影樁號、橫向距離。最大偏移 51.8 m。用於定位區域，唔係指示牌或分岔鼻嘅精確位置。 |
| access.csv | 2026 年底外回り現況，沿用上述近似站位。兩個方向資料已分開。closed_branch、inner_only、off_route、retired 不顯示為可行出口。 |
| report.json | 長度、路軸偏差、取樣方法計數、輸出 SHA-256。 |

原始來源重抽另需 requests、mapbox-vector-tile 2.3.0 同 pmtiles 3.8.2。用新外置批次，將下列兩個路徑設於該批次。程式只讀取指定範圍，ZIP 每個圖幅即時解壓及核對 CRC。官方 PMTiles 會更新，重抽後逐項比對 sources.json、CSV 同新閉環，唔好直接覆寫已驗證資料。offsets.csv 同 access.csv 屬人工校訂，重新量距後須覆核。

```sh
python3 -B tools/shuto/alignment/acquire.py "$TMPDIR/c1-cache" "$TMPDIR/c1-review"
diff -u tools/shuto/alignment/data/sources.json "$TMPDIR/c1-review/sources.json"
```

## 出入口及立體環境

[官方出入口](https://www.shutoko.jp/driving/route/)及[現況圖](https://www.shutoko.jp/driving/navi-map/)優先於舊行車片。芝公園、一ノ橋、飯倉、谷町、霞が関、三宅坂、代官町、竹橋、神田橋、江戸橋、寶町、京橋、銀座、汐留、浜崎橋依序通過。

- [呉服橋、江戸橋出入口已廢止](https://www.shutoko.co.jp/news/press-update/press/2021/01/26-nihonbashi/)，江戸橋 JCT 仍在。北の丸出口只供內回り。
- [八重洲線長期封閉及 KK 線停用](https://www.shutoko.co.jp/news/press-update/press/2025/02/14-yaesu02/)。保留[東銀座出口](https://www.shutoko.jp/driving/route/entrance-exit/higashiginza/)右側分支，表內以原京橋 JCT 區域定位。
- [新富町出口於 2026-10-18 廢止，銀座內回入口長期關閉](https://www.shutoko.co.jp/news/press-update/press/2026/07/17-longterm-road-closure/)。外回銀座仍有進出。
- 跨線匝道可按 check_2026.csv 嘅連接點追蹤旁支，對照同圖幅 PLATEAU 的 tran、brid 同實測高程，逐層判斷橋板與橋墩。江戸橋至神田橋河面應用水域邊界切形，河床、堤岸、橋面採獨立高度，防止水面隨橋抬升。上述屬後續場景建議。

## 來源及署名

> 国土地理院最適化ベクトルタイル、国土数値情報（高速道路時系列データ・2025年時点、国土交通省）、東京都 3D都市モデル（Project PLATEAU／2025年度、千代田区・中央区・港区）を加工して作成。

- [國土地理院最適化向量圖磚](https://github.com/gsi-cyberjapan/optimal_bvmap)，按[使用規約](https://www.gsi.go.jp/kikakuchousei/kikakuchousei40182.html)標明來源及改作。network.csv 用 2023-10 分片，check_2026.csv 用 2026-10 PMTiles，各 47 塊 Z16 RdCL 高速道路附近路網，端點為全域 4096 格圖磚座標。
- [國土數值情報 N06 2025](https://nlftp.mlit.go.jp/ksj/gml/datalist/KsjTmplt-N06-2025.html)按[使用條款](https://nlftp.mlit.go.jp/ksj/other/agreement_01.html)及 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)只用 2025 現況，無重建歷年變化。national.csv 為九段主環，nodes.csv 為附近當期節點。
- [東京都 3D 都市模型資料目錄](https://api.plateauview.mlit.go.jp/datacatalog/plateau-datasets)及[PLATEAU 授權說明](https://www.mlit.go.jp/plateau/faq/)，地方政府保留權利，按 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)使用。pavements.csv 提取 LOD2 車道、交叉口、交通島，投影並去重。交通面之零值高度不作實際高程。
- 首都高圖像、行車片及商業遊戲素材均無收錄。成品僅供遊戲，並非官方道路圖或導航產品。
