# 六款原創車嘅排氣聲

喺主機離線執行 C++17。Godot Web 只播放所選車款跟包提供嘅 PCM 循環。聲音隨車包下載，無獨立音訊請求、額外音訊執行緒或 GDExtension。車房顯示選中車款後，沿用原有機制預先讀取相鄰車款嘅車包。

| 車款 | 設計意圖 |
|---|---|
| V8 MUSCLE | 兩邊汽缸交錯，管長同力度有差，低沉不等距脈衝 |
| HYPER GT | 十次點火，兩組接近嘅管路，集中高轉 |
| STREAMLINER | 六次點火，兩組各三個汽缸，較長共鳴 |
| SPORT COUPE | 四缸，兩路較長，起步短促 |
| STREET SEDAN | 四缸，較短管路同明顯中段進氣 |
| AERO POD | 三缸，短共鳴同較粗嘅進氣聲 |

以上係聲音設計，無指定真實引擎、排量或測試車。每個音檔係 24 kHz、16-bit 單聲道。參考轉速 3,000 rpm，四衝程每兩轉循環一次，40 個循環合共 38,400 樣本即 1.6 秒。管路延遲、脈衝強度、進排氣共鳴同週期性噪聲見 [notes.cpp](notes.cpp)。每條聲去除直流偏壓後調整到相近平均能量。手機喇叭同耳機聽感要獨立試聽。

## 重建及核對

先跟 repo 根目錄 AGENTS.md 設好外置暫存，喺 repo 根目錄使用現有 Godot 工具鏈。以下兩個操作按需要揀一個。

- `bash tools/audio/motors/build.sh --check` 只在暫存編譯及合成，讀取現有資源比對。每個 PCM 取樣最多容許一級整數捨入差，另外核對循環、聲道、格式及包大小。
- `bash tools/audio/motors/build.sh --write` 明確要求重建時使用。六份暫存資源全部寫入和讀回成功先複製到 `game/assets/audio/motors/`，會覆蓋六份現有音檔。

[CarFx](../../../game/scripts/physics/car_fx.gd) 沿用低轉錄音、中轉錄音同一個合成聲播放器。六款車按引擎轉速同油門改變排氣聲，GT、TOFU、未知車同缺少專屬資源沿用原聲。唔會改變物理步進或加速。原錄音授權見 [授權清單](../../../licenses/LICENSE_LEDGER.md)。

## 驗收

- [單元測試](../../../tests/unit/test_engine_note.gd) 核對大小、樣本長度、峰值、接點、DC、差異同播放增益。
- [封包檢查](../../../tests/e2e/evolution/engine_packs.py) 參數依次為匯出嘅 Web 資料夾、repo 根目錄、舊版本 BUILD_MANIFEST.json。核對匯出包入面嘅實際資源位元組。
- [行車錄音](../../../tests/e2e/evolution/engines.cjs) 參數為本機 Web 根網址、新錄影目錄、可選車款。每架車使用隔離瀏覽器，保留倒數、升檔、鬆油、制動及整段 Web Audio。
- [混音分析](../../../tests/e2e/evolution/engine_report.py) 參數為舊聲目錄、新聲目錄、新輸出目錄。需要 NumPy、FFmpeg 及完整八車結果。輸出 JSON 同舊新交替試聽檔。讀數包含遊戲實際混音，最強頻率可能來自共用機械聲，唔係汽缸數或好聽程度嘅指標。
