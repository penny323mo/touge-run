# 葡京彎左側的永利表演湖大牌

遊戲 R28 基線的 1,836 米入彎畫面（844 × 390），左起第一座深色玻璃盒投影在 x 50–125、y 100–155，對應 [OSM 422413328](https://www.openstreetmap.org/way/422413328)。第二座 x 145–246 為 [藝園公廁 405596040](https://www.openstreetmap.org/way/405596040)。[405596035](https://www.openstreetmap.org/way/405596035) 投影在 x 251–291，前方有樹。按靜止車的 58° 垂直視角及車後 5.8 米估算，範圍未扣除遮擋。

## 定位與形狀

[永利的 2006 年申報](https://www.sec.gov/Archives/edgar/data/1174922/000119312506230246/d10q.htm)確認澳門入口有電子大牌。[供應商 Daktronics 的照片，PDF 第 7 頁](https://www.daktronics.com/web-documents/lit/dd1290308.pdf#page=7)及[俯視日景](https://www.shulmansays.com/os/resources/media/Wynn-Macau-sign---day.jpg)可見牌身靠近[表演湖](https://www.openstreetmap.org/way/192180036)西岸，銅色弧翼分層外展，頂線中凹，底部收窄。結合兩個藝園視角，地塊身份可信度高。地圖只標建築物，遊戲 15.75 米來自未測高度的預設值。

地塊中心 XZ **(−745.25, −209.49)**，四角依次為 (−748.02, −216.53)、(−742.86, −216.65)、(−742.48, −202.45)、(−747.64, −202.33)。長、短邊分別約 14.20、5.16 米。按長邊推算兩面法線 XZ 約 ±(0.99964, −0.02675)，即由地理北順時針 **66.4° 和 246.4°**。這是地腳軸線的推算，弧翼和屏面或有角度差。未找到全高或屏面朝向的竣工測量。

## 園內照片對地幅

[東北近景（3）](https://commons.wikimedia.org/wiki/File:Arts_Garden_30-12-2023%283%29.jpg)及[遠景（17）](https://commons.wikimedia.org/wiki/File:Arts_Garden_30-12-2023%2817%29.jpg)均為 LN9267 於 2023-12-30 拍攝，[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)。按 960 × 720、等效 24 mm，取焦距約 666 px，以影像中心及 EXIF 方向投影地腳四角。

| 圖 | 機位 XZ | 距離 | EXIF 方向 → 地塊方位 | 預計地腳 x | 觀察外翼 x | 翼寬／地腳投影寬 | 中心角差 |
|---|---|---:|---|---|---|---:|---:|
| 3 | −700.14, −270.35 | 75.8 m | 221.6° → 194.5° | 69–211 | 約 29–211 | 1.28 | 1.3° |
| 17 | −546.11, −271.22 | 208.5 m | 249.7° → 230.7° | 223–277 | 約 255–342 | 1.61 | 3.8° |

外翼在兩個角度都比地腳寬。近景右緣受樹遮擋，遠景有羅盤偏差，比例受透視和機位影響，不能直接乘地圖闊度當施工尺寸。

## 全高估算

[安裝技術報道](https://www.livedesignonline.com/installations/daktronics-provides-technology-at-wynn-resorts-macau)記錄雙面顯示裝置約 37 × 49 呎。按橫屏取高 11.28 米、寬 14.94 米，假設照片可見屏幕與該規格相符。以屏幕四角校正透視，將同一側較高翼尖至近地腳的距離換成屏高倍數。

| 影像 | 翼尖至腳／屏高 | 最高點距地 | 屏幕底距地 |
|---|---:|---:|---:|
| [湖畔斜望，SCMP](https://cdn.i-scmp.com/sites/default/files/styles/768x768/public/d8/images/canvas/2022/11/28/6241cc91-4449-4163-8623-d73217cea55d_f15e2774.jpg?itok=vk7u__79&v=1669631356) | 3.59 | 約 40.5 m | 約 11.5 m |
| [高處俯望，Shulman](https://www.shulmansays.com/archives/BOSVIEW/Wynn-Macau-Part-1--Familiar-Luxury/) | 3.72 | 約 42.0 m | 約 10.0 m |

**建模可取高約 41 米，屏底約 11 米。** 屏角逐項偏移 3 px 或端點 8 px，結果約 39.8–43.2 米。牌身彎曲、屏幕突出，舊屏規格亦可能有變，全高宜保留約 35–45 米的視覺估算範圍，並非測量置信區間。下部以原地幅為準，保留上部外張輪廓。復算檔 `marquee.py` 及 `marquee.json` 只含座標與量度，不含相片。

地圖資料 © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)，ODbL 1.0。
