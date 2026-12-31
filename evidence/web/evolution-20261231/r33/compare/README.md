# 澳門兩車起步對照

[下載影片，18.5 秒，16 MB](https://raw.githubusercontent.com/penny323mo/touge-run/main/evidence/web/evolution-20261231/r33/compare/GT-GP-Guia.mp4)

上半部係紅色 CONCEPT GT，下半部係 GRAND PRIX。兩次由東望洋日間晴天起步格出發，轉向、煞車輔助均為 10。模擬車手全程踩油同轉向，沒有自行輸入煞車。兩車喺 3.4 秒前後已拉開。去到第 14.800 秒，遊戲儀表分別顯示 180 同 320 km/h。下方車手隨即要為前方右彎減速。

原生 Godot Movie Writer 以固定 60 Hz 擷取遊戲主場景，兩車各選 555 個原始畫面，30 fps 同步排列。保留原本嘅計時、車輛、跟車鏡同儀表。聲音先用上方 GT，8.5 秒開始用 0.3 秒淡入下方方程式。兩次都關閉音樂，聲音由遊戲產生。呢段係回放示範，瀏覽器幀率要另行量度。

[逐幀資料](launch.json)　·　[遊戲擷取](../recipe/launch.gd)　·　[同步方法](../recipe/launch.sh)　·　[核對值](SHA256SUMS)
