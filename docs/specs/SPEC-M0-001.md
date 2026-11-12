# SPEC-M0-001：Web / iPhone 可行性 Demo

版本 1.1 · 2026-11-11 · 狀態：IMPLEMENTED / TESTED_LOCAL / WEB_EXPORTED · **DEVICE_UNVERIFIED**
v1.1 變更：場景由方塊測試場升級為 TRK-01 山路同程序化車模（Penny 回饋「太簡單」；亦令性能量度有代表性）。

> **2026-11-12 註**：本規格只描述 M0（可行性 Demo）當時嘅範圍，保留作歷史紀錄。之後已經做咗比賽流程、選單、四條賽道、四架車、音效 / 音樂、甩尾計分同幽靈車——現況見 `docs/STATUS.md`，測試現況見 `docs/TEST_MATRIX.md`。M0-5 / M0-6（iPhone Gate）只有 2026-11-11 一次真機回報（選單同行車正常、畫面顯示 FPS 60），未做 120 s 正式量度。漂移已改為街機式自動甩尾，第 5 節嘅狀態機觸發條件以 `car_dynamics.gd` 檔頭為準。

## 1. 目的
證明 Godot 4.7.2 3D Web build 可以喺 iPhone Safari 橫向顯示、多指操作、復位，並量度 FPS。

## 2. 範圍
包含：一架可駕駛車、TRK-01 山路（視覺首版）、追尾鏡頭、鍵盤 + 觸控、復位、暫停、FPS 量度、Web export、build manifest。
唔包含：比賽流程 / 計時 / 檢查點（M2）、音效（M4）、主選單、繁中字型（M3）。

## 3. 驗收（M0 Gate）
| ID | 條件 | 層級 |
|---|---|---|
| M0-1 | Web build 喺桌面瀏覽器載入，冇 console error，WebGL 2 | T4 |
| M0-2 | 鍵盤可以加速、轉向、煞車、漂移、復位、暫停 | T4 |
| M0-3 | 觸控多指組合（油+左/右、油+轉向+漂移、煞+轉向）同時生效 | T1 邏輯 + T4 CDP + **T5 真機** |
| M0-4 | 失焦 / 切 App / touchcancel 後油門唔會卡住 | T1 + T4 + **T5** |
| M0-5 | iPhone Safari 橫向可顯示、可操作、可復位 | **T5（Gate，唔可以由桌面代替）** |
| M0-6 | iPhone 120 s 中位數 FPS ≥ 30、p95 ≤ 50 ms | **T5** |
| M0-7 | Build 可追溯到 commit + SHA256 | T3 |

## 4. 輸入契約
`VehicleInputFrame`：steer −1..1（+ = 右）、throttle 0..1、brake 0..1、drift bool、reset / pause（邊沿）、frame_id（遞增）。非法值（NaN / 越界）由 `sanitized()` 夾返。
`TouchState`：每隻手指（index）最多揸一個掣；滑去另一個掣會轉移；滑出（超過 36 px 容差）即放；RESET / PAUSE 只喺落指觸發；`clear_all()` 喺失焦 / 隱藏 / 轉向時調用。

## 5. 車輛模型（CarDynamics）
見 `game/scripts/physics/car_dynamics.gd` 檔頭。參數全部喺 `CarSpec`（`game/resources/cars/proto_a.tres`）。
漂移狀態機：GRIP → INITIATING（手煞 + 轉向 + 車速 > 40 km/h）→ DRIFTING（slip ≥ 8°）→ RECOVERY（slip < 4° 持續 0.25 s）→ GRIP。
防 spin：slip 接近 50° 時抓地力回升、yaw rate 上限 2.6 rad/s。

## 6. 已知限制
見 `docs/STATUS.md` Known Issues。
