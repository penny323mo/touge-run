# C1　常盤橋至江戶橋

[下載同步實跑影片](Nihonbashi.mp4)　30 秒，46.3 MB，無聲 H.264。上半是改動前的 [R33](https://github.com/penny323mo/touge-run/tree/5f1cae894e28ed40218c1d45f81bd19a1136f3af)，下半是 [R34](https://github.com/penny323mo/touge-run/tree/073ae1ed691ddd16bd99b620a5493fbeae3e02d1)。[手機拉圖](https://penny323mo.github.io/touge-run/tokyo.html#9020)可分開看原始 PNG。

| 片段 | 遊戲主線里程 | 觀察重點 |
|---|---|---|
| 0–20 秒　日晴 | 8,510.36–9,236.40 m | 約第 3 秒看右邊沿河低欄和圓角玻璃塔。第 14 秒右方露出紅磚低座，前方出現兩線本線指示。 |
| 20–30 秒　雨夜 | 8,942.38–9,284.40 m | 同一段重跑，留意右邊辦公室的橫向窗帶、舊倉庫拱窗和上層退台。 |

使用[追車錄製程式](../../r32/recipe/motion.gd)在兩個乾淨版本分別跑出四段畫面。遊戲以每秒 60 次物理更新推進，每兩次擷取一幀。原生 1280 × 592，渲染比例 1，4× MSAA。[合併程式](../recipe/movie.sh)核實每幀的 SHA-256，並逐對比較里程、物理時刻、速度、車身、相機和視角，才將兩幀直接上下排列。日晴 600 對、雨夜 300 對，四段都沒有撞牆或重設。切換天氣時里程回到 8,942 m。影片是兩段固定時間步長的遊戲比較，不能用作瀏覽器幀率測量或整圈錄影。

[檔案指紋](SHA256SUMS) · [晴天舊](before-clear.json) · [晴天新](after-clear.json) · [雨夜舊](before-rain.json) · [雨夜新](after-rain.json)
