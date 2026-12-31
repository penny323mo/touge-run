# 香港兩站及實景選線

[航拍互動路書](https://penny323mo.github.io/touge-run/hong-kong.html)　[研究規格](SPEC.md)　[量度和來源指紋](data/survey.json)

兩條特別賽已經整合，可正反方向行駛。從[尖沙咀海旁](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-16&car=gt&time=day&weather=clear)進入梳士巴利道下通道，經海旁、漆咸道同彌敦道跑一圈，賽道長 **2.679 km**。[荃錦公路](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-17&car=gt&time=day&weather=clear)由荃灣經川龍、大帽山道口及山坳落石崗，**11.384 km**，遊戲路線最高點約 **479 m**。兩條均按公開地理資料整理為封閉賽事，實際賽道長度已計入修彎。以下為最初的道路中心線比較，包含其餘六條研究選項。

[車內視角參考與兩款遊戲對照](DRIVING_REFERENCES.md) · [尖東地形及街廓](HARBOUR_FIELD.md) · [荃錦分段資料](TWISK_FIELD.md) · [設計規格](PLAYABLE.md) · [實際遊戲前後比較](../../../evidence/web/evolution-20261231/r31/README.md)

[GT4](https://www.gran-turismo.com/hk-zh/products/gt4/) 嘅[香港發表記錄](https://gnn.gamer.com.tw/detail.php?sn=14742)解釋點解尖沙咀街景咁有辨識度。[Test Drive Unlimited Solar Crown](https://store.steampowered.com/app/1249970/Test_Drive_Unlimited_Solar_Crown/) 示範用香港島建立持續探索空間。[Rev to Vertex](https://rev2vertex.com/en/) 同[路線指南](https://rev2vertex.com/en/user-guide/)提供山路及快路兩種參考。有辨識度嘅地貌、入彎視線同坡度先係方向。全部線形獨立由現況路網抽出，唔使用其他遊戲資料。

|候選|平面長度|路段|每 10 m 對照點|95% 距離 ≤|先處理嘅現實問題|
|---|---:|---:|---:|---:|---|
|[尖沙咀下通道](https://penny323mo.github.io/touge-run/hong-kong.html#harbour_underpass)|2,731 m|40|274|3.49 m|下通道出入口、擋牆、日光適應、海旁轉彎半徑|
|尖沙咀地面|2,743 m|47|275|3.91 m|接駁及分隔島，保留作隧道路段對照|
|尖東短線|1,773 m|25|178|3.66 m|短圈訓練、巴士站與路口淨闊|
|中環|2,545 m|31|255|1.95 m|多層路網、行人天橋及轉接視線|
|灣仔到山頂|7,841 m|52|785|2.92 m|迴旋處、四米限高、支路接入|
|[荃錦公路](https://penny323mo.github.io/touge-run/hong-kong.html#twisk)|11,436 m|16|1,144|1.67 m|上落坡、林蔭遮擋、路旁排水槽及山坳|
|新娘潭路|7,436 m|23|744|1.27 m|長連彎、橋樑、樹冠及林下光差|
|吐露港公路|10,571 m|20|1,058|3.34 m|北向主線、匝道接駁，適合研究持續加速|

## 證據邊界

香港特別行政區政府、運輸署、地政總署及有關機構保留來源權利。按 [CSDI 條款](https://portal.csdi.gov.hk/csdi-webpage/doc/TNC) 使用[運輸署路網](https://portal.csdi.gov.hk/csdi-webpage/dataset/td_rcd_1638949160594_2844)嘅香港 1980 平面座標。地圖顯示簡化街線，長度保留原有分段。獨立以 © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) 汽車路核對 4,713 個點，最近距離最大 7.28 m。測試可以排除明顯偏離，平面鄰近唔能夠確認方向、車道或上下層。授權、施工、現時交通、路面安全同可通車性都需要額外核實。

最初選線時，尖沙咀約 129 m 係相對低層標記，未知深度。荃錦公路附近[三維行人路](https://portal.csdi.gov.hk/csdi-webpage/dataset/landsd_rcd_1637222018065_52265)樣本大致由 37 m 上到 477 m 再落到 54 m。116 次取樣中有 89 次喺 12 m 內搵到行人路。圖上另列[五米網格地形](https://www.landsd.gov.hk/en/spatial-data/open-data/kf_dtm.html)。兩者都未達車道縱坡、橋面及橫向傾角測量要求。其後以路緣、道路分層、隧道頂面、地形及橋面等資料重建。遊戲下通道 225.345 至 353.765 m，最低約 −5.96 mPD。個別坡度、牆身、店名、建築物表面與賽事護欄屬設計推算。相片及參考影片只用於觀察，不隨遊戲提供。

## 重現

在外置工作區準備 Python、pyproj、shapely 2 及 osmium。按 survey.json 核對來源版本。執行 routes.py 檢查接縫，survey.py 指向有 hk.osm.pbf 同 dtm.zip 嘅外置目錄，再執行 atlas.py。原始輪廓同候選分段見 data/。地圖用[影像圖](https://portal.csdi.gov.hk/csdi-webpage/apidoc/ImageryMapAPI)六個區域，逐張限速取得，保留圖面標示，日期未按街區核實。Map from Lands Department. Aerial Photograph from Lands Department. imagery.py 只下載缺少嘅圖，來源變更須先檢視差異。打包核對 129 幅原圖同標誌指紋。測試 [studies.cjs](../../../tests/web/studies.cjs) 操作八線、跟線、導覽、手機及桌面佈局。研究資料同航拍圖按需開啟，遊戲毋須載入。
