# ADR-ARCH-001：工程架構基線

狀態：Accepted（M0 範圍）· 日期：2026-11-11

## 決定
- Godot 4.7.2-stable（鎖版本，`tools/godot.sh` 強制檢查）、typed GDScript、Compatibility renderer（WebGL 2）、single-thread Web export。
- 分層同依賴方向（上層依賴下層，唔可以反向）：

```
main.gd (boot / wiring)
 ├─ InputAdapter ── TouchState, VehicleInputFrame      (input/)
 ├─ ArcadeCar ───── CarDynamics, CarState, CarSpec     (physics/)   ← 只食 VehicleInputFrame
 ├─ TrackBuilder ── TrackPath ← Trk01.SEGMENTS         (core/, race/, resources/tracks/)
 ├─ ChaseCamera                                        (camera/)
 ├─ Hud, TouchControls                                 (ui/, input/)
 ├─ PerformanceMonitor, CarTelemetry                   (telemetry/)
 └─ WebBridge, BuildInfo                               (core/)
```
- **純邏輯同引擎節點分離**：`CarDynamics`、`TouchState`、`TrackPath`、`VehicleInputFrame` 唔依賴場景樹，可以 headless 單元測試。
- **賽道單一資料來源**：`Trk01.SEGMENTS`（直線 / 圓弧 / 坡度）。路面、護欄、碰撞由 runtime 生成；地形同樹由 `tools/bake_trk01.gd` 離線烘焙，烘焙檔記錄 segments hash，單元測試會檢查有冇過期。
- **Build 可追溯**：`tools/build_web.sh` 寫 `BUILD_MANIFEST.json`（commit、逐檔 SHA256、聚合 SHA256），遊戲 HUD 同 console 顯示 commit。
- 場景以程式建構為主（M0）；M4 引入 Blender 資產時先轉 `.tscn` / `.glb`。

## 後果
- 好處：零外部依賴、測試快（全套 < 1 分鐘）、Web 包細（pck 0.8 MB）。
- 代價：程式化美術有上限；M4 要換真模型。
