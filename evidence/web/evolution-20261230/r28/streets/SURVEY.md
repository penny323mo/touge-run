# 友誼大馬路望入廣州街，兩幢背景樓的身份

**只把左邊大樓做成財神酒店。** 右邊隔着一片天空的是興富閣。兩者相距至少約 71 米，正門亦不向同一條街。[財神酒店地塊](https://www.openstreetmap.org/way/347053192) · [興富閣地塊](https://www.openstreetmap.org/way/377733288) · [興富閣正門照片](https://mo.centanet.com/CentalineMacauImage/BuildingImg/122827_5e9cd6c2-645a-43df-8700-8b8dd6eb33a5.jpeg?w=690&watermark=small_center)

## 鏡頭及位置

以 R28 arch-c 四張 1600 × 1200 圖為準。以下座標等比換算至 1000 × 750，原圖乘 1.6。從各鏡頭反投影到遊戲地塊、高度及總統酒店當輪三角網格，取各列最近牆面。這是判別樓宇的估算，未計樹、欄杆及地塊外的小裝飾。

| 畫面 | 掃描列 y | 財神酒店 x | 相鄰物 |
|---|---:|---:|---|
| day-kam | 450 | 589–767 | 左為[金碧閣](https://www.openstreetmap.org/way/347053230)，x768–774 為[富豪酒店範圍內的另一座樓](https://www.openstreetmap.org/way/1201888822)，x830–955 為[興富閣](https://www.openstreetmap.org/way/377733288) |
| day-exit | 275 | 777–859 | 住宅與總統酒店之間 |
| day-plaza | 416 | 340–370 | 僅露一條窄縫。參照 [2026-03-20 原相 02](https://upload.wikimedia.org/wikipedia/commons/2/29/MC_澳門_Macau_澳門半島_Macao_Peninsula_大堂區_Freguesia_da_Sé_District_Avenida_da_Amizade_Hotel_Presidente_Macau_golden_facade_March_2026_N13P_02.jpg) |
| day-wide | 270 | 195–224 | 參照同日廣角 [原相 04](https://upload.wikimedia.org/wikipedia/commons/d/dd/MC_澳門_Macau_澳門半島_Macao_Peninsula_大堂區_Freguesia_da_Sé_District_Avenida_da_Amizade_Hotel_Presidente_Macau_golden_facade_March_2026_N13P_04.jpg) |

- [旅遊局](https://www.macaotourism.gov.mo/zh-hant/accommodation/fortuna)標點 22.1904655° N、113.5460441° E，地址包括廣州街、殷豐素王前地和佛山街。[地圖](https://www.openstreetmap.org/way/347053192)輪廓重心 22.1904767° N、113.5461037° E，相差約 6.3 米。地圖標示的 70.7 米與遊戲資料相符，遊戲底部 Y 為 2.41 米。這是地圖高度，未獲實測標高。
- 面向[佛山街](https://www.openstreetmap.org/way/347053166)的長牆向東南偏南，方位約 157°。遊戲 XZ 外法線約 (0.0100, 0.99995)，主要連續牆段從 (−571.43, −355.00) 到 (−541.47, −355.30)，長 29.96 米。西段有約 7 米凹位。隔街至[金碧閣](https://www.openstreetmap.org/way/347053230)輪廓最短約 12.2 米。朝[廣州街](https://www.openstreetmap.org/way/722648825)的短邊約 67°。[日景](https://ak-d.tripcdn.com/images/0200h120009j4hjmz4CAC.jpg)可見塔身退入裙樓內，現有單一輪廓無法量出實際退距。凹位深度不可套作退距。

## 建模建議

- [原相 02、04](https://commons.wikimedia.org/wiki/Category:Hotel_Presidente_Macau)均見暖灰白實牆、灰黑凹窗、淺色窗框與窗簾。屋頂有窄橫氣窗、白牆及小簷。由上至下為五排客房窗、雙簷夾一排窗、四排客房窗、白色寶瓶欄杆，再下一排深色窗。保留分層及窗洞陰影，避免連續藍玻璃和日間隨機白光。
- 用 02 的垂直讀數反投影至長牆，屋頂原算 74.1 米，較地圖高 3.4 米。只用其比例，以 70.7 米歸一。氣窗中心約 68 米，上五排窗約 64、61、58、56、53 米，中段兩簷約 52 和 49 米，夾窗約 50 米，下四排窗約 47、45、42、40 米，欄杆約 38 米，裙樓上窗約 35 米。橫向估計每跨 3.4–3.6 米，可試 8–9 跨。數值均相對樓底，只供起稿。[實景及拍攝日期](https://commons.wikimedia.org/wiki/Category:2026_in_Hotel_Presidente_Macau)
- [旅遊局的仰視照](https://media.macaotourism.gov.mo/uploads/mgto_hotel/09104671a89290d2dfce6a06afdfb190602f752f.jpg)顯示米白淺拱、柱式分隔和褐色裙樓。[門楣](https://media.macaotourism.gov.mo/uploads/mgto_hotel/98c1472ed03552d0c616c79b94ae92e7fc52046d.jpg)有彩色扇形裝飾、金色酒店名與圓柱，內退[玻璃門](https://www.hotelfortuna.com.mo/static/upload/image/20230725/1690278999396973.jpg)。放在廣州街短邊，從賽道只露角位。[夜照](https://ak-d.tripcdn.com/images/02065120009j4hudg99E7.jpg)可參考暖金勾簷、拱腳上照及較暗的客房。未取得同角度、同日期夜相。[舊照的娛樂場直排字](https://ak-d.tripcdn.com/images/0200v120009zhtjazF889.jpg)不宜補在佛山街中段，[營辦方確認 2025-12-09 停業](https://www.sjmholdings.com/resources/images/uploads/2025-12-02-02-06-17-1.pdf)。停業本身不能證明已拆字。
- [興富閣](https://mo.centanet.com/EstatesHandBook/details/21347625)位於羅理基博士大馬路 118–154 號，地圖中心 22.1914326° N、113.5461457° E，[地圖高度](https://www.openstreetmap.org/way/377733288) 65.9 米。[可讀出樓名的正面照](https://mo.centanet.com/CentalineMacauImage/BuildingImg/122827_5e9cd6c2-645a-43df-8700-8b8dd6eb33a5.jpeg?w=690&watermark=small_center)可見灰白牆、灰綠露台、鐵籠和外掛冷氣。賽道方向是背面，僅建議借用色調與住宅尺度，保留兩幢之間的天空，不重複正門商戶。

僅用相片核對外觀，沒有抄入模型、貼圖或其他遊戲素材。未執行 Godot、瀏覽器或修改遊戲。本次判別限於指定四張地面檢查鏡頭，未驗證追車視角。
