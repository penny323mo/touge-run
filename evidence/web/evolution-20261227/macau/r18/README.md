# R18　東望洋主線街景合併

583e6f8e → 3b475890。SELF-REVIEW。主線一圈維持同一條 TRK-15。實景相片只供對照，遊戲用米制街廓及自行製作嘅幾何細節。未取得全線測量及可重用街景影像，未達 1:1。平面中心線 6,097.0062 米，比[第 72 屆賽事計時表](https://www.macau.grandprix.gov.mo/uploads/attachment/2025-11/392c8d606c0f8ccd061e6beca474a063.pdf#page=8)標稱 6,120 米短 22.99 米。沿用前版高程，部分坡度、樓高及立面尺度為估算。2026 年地圖同歷年賽事相片有時間差。

[23 組遊戲畫面及分段試跑](街景對照.html) · [七段 WebKit 試車錄影合輯，無聲 63 秒](drive.mp4) · [規格](SPEC.md)

| 區段 | 可核對內容 | 限制 |
|---|---|---|
| 文華東方彎到世貿中心 | [外觀](https://upload.wikimedia.org/wikipedia/commons/7/71/World_Trade_Center_Macau_2017.jpg) 紅色橫帶、深色窗及中英文招牌 | 側望招牌有樹遮擋，未逐戶重建 |
| 葡京彎前後 | [葡京彎](https://upload.wikimedia.org/wikipedia/commons/0/0d/Curva_do_Hotel_Lisboa.JPG) 階梯看台、上蓋、對面商廈簷篷及柱列 | 臨時看台隨年份改變 |
| 松山上斜 | [賽道照片](https://www.the-race.com/content/images/size/w1200/2023/11/SI201911140045_hires_jpeg_24bit_rgb.jpg) 醫院一帶分層窗帶及挑簷 | 醫院段局部更新，樹後遠景仍簡化 |
| 濠江中學至通訊博物館 | [校方](https://houkong.edu.mo/hkhs/about)、[校舍輪廓](https://www.openstreetmap.org/way/405237227) 粉色窗間牆、深綠窗、博物館門廊、石柱及字牌 | 按正校理解。校門朝亞馬喇馬路，護牆擋住下部，側望可見上層。博物館入口依道路淨空調整 |
| 海角遊魂至馬交石 | [郵政大樓輪廓](https://www.openstreetmap.org/way/405470883) 配合 [FIA 遠景](https://www.fia.com/sites/default/files/styles/gallery_full/public/2024-macaugp_-_fia-gt-worldcup-mh-8064.jpeg?itok=4uY6H1X4) 補回圓角塔樓及綠色直翼 | 約 4,400 米左方可見，入彎 4,258 米依然以護牆樹木為主。塔樓北面收窄避欄 |
| 舊發電廠至髮夾彎 | [澳電清拆資料](https://www.cem-macau.com/zh/press-release/412/)、[FIA 賽事相片](https://www.fia.com/multimedia/image-gallery/2024-fia-gt-world-cup)、[另一角度](https://www.fia.com/sites/default/files/styles/content_details/public/2023-fia-gtworldcup-macau-mh-7921_16-9.jpg?itok=n91bmbz5) 現代住宅、昌龍工廈、澳電窗帶、停車樓弧角、路面箭嘴及黃線 | 無復建已拆機組。停車樓輪廓避開上層護欄。附近個別大樓仍用基礎外殼 |
| 水塘大直路 | [水塘參考](https://dimg07.c-ctrip.com/images/100mhk1436py3jz9c57F4_W_640_10000.jpg?proc=autoorient) 沿東岸約 432 米加入步道、金屬欄杆同照明柱 | 低機位隔住賽道鐵網，水面及岸線唔突出 |

## 驗證

- [匯出核對](test/pack.log) 澳門包 5,844,372 → 6,404,948 bytes。只改街區及樹木，移走 24 棵遮住入口或平台嘅樹。其他 30 包相同，主包只更新版本資料。前版資源保留喺 ../release/ship/web。原始烘焙程式副本為本目錄 bake.gd，新版位於 tools/guia。
- [車道檢查](test/clearance.log) 以約 0.5 米間距取樣兩側之間嘅區段，路面以上 0.45、1.5、2.5 米，43,116 次街區網格測試無交點。只涵蓋抽樣高度及 district 模型，未證明全部實物尺寸。
- [隔離存檔試跑](test/merged-run_guia.log) GT、tofu 正反向各一圈，四次有效完賽，無撞牆及重置。Godot 4.7.2 固定步進，單元 272、場景 17、選單、比賽流程、拉力各一項通過。詳見 test/merged-*.log。
- [截圖核對程式](recipe/gallery.py) 比對車位、方向參數、車速、天氣、時段、畫質及畫布。WebKit 390 CSS px 寬度開啟對照頁，46 張圖均載入，無水平溢出。影片為 7 段自動駕駛合輯，另行量度全圈。

## 全圈表現

[原版數據](orig/macau.json) · [合併版數據](new/macau.json) · [條件比較](test/perf.log)。WebKit 27.2 模擬 iPhone 13，畫布 2532×1170、2× MSAA、渲染倍率 1，GT 晴天自動駕駛，各一次全圈。由起跑至完賽取瀏覽器 rAF 間距。自動駕駛不記排行榜。原生有效圈另測。

| 版本 | 平均 FPS | 最慢 1% FPS | 平均 / P95 / P99 / 最大幀距 ms | >50 ms |
|---|---:|---:|---|---:|
| 583e6f8e | 59.99 | 47.87 | 16.67 / 19 / 20 / 37 | 0 |
| 3b475890 | 60.00 | 47.28 | 16.67 / 19 / 20 / 25 | 0 |

最慢 1% 跌 0.59 FPS，仍過門檻。單圈不足以證明效能提升。iPhone 真機、長時間發熱、畫面實際輸出幀距、玩家主觀評分及精確測繪均 UNVERIFIED。

## 正式站回讀　PARTIAL PASS

[發布版本](test/alias.log) · [正式站逐項核對](live.json) · [入口、輔助線、加速及重開](public/launcher.json) · [機位核對](test/public.log)。129 項內容雜湊一致，伺服器設定不公開，舊片一條只核長度。正式站從首頁進入，車速到 42.48 km/h，重開進度 0。反向工廈、博物館前及葡京三機位核對版本、車位、畫質及畫布。地標合併及遊玩驗證通過。下一步需同年份、帶位置和高度基準嘅街道資料，優先處理海角遊魂、水塘與松山遠景。唔應按全圈比例拉長補足差距。
