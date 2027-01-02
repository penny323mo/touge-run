# 尖東行人路面量測

在 repo 根目錄執行，使用 Python 3.9 或以上及系統的 `libzstd`。macOS 缺少該函式庫時可用 `brew install zstd`。全程毋須 Godot、網絡、Python 第三方套件或原始 GIS 檔案。不要加 `-O`，產生器會用斷言驗證輸入。

```sh
python3 -B tools/hk/harbour/walk/generate_paths.py --check
python3 -B tools/hk/harbour/walk/test_paths.py
```

修改控制點或量測程式後，執行 `python3 -B tools/hk/harbour/walk/generate_paths.py` 重建 `game/scripts/core/harbour/walk_paths.gd`，再跑上面兩項檢查。

## 資料與方法

- `routes.csv` 記錄七條線的端點賽道索引、橫向距離及地面材質。賽道里程沿用 `TrackPath.distance_at()` 的 `index × length / (samples.size() − 1)`。48 個 `points.csv` 控制點按水平米數排列。I、J 線沿巴士站之後的行人路，兩端距路線中心分別為 19.45 及 21.65 米。按近路壆的步行線法向投影，兩條線至少相隔 2.19 米，沿路的投影里程約 552 至 572 米。I、J、N 線採用鋪地材質 0，其他四條採用 3。
- 產生器從 `game/resources/trk16.json` 和 `game/assets/models/trk16_terrain.res` 量度。離線測試另讀同目錄下的 `trk16_{street,structures,tunnel,viaduct,district,landmarks,skyline,woods}.res`、行人模型及著色器。地形和道路來源見[行人設計](../../../../docs/specs/hong-kong/HARBOUR_WALK.md)。
- 行人批次依次為 3、5、2 人。海旁兩組同行者分用 I、J 兩線。同行者的步相不同，組與組之間用相同的加減速和停留週期，沿同一條線的最小間距可用起始里程差減去步速乘時間差來證明。其餘五條量測線繼續使用。
- `readmesh.py` 只支援本項目已提交的 Godot 4 壓縮網格和 TreeField 佈局，每檔解壓上限 16 MiB。更改材質、網格格式或 Godot 匯出版本時須重新核對解碼。樹幹、燈柱及龍門架支腳分別用半闊 0.50、0.14、0.34 米的保守方框。其他靜態障礙按身高範圍內的三角形投影計算。
- 每段直線按最多 0.50 米間距預先量度左右各 0.34 米的世界 X、Z 中央差分。七條線的 X 都單調增加，遊戲只需從 X 值算出陣列索引，取兩個相鄰的坡度做線性插值。共 380 個 `Vector2`，每次查詢成本固定，不會載入地形或遍歷三角形。

## 接地方式

`Paths.sample(id, seconds, gait)` 提供直立、未縮放的世界變換。對同一行人調用 `Paths.gradient(id, frame.origin)` 取得世界坡度 `(dy/dx, dy/dz)`。鞋底每個支撐點的目標高度為 `origin.y + slope.dot(Vector2(dx, dz))`，其中 `dx, dz` 是從身體原點到該點的世界偏移。轉身和逆向賽事沿用同一組坡度。

例如局部 XZ 平面的模型可將坡度套用一次到實例變換，保留 Y 軸直立。接觸影亦使用相同的世界坡度，另計防止深度衝突的微小抬升。

```gdscript
var frame := Paths.sample(id, seconds, gait)
var slope := Paths.gradient(id, frame.origin)
var right := frame.basis.x
var back := frame.basis.z
right.y = slope.dot(Vector2(right.x, right.z))
back.y = slope.dot(Vector2(back.x, back.z))
var grounded := Transform3D(Basis(right, frame.basis.y, back), frame.origin)
```

## 數值驗證

`test_paths.py` 先逐字比對生成檔，再用 Python 模擬生成程式的純數值部分，向量和步態緩衝採用 float32。鞋底接觸模型讀取 `pedestrian_mesh.gd` 的鞋底輪廓，按 `pedestrian.gdshader` 的腳跟、全掌、前掌、起停及轉身支撐時段，在 60 Hz 逐點比對實際鋪面。更改鞋子、身體縮放或步姿時，須同步核對 `planted_vertices()`。Godot、GPU 著色器、畫面及真機表現要另外驗收。

|步行方向|支撐點數|水平鞋底最大高度差|套用坡度後最大高度差|套用後 RMS|每格最大水平漂移|
|---|---:|---:|---:|---:|---:|
|去程|60,318|11.951 mm|1.854 mm|0.279 mm|0.060 mm|
|回程|59,464|15.008 mm|1.866 mm|0.298 mm|0.060 mm|

原有 `abs(edge) > .00001` 在起停時讓極小的非零步距回到一般步態。早期六條路徑的版本在去程及回程分別量到 62,418 和 62,530 個支撐點。上表採用目前七條路徑的實測值。改用 `edge != 0.` 後，兩方向的同一支撐點相鄰格水平漂移均低於 0.20 mm。

- 109 段鋪面交集連續覆蓋，路線中心最大分段高度差 1.944 mm。2,312 個採樣位置與材質邊界、賽道邊緣及靜態障礙最小距離分別為 1.405、2.159、1.095 米。測試會從距離扣除半個採樣間隔和浮點餘量。
- 593,012 個陰影採樣點包括每 8 cm 內一次的行人位置、每端 16 個朝向、接觸橢圓的半徑中點及外周、四角、日影 7 個同心圓各 32 點。未加深度偏移時，0.38 × 0.66 米半軸橢圓的平面相對地面為 −2.40 至 +5.04 mm，外框四角 −3.53 至 +6.04 mm，1.05 米半徑日影 −6.12 至 +13.24 mm。負值代表穿地。這些是離散量測值。各組的水平裁剪邊距為 1.10 米。
- 可單獨重跑 `python3 -B tools/hk/harbour/walk/test_paths.py WalkTests.test_planted_soles WalkTests.test_shadow_footprint`。

## 實際渲染檢查

使用圖形工作階段，喺 repo 根目錄設定 `GODOT` 為專案 Godot 可執行檔，按專案規則設定好外置 `TMPDIR`。測試會用遊戲嘅儲存服務，以下每次使用全新隔離目錄。執行前先完成資源匯入，兩個方向分開啟動。只用 headless 讀不到真實 MultiMesh 狀態。

```sh
(
  set -eu
  volume="${TMPDIR:?set an external scratch directory first}"
  volume="${volume%/agent-tmp/TougeRun/*}"
  case "$volume" in /Volumes/*) ;; *) exit 1;; esac
  /sbin/mount | /usr/bin/grep -Fq " on $volume (" || exit 1
  case "$TMPDIR" in "$volume"/agent-tmp/TougeRun/*) ;; *) exit 1;; esac
  for way in fwd rev; do
    profile="$(mktemp -d "$TMPDIR/walk.XXXXXXXX")"
    HOME="$profile" CFFIXED_USER_HOME="$profile" HK_TEST_PROFILE=isolated \
      "$GODOT" --windowed --no-focus --rendering-method gl_compatibility \
      --resolution 1180x544 --audio-driver Dummy --fixed-fps 60 --path . \
      --script tests/integration/run_harbour_walk.gd -- "$way"
  done
)
```

每次應見 `HARBOUR WALK errors 0`，並要檢查 shader 編譯及遊戲錯誤輸出。驗收後清理自己建立嘅隔離目錄。固定時步只用作檢查姿態及計時，效能測試須另開正常速度實跑。
