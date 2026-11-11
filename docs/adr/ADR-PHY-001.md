# ADR-PHY-001：車輛物理架構

狀態：**Proposed（未最終）** · 日期：2026-11-11
最終決定條件：Penny 真機試車認可手感（AC-015）＋實驗 v3 補齊下面列明嘅缺口。

## 候選
| | 方案 | 實作 |
|---|---|---|
| A | CharacterBody3D + 自訂純函數 `CarDynamics` | `game/scripts/physics/`（現行） |
| B | RigidBody3D + 4 條 raycast 懸掛 + 自訂線性輪胎模型 | `tests/experiments/rigid_car_proto.gd`（原型） |
| C | 內置 VehicleBody3D | `tests/experiments/vehicle_body_proto.gd`（原型） |

## 實驗（B02）
`tests/experiments/phy001_compare.gd`：同一測試場、同一輸入劇本、同一 CarSpec 數值（可對應嘅部分）。
原始數據：`evidence/b02/phy001_compare.json`（v2）；v1 因劇本瑕疵作廢，留檔 `phy001_compare_v1_flawed.json`。

| 項目 | A | B | C |
|---|---|---|---|
| 80 km/h 滿舵 5 s | slip 2.4°，穩定 | slip 1.4°，穩定 | **翻車**（tilt 179.7°） |
| 漂移劇本（手煞起漂→保持→反軚→回正） | 最大 slip 26.8°，回正，尾速 111 km/h | **spin 180°**，未回正 | slip 38°，但**翻車** |
| 同一劇本 30 Hz vs 60 Hz 終點差 | 1.18 m | 0.11 m | **16.04 m** |
| 7° 上落坡 | 過，0 幀騰空 | 過，0 幀騰空 | 過，76 幀騰空 |
| 撞牆（~50 km/h 正撞）| 冇穿牆、冇彈飛、可倒車 | 同左 | 同左 |
| 引擎專屬 workaround | 3 個（D-012、D-013） | 0 | 0 |

## 解讀（只講數據撐得住嘅）
- C 用「合理但未精調」參數時會翻車，而且對 tick 率敏感。要達到街機手感需要大量調參同防翻措施；`VehicleBody3D` 可調自由度有限。
- B 物理最「真」，tick 穩定，但可控漂移要自己寫完整輪胎模型（今次線性模型一拉手煞就 spin）。成本最高。
- A 漂移行為由狀態機直接設計，可控、可預測、tick 收斂；代價係地面貼合要自己處理（已解決，有測試覆蓋）。

## 實驗限制（未解決，唔可以當最終證據）
1. B、C 嘅驅動力冇同 A 對齊（0–100 km/h：A 5.0 s、B 8 s 內未到、C 2.7 s）。屬定性比較。
2. B、C 只係「合理參數」原型，冇做過調校；A 做過。對 B、C 唔公平。
3. 性能：headless 下三者每 tick 成本都低過量度解像度；**Web / iPhone 性能未量度（NOT_RUN）**。
4. 手感係主觀嘅——未有人手試車。

## 建議
暫時沿用 A 繼續 M1。`CarDynamics` 同 body host 分離，日後要換 B 只需換 host，輸入契約同測試劇本唔使改。
