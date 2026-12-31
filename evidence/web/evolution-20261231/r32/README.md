# R32 · 東京首都高都心環狀線 C1

[日晴試駕](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-18&car=gt&time=day&weather=clear&v=b84efc53) · [雨夜試駕](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-18&car=gt&time=night&weather=rain&v=b84efc53) · [手機左右拉動比較](https://penny323mo.github.io/touge-run/tokyo.html#8844) · [下載 20 秒實跑對照片](compare/C1-GT.mp4)

## 這一圈可以玩甚麼

遊戲原始碼 [b84efc53](https://github.com/penny323mo/touge-run/commit/b84efc53495abd8ccba11d46c7faeddb45ac4a02)，發布包 [0.1.0-m0+b84efc53](test/final-build.json)。上一版 eab29f15 的特別路線為澳門、尖東及荃錦公路。東京是本輪新增的第四條。網頁連結會跟隨網站最新版本。下列版本編號及錄影用來確認當時的狀態。

由浜崎橋附近起步，右邊可見東京鐵塔。途經雙層高架、霞關隧道、竹橋、江戶橋並進入銀座下沉路段，經汐留回到起點。可以改時間、天氣、方向和車款。反向是封路賽同一路面逆走。支線並無開放，沒有另建真實內回線。

- [橫向路線與高程](../../../../docs/specs/shuto/ELEVATION.md)由 6,923 個獨立位置和一個重複起點構成。平面 13,846.59 米，高差約 36.5 米。5,049 個點有航空雷射路面回波，佔 72.93%。隧道及受遮擋位置按約束補足。[遊戲路寬](../../../../docs/specs/shuto/ALIGNMENT.md) 7.50 至 12.35 米，無法視作逐米實測。
- [樓宇及地標重建](../../../../docs/specs/shuto/ARCHITECTURE.md)採用東京都 PLATEAU 城市模型。有 2,877 棟街區建築、31 處重點建築和 1,997 棟遠景，三層共 404,933 個三角面。另有 4,104 棵樹。照片、營運方實拍及[實景研究](../../../../docs/specs/shuto/PLAYABLE.md)用於核對位置、路序和材質。車窗、店面及高架周邊的細部是設計重建。未驗證逐棟還原。
- [幾何驗證](test/geometry.log)覆核 13,848 段兩側護欄和 5.2 米淨空。[兩方向指示](test/guidance.json)各有 12 個頂架和 378 個箭嘴。彎向按駕駛方向重建。曾發現[箭嘴連續性檢查失敗](test/red-board.log)，[修正後重跑](test/boards-check.log)。可見射線代表有視線通到牌面，不能證明每個速度都可讀到小字。

## 先看畫面

兩個對照版本均為實際 Godot 遊戲。東京此前尚未公開。G0 至 G4 是同一賽道的五個開發階段，G2 已包含路牌和初步遮擋。影片用 G2 與發布原始碼，靜圖則按問題選用不同基準。

| 位置 | 之前 | 之後 | 觀察 |
|---|---|---|---|
| 芝公園 835 m，夜雨 | [G1](views/g1/TRK-18-night-rain-fwd-835.png) | [G4](views/g4/TRK-18-night-rain-fwd-835.png) | 燈照落樹冠。東京鐵塔下方原本一片全黑的樹，現在可分出輪廓。 |
| 一之橋 1,620 m，日晴 | [G0](views/g0/TRK-18-day-clear-fwd-1620.png) | [G4](views/g4/TRK-18-day-clear-fwd-1620.png) | 後窗和車漆採用上蓋遮擋，保留側面天光。 |
| 江戶橋 8,844 m，日晴 | [G0](views/g0/TRK-18-day-clear-fwd-8844.png) | [G4](views/g4/TRK-18-day-clear-fwd-8844.png) | 觀察左側樓面受遮蔭、右側橋墩與前方綠色牌面。 |
| 江戶橋 9,290 m，日晴 | [G2](views/g2/TRK-18-day-clear-fwd-9290.png) | [G4](views/g4/TRK-18-day-clear-fwd-9290.png) | 陽光下的箭嘴可見接縫，紅色沒有消失。 |
| 銀座 10,445 m，日晴 | [G0](views/g0/TRK-18-day-clear-fwd-10445.png) | [G4](views/g4/TRK-18-day-clear-fwd-10445.png) | 修正誤用上層橋面高度的下沉路牆頂。 |
| 采女橋 11,465 m，日晴 | [G0](views/g0/TRK-18-day-clear-fwd-11465.png) | [G4](views/g4/TRK-18-day-clear-fwd-11465.png) | 路面防滑色帶、擋土牆及轉向標記。 |
| 12,020 m，隧道 | [G3](views/g3/TRK-18-day-clear-fwd-12020.png) | [G4](views/g4/TRK-18-day-clear-fwd-12020.png) | 第一次壓低高光後，暗處的箭嘴亦失去顏色。這次分開處理反射。 |
| 浜崎橋前 12,590 m，夜雨 | [G0](views/g0/TRK-18-night-rain-fwd-12590.png) | [G4](views/g4/TRK-18-night-rain-fwd-12590.png) | 對照前方預告牌白字、綠底和暗角。 |

[影片](compare/C1-GT.mp4)上半 G2，下半發布副本。0–5 秒東京鐵塔旁夜雨，5–10 秒隧道，10–15 秒江戶橋樓影，15–20 秒出彎標記。保留遊戲的輔助線，關掉 HUD。固定 60 Hz 從起點行駛，每兩個物理步擷取一格，只輸出這四段。兩次錄影均用 GT，無接觸或重置。[採集](recipe/motion.gd)及[拼合](recipe/compare.sh)核對 600 對影格的原始 PNG 雜湊、車位、鏡頭變換、視野、速度和時步。影片為 1280 × 1184、30 FPS、無聲 H.264。沒有用錄影幀率推算實時效能。原圖序列在核對後清除，保留每格資料及[影片校驗碼](compare/SHA256SUMS)。

[53 張原圖及相機記錄](views/)為 1584 × 732、原比例、4× MSAA。定點圖使用實際場景及追車鏡頭，並非每張都有五個版本。[圖像檢查](test/appearance.json)用相同區域及 8-bit sRGB 閾值，以下數字只描述選定位置。

- 6,390 米夜雨樹影過黑像素由 84.57% 降至 4.24%，835 米由 95.08% 降至 0.92%。有 199 棵路邊樹接收超過 5% 的額外街燈照明。
- 9,290 米箭嘴接近全白的比例由 35.25% 降至 0%，紅色比例由 36.74% 變成 36.39%。12,020 米反例中 G3 的紅色佔比為零，G4 回復到 17.07%。
- [牌面對比](test/signs.json)使用線性亮度的 (P90 + 0.05) / (P10 + 0.05)。江戶橋及浜崎橋由 G0 日晴 2.77、2.14 提升到 G4 的 6.43、8.88。夜雨由 1.35、1.35 升至 6.09、5.99。這項數字不能代表文字辨識率。
- [日照驗證](test/atlas-check.log)用 913,211 面場景建立 1856 × 1984 遮蔽圖。2.75 米格距與額外幾何抽查的陰影分類吻合率，日間 88.12%，其餘兩個太陽方向約 93.30%。小天台、細柱和斜角仍可有錯判。實際太陽位置及現場亮度未經測量。

## 載入及恢復

相同 G4 美術及相同分包，以 64 KiB 和 512 KiB 單次讀取上限作比較。在 Web 上只改動已知長度達 1 MiB 的內容包。[設計與依據](../../../../docs/specs/shuto/STARTUP.md)及[原始數據](loading/)可供核對。在本機 HTTP 上逐次開新頁。每組的 n 是每個版本的有效次數。測量從引擎就緒至內容包掛載，以及打開頁面至進入可駕駛狀態的中位秒數。

| 瀏覽器及賽道 | n | 分包 64 KiB → 512 KiB | 開頁至可駕駛 64 KiB → 512 KiB |
|---|---:|---:|---:|
| WebKit 東京 | 3 | 8.724 → 1.369 | 16.841 → 8.056 |
| WebKit 澳門 | 1 | 8.233 → 1.307 | 15.300 → 8.461 |
| Chromium 東京 | 3 | 8.877 → 5.897 | 15.670 → 13.170 |
| Chromium 澳門 | 3 | 8.462 → 5.434 | 15.292 → 12.676 |

[載入核對程式](recipe/loading.py)逐一核對分包雜湊、大小、掛載、遊戲版本、車款、網址、畫質和入場車速。[一個網址](loading/paired/base-18-clear-2.json)把重複次數填入車款欄，保留記錄但不計入比較。Chromium 先開 512 KiB 的第一輪，東京預熱要 14.909 秒，總共 25.636 秒，反而比接着開的 64 KiB 慢。再調轉順序，64 KiB 首次預熱要 11.308 秒。全部有效樣本均有計入。[中位數](test/loading.json)顯示兩邊分包階段改善，但每次首次預熱和公網速度未必相同。

[發布分包](test/packs.json)把東京 18 個項目獨立裝入 28,684,588 bytes 的賽道包，比 G2 增加 2,150,684 bytes。四條特別路線均可從首頁[直接開入](local-launch/special_launch/)，使用模擬觸控[行車和重試](local-launch/touch/)。[錯誤處理](local-launch/course_recovery/)刻意在本機攔截 503 和截短分包，檢查拒絕後重新入場及取消返回選單。另有[傳輸格式測試](test/pages-packs.log)。[手機比較頁](local-launch/tokyo_stills/)在 WebKit 及 Chromium 讀回 14 張遊戲原圖，實驗手機尺寸及重試。

## 整圈驗證

[重建摘要](test/rebuild.log)包括水平線、縱斷面、建築與道路、方向告示、四個時段地影和日照圖的覆核。[回歸](test/regression.log)採用 G4 階段的遊戲和測試。另從實際發布的乾淨 Git 副本重跑[原生完整圈](test/release-native.log)，沒有跳段。GT 日晴正反向 374.633、374.649 秒。豆腐車夜雨正反向 380.466、380.399 秒。四圈均有兩個中途分段、有效完賽、零撞欄、零重置。兩個雨圈在六條隧道及 21 處橋底逐段核對，沒有記錄到遮雨失誤。[四時段雙向照明](test/lights.log)另作場景檢查。

瀏覽器測量從 GO 至完賽。WebKit 27.2，844 × 390、DPR 3、畫布 2532 × 1170，4× MSAA、渲染比例 1，FX 開、額外陰影及泛光關。每場均為 GT，遊戲正常時間，使用測試車手及關閉幽靈的網址。這種自動駕駛刻意不列入個人紀錄，與原生有效圈分開。畫質不得在圈內下降。每組各一圈，保留每個畫格間隔和主機每秒取樣。最慢 1% 以最慢一百分之一畫格的平均時間換算。這是瀏覽器回呼間隔，沒有量度面板實際掃描。

兩組使用相同的 Mac、瀏覽器、畫質、時間、方向、車款及路線，依次跑三個情境。G2 是未上線的中期開發版，使用 release 匯出模式。發布版同時有 G4 美術及載入修改。單一差異的啟動實驗見上方。不可將以下差異全部歸因於幾何或光影。

| WebKit 整圈 | 平均 FPS | 最慢 1% FPS | P95 ms | P99 ms | 最長 ms | >50 ms 次數 |
|---|---:|---:|---:|---:|---:|---:|
| 日晴 G2 | 59.97 | 42.18 | 21 | 22 | 160 | 1 |
| 日晴 發布 | 59.96 | 42.12 | 21 | 22 | 202 | 2 |
| 夜雨 G2 | 60.00 | 43.54 | 21 | 22 | 32 | 0 |
| 夜雨 發布 | 60.00 | 43.95 | 21 | 22 | 32 | 0 |
| 反向日晴 G2 | 59.95 | 41.37 | 21 | 22 | 181 | 5 |
| 反向日晴 發布 | 59.97 | 42.63 | 21 | 22 | 135 | 2 |

| 超過 50 ms 的紀錄 | 持續 ms | 正向樁號約 km | 進度 | 前後 750 ms 的編譯、連結和紋理上載呼叫 |
|---|---:|---:|---:|---:|
| G2 日晴 | 160 | 8.92 | 64.42% | 0 |
| 發布 日晴 | 202 | 1.31 | 9.49% | 0 |
| 發布 日晴 | 119 | 8.77 | 63.32% | 0 |
| G2 反向日晴 | 64 | 8.47 | 38.81% | 0 |
| G2 反向日晴 | 181 | 5.42 | 60.86% | 0 |
| G2 反向日晴 | 63 | 3.32 | 76.01% | 0 |
| G2 反向日晴 | 60 | 2.63 | 80.99% | 0 |
| G2 反向日晴 | 54 | 2.62 | 81.09% | 0 |
| 發布 反向日晴 | 95 | 8.98 | 35.12% | 0 |
| 發布 反向日晴 | 135 | 5.11 | 63.06% | 0 |

兩組的每方向只有一圈。反向日晴 G2 的全機平均忙碌率約 41.85%，發布測試為 69.46%，當中 193 個取樣忙碌率高於九成。應視為主機負荷有差異的觀察值。正向日晴則為 51.84% 和 43.70%，夜雨為 46.87% 和 57.46%。原始記錄涵蓋全部時間。

[重算結果與各次異常](test/laps.json)及[所有逐幀紀錄](pace/)保留了超過 50 ms 的回呼和相鄰時間的主機負荷。樁號按遊戲進度估算，反向按同一個地點換算。G2 反向有約 703.62 MiB 的主機交換檔寫出。這是全機狀態，不能歸因於遊戲本身。沒有 GPU 命令時間、作業系統排程及實體屏幕呈現記錄，無法從這組資料確定停頓根因。日晴兩版都在江戶橋附近出現過長幀，夜雨兩版均無超過 50 ms 的回呼。後續以固定起步條件及同區間再驗。

## 重驗與交付邊界

以下以已遵守 AGENTS.md 的外置批次環境執行，圖像統計需要 NumPy 與 Pillow。從倉庫根目錄執行。重算使用儲存的原圖和逐幀數據，不能代替在另一台裝置重跑。

```bash
R=evidence/web/evolution-20261231/r32
python3 -B "$R/recipe/loading.py"
python3 -B "$R/recipe/results.py"
python3 -B "$R/recipe/appearance.py" | cmp - "$R/test/appearance.json"
python3 -B "$R/recipe/signs.py" "$R"/views/{g0,g2,g4} | cmp - "$R/test/signs.json"
(cd "$R/compare" && shasum -a 256 -c SHA256SUMS)
```

| 項目 | 結論 |
|---|---|
| ROUND · CURRENT PHASE · VERSION | R32，遊戲匯出與發布前檢查，b84efc53。正式網址另按公開清單、分包及舊頁切換覆核。 |
| OBJECTIVE · ACTUAL IMPROVEMENTS | 新增完整 C1，兩向可選，四個時間段。修正高架遮擋、街燈、隧道指示及過曝，減少本機內容掛載時間。 |
| BEFORE / AFTER EVIDENCE | 原圖、影片、微調失敗的 G3、啟動及三組整圈的比較見上。 |
| TEST RESULTS · PERFORMANCE COMPARISON | 四個原生圈、三個正式匯出瀏覽器圈、拒絕殘包和重試均達到所列檢查。沒有以停用效果或降低取樣換取畫格門檻。沒有證據可宣稱整體 FPS 提升。 |
| QUALITY SCORE CHANGES | UNVERIFIED。沒有新一輪玩家盲評，亦沒有 GT7 或 Forza 同條件測試。 |
| REGRESSIONS · REMAINING ISSUES | 晴天最長一格由 160 增至 202 ms。樓宇窗帶仍有重複感。實體 iPhone 的散熱、持續幀率、觸控延時及真人上手仍未量度。 |
| NEXT PRIORITY | 直路、髮夾彎和高速轉向在不同車種下的表現，另核對江戶橋樓面及長幀。 |
| VERDICT | PARTIAL PASS。本輪本機發布條件通過。整體畫質和裝置驗收仍然開放。跨部件整合及最終發布檢查為 SELF-REVIEW。 |

## R32 公開頁覆核

[部署工作](https://github.com/penny323mo/touge-run/actions/runs/52985450920)在 2026-12-31 14:54:46 UTC 完成。切換時 [main 為 b51e464，gh-pages 為 0299993](pages/remote-refs.txt)。[網站清單](pages/manifest.json)的遊戲原始碼是 b84efc53。連同清單及校驗檔在內，[448 個公開 HTTP 回應](pages/http.json)全部與部署檔一致。另有一個只在儲存庫內使用的 .nojekyll。錄影亦從 GitHub 下載，與本機 SHA-256 相同。

[舊頁在切換後入場](pages/handoff/handoff.json)成功，澳門 44.05 km/h。新頁面以 WebKit 模擬觸控，分別開入[東京 44.40](pages/special_launch/tokyo-moving.png)、[尖東 43.98](pages/special_launch/harbour-moving.png)、[荃錦 42.15](pages/special_launch/twisk-moving.png)及[澳門 44.05 km/h](pages/special_launch/macau-moving.png)。各有六個[觸控事件](pages/touch/)。東京比較頁在 [WebKit](pages/tokyo_stills/webkit.json) 和 [Chromium](pages/tokyo_stills/chromium.json) 均成功讀取 14 張遊戲畫面。這次公開頁驗收的範圍是啟動、初段駕駛、操作及圖片讀回，整圈量度另見本機測試。
