"""Make an offline contact sheet from matching live WebGL views."""
from pathlib import Path
import json,base64,html
e=Path(__file__).resolve().parents[1]
release=json.loads((e/'ship/web/BUILD_MANIFEST.json').read_text())['build_sha256']
sites={'apexR': '水塘彎 · 彎心', 'runout': '水塘看台 · 出彎', 'maria': '海角遊雲 · 信譽天匯', 'cut': '海角遊雲 · 出彎', 'slope': '馬交石 · 上層', 'sea': '馬交石 · 下坡', 'blue': '海角遊雲 · 夜雨', 'dona': '馬交石 · 制動點', 'entry': '水塘 · 進彎', 'golden': '水塘 · 黃昏', 'rainR': '水塘 · 夜雨', 'rbend': '水塘 · 右彎', 'dam': '水塘直路', 'reservoir': '沿岸側望', 'pit': '主看台接合', 'resStand': '主看台末端'}
parts=['''<!doctype html><html lang="zh-Hant"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>東望洋 · 街景前後</title>
<style>
*{box-sizing:border-box}body{background:#11171f;color:#f6f8ff;font:16px/1.6 system-ui;margin:auto;max-width:1750px;padding:clamp(14px,3vw,44px)}h1{font-size:clamp(22px,4vw,34px);margin:0}b,a{color:#ffc253}nav{display:flex;gap:10px;flex-wrap:wrap}nav a{padding:6px 10px;border-radius:5px;background:#273342}a{text-decoration:none}p,small{color:#b0bdcb}section{margin-top:32px;border-top:1px solid #3a4653}h2{font-size:21px}article{display:grid;grid-template-columns:1fr 1fr;gap:12px}figure{margin:0;position:relative}img{width:100%;display:block;border-radius:6px}figcaption{font-weight:600;margin:4px 0}figure+figure figcaption{color:#ffc253}h2 a{float:right;font-size:16px} @media(max-width:850px){article{grid-template-columns:1fr}}
</style><b id="index">TOUGE RUN　 /　TRK-15</b><h1>東望洋　沿線街景對照</h1>
<p>相同車位、時段、天氣及畫質。以下為 WebKit 手機模擬實際遊戲截圖，按實景相片及地圖重建，部分視角變化細微或維持原景。未經全線測繪。分段試跑不記全圈成績。</p><nav>''']
parts.extend(f'<a href="#{n}">{s}</a>' for n,s in sites.items())
parts.append('</nav>')
for name,title in sites.items():
 a,b=[json.loads((e/f/(name+'.json')).read_text()) for f in ('orig','new')]
 assert a['sha'].startswith('3b475890') and b['sha']==release
 assert not a['errors'] and not b['errors'] and a['query']==b['query']
 for k in ('q','canvas','pos','speed','track'):
  assert a['a'][k]==b['a'][k],(name,k)
 parts.append(f'<section id="{name}"><h2>{title}<a href="https://touge-run-five.vercel.app/{html.escape(b["query"])}">分段試跑 ↗</a></h2><article>')
 for tag,label in [('orig','之前 · 3b475890'),('new','更新 · '+release[:8])]:
  img=base64.b64encode((e/tag/(name+'-phone.png')).read_bytes()).decode()
  parts.append(f'<figure><figcaption>{label}</figcaption><img alt="{title} {label}" width="844" src="data:image/png;base64,{img}"></figure>')
 parts.append('</article><a href="#index">↑ 路段列表</a></section>')
(e/'街景對照.html').write_text(''.join(parts)+'</html>')
print(len(sites),'matched pairs',release)
