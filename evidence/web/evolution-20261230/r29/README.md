# R29　看台同彎心照明

測試版本 `a3b6295f`，對照 `26f0a3a3`。本輪已併入 [R30](../../evolution-20261231/r30/README.md)。R29 沒有獨立上線，部分相片仍看到封閉的葡京外彎。

## 看台同路面

| 相機 | 改動前 | 這輪 |
| --- | --- | --- |
| 入彎前，看台前地 | ![舊](base/standDay-phone.png) | ![新](release/standDay-phone.png) |
| 吊車與內彎 | ![舊](base/hooksDay-phone.png) | ![新](release/hooksDay-phone.png) |
| 新建業外牆 | ![舊](base/wedgeDay-phone.png) | ![新](release/wedgeDay-phone.png) |
| 出彎及濕地 | ![舊](base/exitWet-phone.png) | ![新](release/exitWet-phone.png) |

看台前牆、工作通道、觀眾、黃色斜紋、車轍、兩組吊車、吊鈎和店面包角按各自位置建模。保留彎心煞車路線。19 組 Godot 固定鏡位及 25 組 WebKit 追車對照均完成。另看輪胎痕與路肩[之前](old/day-lines.png)及[改動後](final/day-lines.png)。核對[固定鏡位清單](test/ground.json)同[追車像素數據](test/frames.json)。完整原圖在本機驗收檔，這裡保留選圖、場景和校驗值。審核發現救援車後面仍有零碎葉片，已成組移除，重新生成日照。

## 夜間反跑

[原本車燈開啟](lighting/inside-a/4248-on.png) ｜ [調整後開啟](lighting/inside-final/4248-on.png) ｜ [調整後關閉](lighting/inside-final/4248-off.png)

問題來自高位看台被賽車頭燈直接照亮。調整受光範圍之後，在反跑 4,248 米以同一台相機按開、關、再開三次取樣。看台區 8 位顯示亮度均值由 177.75 降至 44.77，高於 215 的像素由 21.39% 降至 1.41%。開關車燈的響應由 154.22 降至 3.77，行車面和欄杆的響應差為 0。這些是指定小區域的螢幕亮度值。另見[內側](test/inside-luma.log)、[外側](test/outside-luma.log)及[取樣位置](recipe/tier_light.py)。

## 實跑

* [固定輸入](test/drive-a3b6295f.log)的 GT、豆腐車正反四圈同對照相同，零撞、零重置。通過[整體回歸](test/regression-a3b6295f.log)與[模型核對](test/geometry-a3b6295f.log)。澳門分包增加 293,120 bytes。
* [WebKit 27.2 全圈](test/laps.json)用 844 × 390、3 倍像素、4× MSAA。晴天平均 60.00 → 59.99 FPS，1% low 46.96 → 47.78，P95 19 → 19 ms，P99 21 → 20 ms，最慢 25 → 30 ms。夜雨平均 59.96 → 60.00，1% low 43.18 → 46.49，P95 19 → 19 ms，P99 21 → 21 ms，最慢 102 → 28 ms。超過 50 ms 的幀分別為 0 → 0、3 → 0。每個條件採用一次合格完整圈，不能推斷真機表現或穩定加速。
* 將可玩版本、[賽事布置研究](SPEC.md)、[街角招牌](FASCIA.md)、[光照目標](lighting/SPEC.md)及[發布規格](PAGES.md)分開保存。前後對照使用實際遊戲畫面，未製作影片。
