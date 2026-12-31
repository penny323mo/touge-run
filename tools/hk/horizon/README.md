# TRK-16 維港遠景及紅磡繞道

[驗收規格](SPEC.md) · [尖東踏查](../../../docs/specs/hong-kong/HARBOUR_FIELD.md)

## 測繪依據

原始空間資料由香港特別行政區政府地政總署、運輸署及路政署透過空間數據共享平台發布。資料及其副本嘅知識產權屬政府及有關機構，詳見[使用條款](https://portal.csdi.gov.hk/csdi-webpage/doc/TNC)。離線生成遊戲幾何，冇使用原圖、實景攝影或其他遊戲模型。

- [建築物](https://portal.csdi.gov.hk/csdi-webpage/dataset/landsd_rcd_1637211194312_35158)以香港 1980 方格查詢。按沿路視角及遮擋程度從 9,255 筆紀錄揀出 2,132 個輪廓，排除近景重複建築 ID。基座向下延伸至簡化地形下。窗牆配色及夜燈屬遊戲演繹。
- [無紋理三維模型](https://data.gov.hk/en-data/dataset/hk-landsd-openmap-3d-visualisation-map-non-textured-models)提供十三個重點地標嘅原始座標及屋頂，包括會展、中環、灣仔、西九及紅磡。保留三維模型嘅天線高度，可能同建築物圖層嘅屋頂標高不同。39 次車高投影嘅上輪廓交並比最低 98.465%，最高點偏差最大 0.581 米。呢個數字只比較精簡前後幾何，未計遮擋或手機畫面。
- [地政總署 5 米數碼地形模型](https://data.gov.hk/en-data/dataset/hk-landsd-openmap-5m-grid-dtm)包括樹冠、天橋等非地面資訊。沿岸、山脊同斜坡加密取樣。近景由街道模型負責，海面另建於 1.27 mPD。
- [紅磡繞道](https://www.hyd.gov.hk/en/road_and_railway/road_network/kowloon.html)主體對應運輸署 20956、20958，梳士巴利道支橋對應 31437、31440，南端按 13381 路形及地政總署地形網重建接地斜坡。海旁[行人天橋 J](https://www.aud.gov.hk/pdf_e/e54ch03.pdf#page=19)沿繞道海側，立體行人線 478501 對應中段。三段保留兩處共用接縫，排除五座已有行人橋及海底隧道。未沿隱蔽遠端延伸至整個紅磡道路網。

## 重建同核對

喺 repo 根目錄按 AGENTS.md 設好外置批次環境。B 指向已備妥港線勘查資料嘅外置批次，HP 係 Python 3.11，測試版本為 NumPy 2.4.6、Shapely 2.2.0、GEOS 3.14.1、Requests 2.34.2。

```zsh
base="$B/hk-build"
raw="$base/horizon-inputs"
road="$base/road/trk16.csv"
study="$B/harbour-study"
out=$(mktemp -d "$base/horizon-check.XXXXXXXX")
export TMPDIR="$out"
"$HP" -B -m tools.hk.horizon.build "$road" "$study/survey/buildings.geojson" \
  "$raw/buildings.json" "$raw/roofs" "$B/hk-compare/dtm.zip" "$out"
"$HP" -B -m tools.hk.horizon.verify "$out" "$road" --roofs "$raw/roofs"
"$HP" -B -m tools.hk.horizon.viaduct "$study" "$road" "$out"
```

喺新批次首次收集遠景資料，可先執行 `"$HP" -B -m tools.hk.horizon.survey "$raw/buildings.json"` 及 `"$HP" -B -m tools.hk.horizon.roof_survey "$raw/roofs"`。公開服務會更新，重算前應核對來源版本。橋樑另需已有勘查資料嘅 nt 檔案、模型索引、來源摘要、路線同道路圖層。各模型嘅圖幅、ID 同雜湊記錄於 horizon.json 及 viaduct.json。

本輪 skyline.npz 49,563 面、hills.npz 30,232 面。額外 viaduct.npz 31,440 面。橋沿配合賽事護欄最多橫移 0.1993 米，橋墩腳延至地面以下。全部三角形嘅平面投影與連續路段半闊之間最窄 0.9359 米，半闊加 0.8 米內任何高度都冇橋體。正跑 820、875、940 米及反向鏡頭 975、1020 米適合核對繞道。灣仔方向應用反向鏡頭 615–920 米。里程係正向線上位置，反向賽事計時距離另計。
