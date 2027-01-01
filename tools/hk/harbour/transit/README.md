# 尖東海旁觀光巴士

場景只在尖東站用到。正向駛過梳士巴利道永安廣場，海旁一側可以見到等候開車嘅雙層觀光巴士。無對手 AI 或碰撞。呢個係封閉路線外嘅比例參照，無使用營辦商商標、活動海報、街景貼圖或外來遊戲模型。

## 路邊位置

[場景規格與原始參考](../../../../docs/specs/hong-kong/HARBOUR_WALK.md)列明目標尺寸及位置，圖層出處見[香港街景資料](../README.md)。第 253 個測線樣本沿海旁方向偏 22.37 米，向西退 2 米，以附近分隔線和路壆調整車頭 0.092 弧度。車身局部正 X 軸朝賽道，正 Z 軸指向車尾，乘客門位於負 X 側。整台車落在護牆外。先用三軸左右六處接地點擬合平面，再將陰影接收面依照實際行人路和車路三角面裁切，抬高 12 毫米避免深度衝突。車身著色器使用場景嘅天色、簷高、光照同燈光資料，車窗內櫳用座椅輪廓同燈帶近似，無鏡面即時渲染。

## 離線重建

從 repo 根目錄使用專案指定嘅 Godot、Python 3.11、NumPy、Shapely 2 同 libzstd。先設定 `GODOT`、外置暫存批次內嘅 `OUT`、原始香港測量工作包下嘅 `SURVEY`。需要 `pavement_hyd.geojson` 同 `markings.geojson`，EPSG 2326。只重建這兩個資源唔需要網絡。

```sh
python3 -B tools/hk/harbour/transit/bake.py "$OUT"
"$GODOT" --headless --path . --script tools/hk/bake.gd -- trk16 "$OUT" sightseeing standing_shadow
python3 -B tools/hk/harbour/transit/test_transit.py "$SURVEY" -v
```

驗收讀返實際資源重新量度位置、尺寸、車門方向、接地、離地、鄰近物件同道路標線。將車身向行車線推 3.75 米，單靠車身至路壆及白線嘅正距離仍能通過，故另按道路白線分割範圍，整車必須位於鄰接海旁行人路嗰邊。樹冠在有圖形輸出嘅整合測試驗收，按模型逐點投影並預留陣風吹動。用隔離測試帳戶執行 `tests/integration/run_harbour_walk.gd` 正向及逆向，詳細設定見[行人測試說明](../walk/README.md)。匯出後跑 `python3 -B tools/hk/twisk/check_pack.py build/web --harbour`，確定尖東模型只入對應選用包。
