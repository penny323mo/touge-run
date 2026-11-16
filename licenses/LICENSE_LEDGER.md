# LICENSE LEDGER

| 項目 | 來源 | 授權 | 隨 build 發佈 | 備註 |
|---|---|---|---|---|
| Godot Engine 4.7.2 + Web export template | github.com/godotengine/godot（官方 release，SHA512 驗證） | MIT（另有第三方元件授權，見 Godot `COPYRIGHT.txt`） | 係（index.wasm / index.js） | 發佈前要喺遊戲內加第三方授權聲明頁（待辦，M5） |
| HUD 字型 | Godot 內置預設字型（Open Sans） | 隨引擎授權（發佈前核實 Godot COPYRIGHT.txt 入面嘅字型條目——**未逐條核實**） | 係 | M3 會換成自選 OFL CJK 字型 |
| 車、賽道、地形網格、shader、HUD | 本 repo 程式生成 | 自製 | 係 | 原創設計，冇用任何車廠標誌或商業遊戲素材 |
| 貼圖 dapple / tuft | `tools/bake_textures.gd` 程序生成 | 自製 | 係 | — |
| 路面貼圖 asphalt_02（diffuse / normal / roughness，1k） | polyhaven.com/a/asphalt_02 | **CC0 1.0** | 係 | 逐檔 URL + SHA256 見 `licenses/polyhaven_manifest.json` |
| 地面貼圖 forrest_ground_01、leafy_grass（diffuse，1k） | polyhaven.com/a/forrest_ground_01、/a/leafy_grass | **CC0 1.0** | 係 | 同上 |
| 主題貼圖 forest_floor、snow_02、asphalt_snow、concrete_pavement（diffuse，1k） | polyhaven.com/a/<名稱> | **CC0 1.0** | 係 | `licenses/polyhaven_manifest.json` |
| 天空 kloofendal_misty_morning_puresky（森林）、kloofendal_overcast_puresky（雪地） | polyhaven.com/a/<名稱> | **CC0 1.0** | 係（縮細到 4096×2048） | 同上 |
| 城市外牆材質 concrete_tile_facade、rectangular_facade_tiles_02、brick_wall_006（diffuse，1k）；黃昏天空 qwantani_dusk_2_puresky | polyhaven.com/a/<名稱> | **CC0 1.0** | 係 | `licenses/polyhaven_manifest.json` |
| 城市建築體量、窗格、招牌 | `facade.gdshader` + `tools/bake_tracks.gd` 程序生成 | 自製 | 係 | — |
| 天空 kloofendal_48d_partly_cloudy_puresky | polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky | **CC0 1.0** | 係（由官方 tonemapped JPG 縮細到 4096×2048） | 同上 |
| 樹木 impostor 卡片（jacaranda_tree、island_tree_02） | polyhaven.com/a/jacaranda_tree、/a/island_tree_02 | **CC0 1.0** | 只發佈由模型渲染出嚟嘅卡片貼圖（`imp_*.png`）；原模型唔發佈 | 原模型放 repo 外 `../_toolchain/assets_src/`；`tools/bake_impostors.gd` 可重現 |
| **車模 "Car Concept"**（`game/assets/models/car_concept.glb`） | github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept（SHA256 `c272098089d78c5cd9fd9f24ff50ee8acf8d932c55f2d55fc10adb6c8998966b`） | **CC BY 4.0** — Eric Chadwick，© 2024 Darmstadt Graphics Group GmbH。**必須署名** | 係 | 虛構概念車（源自 Unity Fan 嘅 CC0 模型）。授權**唔包括** Khronos / 3D Commerce 商標：車牌同輪胎側壁貼圖已喺 runtime 移除、方向盤徽章連內飾一齊隱藏。署名喺暫停畫面同 `CREDITS.txt`。2026-11-11 起發佈嘅 `.glb` 由 `tools/strip_car.gd` 生成，商標貼圖（原檔以發光貼圖印喺卡鉗、倒後鏡、門把、輪圈等）已由檔案剔走；剩低嘅內嵌貼圖只有煞車碟、機械件法線 / ORM、胎紋法線 |
| **車模 SPORT COUPE / HYPER GT / AERO POD（2026-11-16 起）**（`game/assets/models/cars/{coupe,hyper,pod}.scn`） | Unity Fan（Sketchfab「Unity Fan youtube channel」）："FREE Concept Car 040 / 025 / 038 - public domain (CC0)"，sketchfab.com/3d-models/ 9363e93183274ea1bad403ea6fe3ee79、e3a65443d3e44c33b594cec591c01c05、0b4ca2a15ba7478db2a42ac9f0e687bf。由 Penny 登入下載 GLB 交畀 Agent（SHA256 開頭 `c8c13c4b…`、`b6ce298e…`、`64b0d4c8…`） | 作者喺模型說明寫明 **public domain (CC0)**，「can be used by anybody for anything. No attribution required」；Sketchfab 授權欄標示 **Free Standard**（Agent 2026-11-16 用 Sketchfab API 讀取核對，冇另外向作者求證） | 係（`tools/blender/prep_concept_car.py`：轉向、縮放、分拆四輪、減面至約 5–9 萬三角、剔走貼圖；`tools/build_concept_car.gd` 打包、重做材質） | 虛構概念車，冇車廠標誌。作者自己嘅「Unity Fan」立體字（材質 chrome.001）喺 040、038 已剔走；輪胎側壁貼圖冇用。原檔放 repo 外 `../_toolchain/assets_src/cars/unityfan/`。CONCEPT GT 嘅原型亦係同一作者嘅 004 |
| **車模 TRACK RACER**（`game/assets/models/cars/racer.scn`、`racer_albedo.jpg`） | 車身：Penny 2026-11-16 提供嘅 `sports_car_3d_model.glb`（檔內 generator 標示 **Tripo**，即 AI 生成；SHA256 開頭 `a2c33eea…`）；車輪：上面 HYPER GT（Unity Fan 025）嘅車輪 | 車身：**未確認**——Tripo 生成物嘅使用條款視乎 Penny 嘅 Tripo 帳戶方案，Agent 冇資料核對；車輪 CC0 | 係（`tools/blender/prep_tripo_car.py`：轉向、縮放、用布林割走黐住車身嘅舊車輪、貼圖縮到 1024；`tools/build_concept_car.gd` 打包） | 原檔係單一網格，四輪同車身連埋，轉唔到，所以換上獨立車輪。**外形近似現實中嘅 GT 賽車，冇標誌；公開發佈前請 Penny 確認 Tripo 條款同外形相似度可以接受** |
| **車模 (舊版 SPORT COUPE) / STREET SEDAN / V8 MUSCLE**（`game/assets/models/cars/{coupe,sedan,muscle}.scn`） | Quaternius，經 poly.pizza 下載：/m/1mkmFkAz5v（"Sports Car"，SHA256 `bbb1c718…`）、/m/OyqKvX9xNh（"Sports Car"，`2878182e…`）、/m/Gzj704DXdr（"Sports Car"，`e802a66e…`） | **CC0 1.0**（poly.pizza 模型頁標示 Public Domain / CC0；Agent 2026-11-11 讀頁面核對，冇另外向作者求證） | 係（由 `tools/prep_cars.gd` 轉換：轉向、縮放、收窄 7%、拆開車輪、平滑法線、重做材質） | 低面數（3–6 千三角）、通用造型、冇品牌標誌。原檔放 repo 外 `../_toolchain/assets_src/cars/` |
| **車模 TOFU HATCH**（`game/assets/models/cars/liftback.scn`） | 車身：用 Blender 5.3.0 腳本建模（`tools/blender/build_liftback.py`：截面放樣 + 細分曲面 + 布林切輪拱 + 倒角配件），`tools/build_liftback.gd` 打包（自製）；車輪：Quaternius "Car"（poly.pizza /m/unqqkULtRU）嘅車輪，經 `hatch.scn` 取用 | 車身自製；車輪 **CC0 1.0**（模型頁標示 "Public Domain (CC0)"；Agent 2026-11-13 讀頁面核對，冇另外向作者求證） | 係 | 車身係通用嘅八十年代方正三門掀背造型（長平車頭、斜尾窗、方輪拱），**唔係任何車廠車款嘅複製**，冇品牌標誌。**致敬設計**：白 / 黑雙色同車門「山道豆腐店（自家用）」向山道豆腐店送貨題材致敬；店名自創，**冇用任何現有作品嘅車廠名、型號（例如 AE86）、角色名或店名（例如藤原豆腐店）、標誌或貼圖**。`hatch.scn`（Quaternius 成架車）仍然喺 repo，只作車輪來源 |
| 視覺參考 | Penny 提供嘅遊戲截圖 | 只作風格參考 | 否 | 冇複製其素材、HUD 圖像、賽道或車款 |
| 音效（engine / skid / wind / impact / beep / go）同背景音樂（music） | `tools/bake_audio.gd` 程式合成（諧波 + 濾波噪聲；音樂係為本遊戲寫嘅 150 BPM 循環） | 自製 | 係 | 冇用任何錄音、取樣或第三方音訊 |
| **UI 字型 Noto Sans TC**（`game/assets/fonts/ui_tc.ttf`） | github.com/google/fonts/tree/main/ofl/notosanstc（可變字型，2026-11-12 下載） | **SIL Open Font License 1.1**（© 2014-2021 Adobe，Reserved Font Name 'Source'） | 係（由 `tools/subset_font.sh` 定為 wght 600 並裁剪到 ASCII + 介面用到嘅漢字，約 106 KB） | 授權全文 `licenses/OFL-NotoSansTC.txt`。OFL 容許修改同隨軟件發佈；裁剪版冇用 Reserved Font Name 做字型檔名 |
| 賽道 TRK-05 夕陽髮夾 / TRK-06 海岸公路 / TRK-07 午夜山道（路線、地形、海面、積水、白煙 / 火花 / 落雪 / 風線等特效） | `track_catalog.gd` 路線定義 + `tools/bake_tracks.gd` 程序生成；`sea.gdshader`、`road.gdshader`、`smoke.gdshader` 自寫 | 自製 | 係 | 冇新增第三方素材：三條賽道沿用已記錄嘅 Poly Haven 貼圖 / 天空（夕陽同夜間用 qwantani_dusk_2_puresky）。2026-11-13 核對：`game/assets/textures/ph/` 全部 18 個檔案都對得返 `polyhaven_manifest.json` |

冇使用任何《頭文字D》素材。

Poly Haven 授權頁：https://polyhaven.com/license（CC0：可商用、毋須署名）。授權以該頁為準；Agent 於 2026-11-11 經 API 下載，**冇另外人手核對每個資產頁嘅授權標示**。
