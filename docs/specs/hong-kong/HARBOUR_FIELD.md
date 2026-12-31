# 尖沙咀海旁下通道環線 ｜ 車手視線同建模路書

2026-12-31 桌面查證，供原創封閉賽事試作。**首段最值做嘅係由彌敦道向東，落斜入左彎、出洞望見天橋，再沿海旁分流轉入科學館道。** 直望主要見到尖東樓群、路橋同沿岸空隙。要睇中環，應該回望。

里程 `s` 沿[運輸署路網](https://portal.csdi.gov.hk/csdi-webpage/dataset/td_rcd_1638949160594_2844)嘅[原始 40 段線](data/harbour_underpass.geojson)累加，單位米，EPSG:2326。起終點 E835805.106、N817313.559，平面全長 2,731.412。左右按車頭方向。道路分段取自 `s0_m`、`s1_m`，樓宇里程按 [OSM 輪廓](data/survey.json)平面重心投影取整，配合[港鐵尖沙咀／尖東站街道圖](https://www.mtr.com.hk/archive/ch/services/maps/tst.pdf)核對街廓。樓宇投影表示大致並排位置，唔代表入口、首次可見位置或無遮擋。`atlas.json` 係簡化展示線。

## 沿線由車頭見到乜

| s（米） | 路段、方向同建模重點 |
|---|---|
| 0–87 | 梳士巴利道向東。左邊係喜來登，右邊隔住對向車道。半島已喺左後，太空館喺右後。鐘樓距起點約 320 m、向右後約 161°，天星碼頭同廣東道都喺西面，呢圈冇駛過。位置見[港鐵街圖](https://www.mtr.com.hk/archive/ch/services/maps/tst.pdf)。 |
| 87–235 | 四線分流，揀東行內側兩線落斜。右邊依次係麗晶、K11 MUSEA 石色橫紋裙樓同瑰麗酒店塔樓。先做近處橫帶、深色落地開口，再做高位豎向石柱同錯落退台。塔樓中心約 s331，車到嗰度已入洞，要喺入洞前睇上去。[建築師 KPF 實景](https://www.kpf.com/project/rosewood-hong-kong) · [城規會 A/K1/273](https://www.tpb.gov.hk/en/plan_application/A_K1_273.html) 原交通評估 §2.1–2.2 |
| 235–364 | 下穿漆咸道南交界，左彎持續。雙白實線分開同向兩線，右邊低混凝土壆外見到對向車，兩邊淺色直牆共用開揚矩形斷面。深色頂、連續白燈槽加間隔暖燈，出口光沿左彎展開。[政府電影場景庫三幅車頭相](https://fpf.ccidahk.gov.hk/en/location/detail.php?id=1901)，依次對照下降、門楣及洞內，拍攝日期未標明。 |
| 364–543 | 露天爬升，約 s437 已穿過 [KF124](https://fpf.ccidahk.gov.hk/en/location/detail.php?id=1509)。左邊係[尖東海濱平台花園，下面有巴士總站](https://fpf.ccidahk.gov.hk/en/location/detail.php?id=1503)，之後係永安廣場 s504。右邊依次有中央分隔、對向車路、[海濱長廊](https://fpf.ccidahk.gov.hk/en/location/detail.php?id=120)同海。 |
| 543–798 | 向東北。左邊先係九龍香格里拉 s574，再過百週年紀念花園前[有玻璃頂嘅 KF36／36A 天橋組](https://fpf.ccidahk.gov.hk/en/location/detail.php?id=624)，之後係[尖沙咀中心、帝國中心](https://www.tsimshatsuicentre.com.hk/en/about-us/empire-centre/) s689、798。兩幅臨海大牆會斜掠左側。夜景可自畫大型發光圖案，唔好將廣告正面貼喺車道盡頭。 |
| 798–990 | 取左邊地面雙線，再穿 s828 行人橋。約 s887 起，右側[紅磡繞道](https://www.openstreetmap.org/way/33613802)升上橋，遮住部分海景。s906 左係海景嘉福，s990 向左拐，千禧新世界喺彎內。賽線冇上紅磡繞道，亦冇入海底隧道。 |
| 990–1,432 | 科學館道由北轉西北。左有華懋廣場、港晶中心，s1,223 穿科學館徑行人橋，右邊有尖東巴士總站。左邊兩館分開做，科學館較退後，歷史博物館近北端彎位。道路先向右回北再左轉。[兩館同街廓位置](https://www.mtr.com.hk/archive/ch/services/maps/tst.pdf) |
| 1,432–1,922 | 暢運道往西，理大喺右、歷史博物館喺左。s1,552 左落漆咸道南，s1,588 右邊隔住對向車路係[玫瑰堂，漆咸道南 125 號](https://www.amo.gov.hk/filemanager/amo/common/form/List_of_Heritage_Themed_Site/Religion.pdf)。左側再次經過博物館街廓。過加連威老道同 s1,817 天橋，預告下一個右彎。 |
| 1,922–2,403 | [右轉金馬倫道往西](https://www.td.gov.hk/filemanager/en/content_13/WCO/tdn_2025%20hk%20cyclothon_eng.pdf)，百樂酒店喺右。s2,155 左入加拿分道，先向南，再右彎向西南、轉西。左邊係名鑄同 K11 Art Mall，跟海旁 K11 MUSEA 係兩個地點。右邊舊樓簷篷近車道，s2,329 後路幅明顯收窄。[街圖](https://www.mtr.com.hk/archive/ch/services/maps/tst.pdf) |
| 2,403–2,731 | 左轉彌敦道南行。右邊 iSQUARE，左邊金域假日、重慶大廈約 s2,550。過中間道，右邊係[半島酒店六層低座同北面三十層新翼](https://www.heritage.gov.hk/filemanager/heritage/common/events/HF2016/HF2016_Booklet_Digital_FINAL.pdf#page=24)，左邊喜來登。太空館圓頂喺路口右前，左轉後就滑到右後。終點封閉轉彎要跨過 s=0 順接。 |

### 可即場核對嘅街道細節

[運輸署交通快拍](https://data.gov.hk/en-data/dataset/hk-td-tis_2-traffic-snapshot-images)按[鏡頭座標表](https://static.data.gov.hk/td/traffic-snapshot-images/code/Traffic_Camera_Locations_En.xml)揀線旁三個鏡頭，以下係 2026-12-31 早上見到嘅畫面。連結會更新，里程按鏡頭位置投影，拍攝方向同車頭有分別。

- [K101F · 彌敦道口](https://tdcctv.data.one.gov.hk/K101F.JPG) 約 s8，半島淺色拱廊、藍色入口簷篷、修剪整齊嘅矮綠籬、路口黃格同雙黃路緣線。
- [K102F · 漆咸道口](https://tdcctv.data.one.gov.hk/K102F.JPG) 約 s332，黃色方格、種植分隔島同右側石牆都喺地面層。行車線此時喺下面，唔應該見到黃格。
- [K106F · 近柯士甸道](https://tdcctv.data.one.gov.hk/K106F.JPG) 約 s1,526，寬闊黃格、黃色行人過路線、交通島、燈柱同樹冠可校對轉角比例。

## 斷面、高程同視線

- **隧道長度**　TD 104381 標 `-1` 嘅範圍係 s234.93–364.19，共 129.26 m，同 [OSM 有頂段](https://www.openstreetmap.org/way/37664794)吻合。以此試放兩端門楣，另有[露天下坡](https://www.openstreetmap.org/way/37664795)約 s115–235、[上坡](https://www.openstreetmap.org/way/37664796)約 s364–472。[立法會工程方案](https://www.legco.gov.hk/yr99-00/english/fc/pwsc/papers/p00-24e.pdf#page=2)寫 370 m，[政府場景庫](https://fpf.ccidahk.gov.hk/en/location/detail.php?id=1901)概述約 280 m，兩者均指每方向兩線，冇足夠資料用總長決定門楣。洞底標高、淨高、實際縱坡仍待量測。
- **開揚度**　s575、620、850、900 至 [OSM 最近岸線](https://www.openstreetmap.org/way/1117814999)約 41、41、46、46 m。s620 車頭方位約 47°，按平面重心計，[會展](https://www.openstreetmap.org/way/754002052)向右約 149°、[中銀](https://www.openstreetmap.org/way/25604760)向右約 173°、[國金二期](https://www.openstreetmap.org/way/25589595)向左約 172°。三者都喺後方。呢組角度可驗證天空盒朝向，唔保證能見度。
- **路幅**　以下係用[路政署路面方塊](https://portal.csdi.gov.hk/csdi-webpage/dataset/hyd_rcd_1632210918434_60749)推算嘅平面連通闊度，單位米，包含同一塊上嘅停車、上落客、轉向位，雙向不分隔路會計埋對向。車道數按 [OSM 道路標籤](data/survey.json)估計，個別路口另有文件支持。唔可以將整塊闊度當可駕範圍。

| 斷面 s | 闊度 | 車道處理 |
|---|---|---|
| 47 ／ 160 ／ 200 ／ 400 ／ 450 | 14.2 ／ 7.3 ／ 7.4 ／ 7.3 ／ 7.4 | 東行 4 線分出 2 線入地道。洞內缺同層路面方塊，試作可沿用洞口約 7.3 m。 |
| 575 ／ 620 ／ 720 ／ 850 ／ 900 | 14.0 ／ 13.8 ／ 15.8 ／ 6.8 ／ 6.7 | 4 線，中段左側多一條轉向線，分流後保留地面 2 線。 |
| 1,010 ／ 1,100 ／ 1,200 ／ 1,390 ／ 1,450 | 6.0 ／ 14.7 ／ 13.0 ／ 11.8 ／ 9.8 | 轉入單線接駁，之後科學館道有共用雙向斷面，暢運道西行約 3 線。 |
| 1,600 ／ 1,830 ／ 1,876 ／ 2,050 | 7.3 ／ 9.2 ／ 12.0 ／ 10.3 | 漆咸道南首段 OSM 標 3 線，同 7.3 m 有落差，要用相片再數。近右彎擴闊，金馬倫道西行約 2 線。 |
| 2,175 ／ 2,270 ／ 2,370 ／ 2,500 ／ 2,700 | 9.6 ／ 10.2 ／ 6.9 ／ 7.0 ／ 9.9 | 加拿分道由雙向接單向，末段標 1 線。彌敦道南行 2 線，到停止線增至 3 線。 |

[城規會 A/K1/273](https://www.tpb.gov.hk/en/plan_application/A_K1_273.html) 交通影響評估（MVA，CHK50831710，2025-10-10 第 2 版）§2.2.4 描述彌敦道南端一般雙程各兩線，附表 J2「2024 Observed Flows」南行路口列 3.4、3.3、3.3 m，與 [OSM 收口箭嘴](https://www.openstreetmap.org/way/443163012)左、左右、右及 s2,700 路幅相符。原件《Traffic_Impact_Assessment_1.pdf》可從搜尋索引讀到第 9、49 頁，直連覆查已回 404，案卷另有修訂，呢組數據只作歷史對照。

**s739–783 要重畫順線**，原始網絡短接段嘅局部方位由約 78° 變 17° 再返 49°。先對[航拍路書](https://penny323mo.github.io/touge-run/hong-kong.html#harbour_underpass)同路面方塊，保留分隔島，避免將網絡折點做成急彎。

### 五條過路天橋

[地政總署三維行人道路網](https://portal.csdi.gov.hk/csdi-webpage/dataset/landsd_rcd_1637222018065_52265)同車線做平面相交，再沿行人線內插 Z。以下係行人線高度，唔係橋底淨空。各列源資料修訂日為 2025-11-28 至 30。

| s（米） | 位置 | 行人線 Z（米） | OBJECTID |
|---:|---|---:|---:|
| 437.29 | 海濱平台花園 | 9.765 | 353053 |
| 621.85 | 百週年紀念花園 | 9.735 | 353559 |
| 827.55 | 梳士巴利道分流後 | 9.020 | 353092 |
| 1,223.35 | 科學館徑 | 9.825 | 350173 |
| 1,816.83 | 漆咸道南 | 9.735 | 352606 |

同街最近普通行人線嘅 s／Z 有 60／3.70、300／4.50、440／3.77、620／4.44、890／4.25、1,370／4.51、2,090／4.49、2,350／5.56、2,550／4.04、2,700／3.51。只供街廓地台參考，離車線約 6–21 m。尤其 s300 取到嘅係上層街旁。層號、行人線同[地形網格](https://www.landsd.gov.hk/en/spatial-data/open-data/kf_dtm.html)都唔可以直接當車道 Z。

## 重查及試作驗收

- 在 [HyD 圖層 0](https://portal.csdi.gov.hk/server/rest/services/common/hyd_rcd_1632210918434_60749/MapServer/0?f=pjson) 查 EPSG:2326 範圍 `835750,817295,836650,818220`，`FEAT_TYPE=1`，本次 135 塊。按 `LVL` 合併，沿 s 前後各 3 m 求切向，以垂線取包含車線嘅連續一段。避開大路口。[LandsD 圖層 0](https://portal.csdi.gov.hk/server/rest/services/common/landsd_rcd_1637222018065_52265/MapServer/0?f=pjson) 查 `835760,817255,836650,818235`，`returnZ=true`、`Location=1`，按上述 ID 核橋，`FeatureType=1` 按同名街道取普通行人線。OSM 用[現有 2026-12-29 快照指紋](data/survey.json)，網站日後可能更新。
- 先用[地政總署無紋理 3D 地圖](https://data.gov.hk/en-data/dataset/hk-landsd-openmap-3d-visualisation-map-non-textured-models)及 [Open3Dhk](https://3d.map.gov.hk/)核對基座、地形同橋樑尺度。今次未匯入模型。政府資料 © 香港特別行政區政府、運輸署、路政署、地政總署及有關機構，經 CSDI 提供，見[使用條款](https://portal.csdi.gov.hk/csdi-webpage/doc/TNC)。© [OpenStreetMap contributors，ODbL](https://www.openstreetmap.org/copyright)。相片、港鐵圖及建築師作品只作對照，唔抽材質、商標、廣告或轉載。
- 試拍固定車高、同一視角日夜對照。s180 要讀到擋牆上升同右側裙樓，s300 見低壆同左彎光口，s390 出洞已見第一條橋，s575 見第二條橋同右方海隙，s850 見右側分橋，s1,590 左館右堂，s2,550 左重慶，s2,680 右半島。另拍 s620 回望校天際線。橋下淨空、會車距離、晚近工程、路牌及其餘路段同向車頭相仍需覆核。以上係建模目標，未做實地測量或遊戲驗收。
