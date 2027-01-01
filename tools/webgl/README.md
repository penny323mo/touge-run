# Godot WebGL 匯出範本

只在單執行緒 Web 正式版使用。編輯器、桌面版本和 Web debug 版仍用原裝 Godot 4.7.2。日常匯出可直接用 `tools/build_web.sh release`，毋須安裝編譯器或覆寫個人匯出範本。輸出內的 Godot 版本欄指編輯器。Web runtime 的識別碼為 `4.7.2.stable.touge_webgl`，可用 `python3 -B tools/webgl/verify.py --exported build/web/<檔名不連副檔名>` 核對。

## 改動範圍

[原本的初始化](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/shader_gles3.cpp#L703)會為每種變體建立索引並預先編譯一個預設版本。畫場景物件時，實際所需的光源、反射及陰影組合常常不同。這份修改只略過 Web 的 SceneShaderGLES3 初始預設編譯。每種變體仍有索引。第一次用到任意組合（包括預設）都由[本來的同步編譯及檢查](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/shader_gles3.h#L183)處理。若日後引擎啟用非同步後備或 Web 快取，必須重新審核。這裡無調低畫質、略過連結錯誤或修改遊戲資料。

## 核對來源和重建

- [Godot 源碼封存](https://codeload.github.com/godotengine/godot/tar.gz/ed1daf0bf001b61586d9930840f2f1394092c079)取自 4.7.2，SHA-256 已固定於 [build.sh](build.sh)。以無 Git 記錄的封存建置，避免將本機路徑或工作區狀態編入。唯一改動是 [scene.patch](scene.patch)。
- Apple Silicon，Python 3.11.15，SCons 4.9.1，[emsdk](https://github.com/emscripten-core/emsdk/tree/d49219d03a41cd12f95a33ba84273c20d41fd350) 4.0.11，Emscripten d3432e7a2a6585331c94b041973fb16c9f332ce4，Closure v20240317。使用 Java 21 的 Closure JAR。若 SDK 的可選原生 Closure 套件只有 x86_64，應在獨立 SDK 內停用該套件，讓 CLI 使用 Java。請勿改動共用 SDK。
- 先在另設的建置目錄啟用以上工具鏈。將原始 tar.gz 路徑及一個未存在的建置目錄傳給 `tools/webgl/build.sh`。腳本驗證源碼封存及修改後的單一 cpp 檔，編譯後對照 ZIP 內每個檔名及每個位元組。核對失敗時不會取代已審核的範本。編譯器、壓縮器或主機不同有可能需要另外覆核差異。
- 隨專案附上的 ZIP 依檔名排序，統一時間為 1980-01-01，檔案模式 100644，以 DEFLATE 9 儲存。未修改成員內容。`verify.py` 核對 ZIP 及 patch，並在正式匯出後檢查 JS 及 Wasm。引擎及第三方聲明在 [licenses/godot](../../licenses/godot)，網頁版亦會合併至 CREDITS.txt。
- 回復原裝版測試時，在隔離的工作副本將 `export_presets.cfg` 內的 `custom_template/release` 設為空字串，使用 Godot 原裝 Web 無執行緒範本直接匯出。正式版建置腳本會拒絕意外換了引擎的輸出。
