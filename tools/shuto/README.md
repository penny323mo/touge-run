# 東京 C1　離線重建

遊戲直接載入已烘焙的 TRK-18。以下用於覆核隨庫附帶的工程資料。遊戲不會下載城市模型或地圖。從 [路線規格](../../docs/specs/shuto/PLAYABLE.md) 可查到實景參考、建模範圍及偏差。

## 從空目錄核對

在本機外置碟工作區，使用 Godot 4.7.2、clang++（C++17）及可讀取下列套件的 Python。工具鏈可用 `PYTHON` 和 `GODOT` 的絕對路徑指定。從 repo 根目錄執行以下指令。

```sh
bash tools/shuto/check.sh
```

檢查器先確認 Ext 掛載，然後在外置碟建立獨立的專案及使用者目錄。既有遊戲資源保留在原位，重建副本在檢查結束後清理。源資料下載工具只供另行更新版本，這次檢查全程使用庫內資料。

| 輸入或步驟 | 核對內容 |
|---|---|
| [平面](../../docs/specs/shuto/ALIGNMENT.md) 及 [高程](../../docs/specs/shuto/ELEVATION.md) | 平面接駁、橋面和隧道分層，輸出路徑逐 byte 核對 trk18.json |
| [城市](../../docs/specs/shuto/ARCHITECTURE.md) 和 [橋構](structures/SPEC.md) | 建物輪廓、樹木、擋牆與駕駛空間相交檢查 |
| [方向標示](../../docs/specs/shuto/GUIDANCE.md) | 正反向牌架、圖集、視線及淨高 |
| road/batches.py 及 tools/hk/bake.gd | 在副本生成十份資源。逐個網格比較頂點、法線、顏色、UV 和索引，另核對樹木位置與燈色、牌面像素 |
| tools/sunlight 及 road/reflections.cpp | 晨、午、暮三份路面日照，四種車漆反射和街區遮光圖。使用同一組網格重新計算 |

驗證環境使用 Python 3.11、NumPy 2.4.6、SciPy 1.17.1、Shapely 2.2.0、pyproj 3.7.2、Pillow 13.0.0（FreeType 2.14.3）、mapbox-vector-tile 2.3.0 及 requests。字型子集隨庫提供，字型和來源換版都可能改變像素結果。

## 駕駛覆核

另外用獨立的 HOME、CFFIXED_USER_HOME 及 `SHUTO_TEST_PROFILE=isolated` 執行 `./tools/godot.sh --headless --fixed-fps 60 --script res://tests/integration/run_shuto.gd`。預設以紅 GT 跑兩個方向。附加 `-- rain car=tofu` 會用夜雨檢查隧道、橋下及重新落雨的位置。附加 `-- scenery dawn` 或 `-- scenery dusk` 只檢查場景綁定。

完整圈速、網頁啟動、畫質和幀時間另以[實際場景](../../evidence/web/evolution-20261231/r32/)驗證。重建一致不代表街道每處細節都符合現況。
