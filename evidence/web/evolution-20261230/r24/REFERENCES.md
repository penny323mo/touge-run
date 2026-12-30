# 東望洋街景比例與來源

座標來自專案的[賽道快照](../../../../web/guia.json)及 [OpenStreetMap 貢獻者](https://www.openstreetmap.org/copyright)提供的地塊。作者以道路旁地面為建築底標高，按可辨識的頂線建模。照片只用於對照，沒有將街景照片、其他遊戲的圖像或原始標誌貼到模型。臨街店面、採光、交通車、門廊細節屬原創近似。景物沿途的方位和高差可檢查，沒有實測資料的部分不宣稱一比一。

## 友誼大馬路

| 位置 | 依據 | 核對範圍 |
| --- | --- | --- |
| 華都酒店 | [旅遊局](https://www.macaotourism.gov.mo/zh-hant/accommodation/waldo-hotel)及[街角照片](https://statics.exmoo.com/uploads/2025-06-09/kUMgcW6UakH1BopAdqlT.jpg) | 地圖面 205784420、1201888818 共用街面基準。轉角兩次退台、凸圓牆、裙樓及十一排客房。 |
| 司法警察局及新華大廈 | [政府部門地址](https://www.gov.mo/zh-hant/entity-page/entity-475/?noredirect=zh_hant)、[街邊車位](https://asgam.com/wp-content/uploads/2025/10/Judiciary-Police.jpeg)、[門楣及車輛](https://statics.exmoo.com/uploads/2020-11-06/aV4GIBWYSAi6UstF2R3L.jpg)、[前地深度](https://www.macaupostdaily.com/Public/Upload/article/day_200429/202004290155526427.jpg) | 沿街停車場 654134262、兩條通道 408278865 和 1113048054。由護欄朝內依次為車位、露天車道、柱列、上落客車道、梯級與玻璃門。車位佈置及門廊細部為根據照片作的推算。 |
| 世貿中心 | [葡萄牙建築資料](https://hpip.org/en/heritage/details/503) | 紅色框架和垂直玻璃牆的方向、側翼、入口柱列。路向與車道使用當前賽道方向。 |
| 何賢公園、宋玉生廣場 | [何賢公園](https://www.macaotourism.gov.mo/zh-hant/sightseeing/gardens/comendador-ho-yin-park)、[宋玉生公園](https://www.macaotourism.gov.mo/zh-hant/sightseeing/gardens/dr-carlos-dassumpcao-park)、[市政資料](https://www.gov.mo/zh-hant/news/1048371/) | 路口、公園閘口、石牆、兩道跨線橋及街面連接。橋樑使用實際路向與路面高度作遊戲淨空檢查。 |
| 新東方置地 | [酒店資料](https://www.mice.gov.mo/tc/venue_detail?a_id=3000051)、[主樓](https://www.openstreetmap.org/way/205784373)、[西翼](https://www.openstreetmap.org/way/205784375) | 兩翼向路邊突出，中央有後退空間。側面斜角、入口、石柱與頂層分開建模。 |
| 星際 | [建築師](https://roccostudio.com/portfolio-item/star-world-macau/)、[高度](https://www.skyscrapercenter.com/building/starworld-hotel/15460)、[營運方](https://galaxyentertainment.com/zh-hant/properties/sw)、[塔樓](https://www.openstreetmap.org/way/422413327)和[裙樓](https://www.openstreetmap.org/way/422413329) | 使用 161.8 m 建築高度，營運方樓層資料優先於地圖的 36 層。U 形塔樓、兩翼、中庭、橫向銅色挑簷與前地入口分組。車手沿主直道通常先見藍色裙樓和落客區，塔頂要另用地面廣角觀察。 |
| 葡京彎 | [沿街弧翼](https://www.openstreetmap.org/way/807699987)、[後座](https://www.openstreetmap.org/way/807699988) | 按原有主塔位置連接弧翼、金色裝飾同低座，保留新建業及賽事護欄。圓形塔冠沒有獨立高度測量。 |

### 遊戲網格的垂直抽查

[最終模型射線](test/heights-f3c11c28.log)以米為單位，Y 是遊戲世界座標。裙樓和塔樓合計只計一次。頂標高包含屋面金屬構件，不能單靠屋面中央一條垂直射線斷定建築太矮。

| 地標 | 地面 Y | 地面以上高度 | 屋面或中庭 Y | 最高構件 Y |
| --- | ---: | ---: | ---: | ---: |
| 華都 | 3.99 | 60.20 | 61.91 | 64.19 |
| 新華大廈 | 3.84 | 73.90 | 76.32 | 77.74 |
| 置地主樓 | 2.29 | 77.80 | 74.54 | 80.09 |
| 星際 | 2.29 | 161.80 | 90.59 | 164.09 |

星際兩翼及後座三點均擊中 Y164.09，中間射線到 Y90.59 才見裙樓。這證明遊戲沒有把缺口填實。建築尺寸的來源準確度要分開看。

## 松山至螺絲山

* [東望洋炮台](https://www.wh.gov.mo/cn/site/detail/25)與山體擋土牆按高差安排。山頂醫院、加思欄、坡頂酒店及對面住宅需沿路判讀。部分山體和樹冠自然遮擋立面。
* [松山壹號工程資料](https://www.caa.com.mo/index.php?id=42&page=project)作三座六層樓的比例參考。沿海角遊雲、[水塘馬路](https://www.youtube.com/watch?v=UydydU31y6w)及[清真寺](https://www.macaotourism.gov.mo/zh-hant/sightseeing/other-attractions/islamic-mosque-and-cemetery)觀察轉角、校舍、退台和入口位置。
* 碧瑤閣三座的高度仍為估算。[住戶訪問](https://www.ambiente.mo/press/home-on-the-hill/)與[物業頁](https://mo.centanet.com/EstatesHandBook/details?id=246dda3a-8b92-4237-9c09-e8baaf0e8fb2)所述層數不同。地圖約 54 m 的標高未確定以甚麼位置為零點。沿路地面約 Y22 m，暫採地面以上 34.15 m，在[地塊清單](../../../../tools/guia/frontages.json)保留 estimated 標記。
