"""Make an offline contact sheet from matching live WebGL views."""
from pathlib import Path
import json,base64,html
e=Path(__file__).resolve().parents[1]
release=json.loads((e/'ship/web/BUILD_MANIFEST.json').read_text())['build_sha256']
sites={'start': '起步直路', 'arrival': '水塘看台接合', 'pit': '維修區入口', 'main': '終點前', 'left': '維修站側望', 'right': '主看台側望', 'end': '天橋', 'dusk': '黃昏', 'rain': '夜雨', 'rev': '反向起步', 'maria': '海角遊雲', 'hairpin': '髮夾彎'}
parts=['''<!doctype html><html lang="zh-Hant"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>東望洋 · 街景前後</title>
<style>
*{box-sizing:border-box}body{background:#11171f;color:#f6f8ff;font:16px/1.6 system-ui;margin:auto;max-width:1750px;padding:clamp(14px,3vw,44px)}h1{font-size:clamp(22px,4vw,34px);margin:0}b,a{color:#ffc253}nav{display:flex;gap:10px;flex-wrap:wrap}nav a{padding:6px 10px;border-radius:5px;background:#273342}a{text-decoration:none}p,small{color:#b0bdcb}section{margin-top:32px;border-top:1px solid #3a4653}h2{font-size:21px}article{display:grid;grid-template-columns:1fr 1fr;gap:12px}figure{margin:0;position:relative}img{width:100%;display:block;border-radius:6px}figcaption{font-weight:600;margin:4px 0}figure+figure figcaption{color:#ffc253}h2 a{float:right;font-size:16px} @media(max-width:850px){article{grid-template-columns:1fr}}
</style><b id="index">TOUGE RUN　 /　TRK-15</b><h1>東望洋　沿線街景對照</h1>
<p>相同車位、時段、天氣及畫質。以下為 WebKit 手機模擬實際遊戲截圖，按實景相片及地圖建模，部分視角變化細微或維持原景。未經全線測繪。分段試跑不記全圈成績。</p><nav>''']
parts.extend(f'<a href="#{n}">{s}</a>' for n,s in sites.items())
parts.append('<a href="#grid">起步燈</a></nav><section id="grid"><h2>完整起步程序 · 更新後<a href="https://touge-run-five.vercel.app/?lang=zh&track=TRK-15&car=gt">正常起步 ↗</a></h2><p>由首頁進入澳門站。橫架上面每秒多亮一對紅燈，GO 時全熄。下面嘅分段試跑會跳過倒數。</p><article>')
for tag,label in [('light3','3 秒'),('light2','2 秒'),('light1','1 秒'),('go','GO')]:
 img=base64.b64encode((e/'local'/(tag+'-phone.png')).read_bytes()).decode()
 parts.append(f'<figure><figcaption>{label}</figcaption><img alt="{label}" width="844" src="data:image/png;base64,{img}"></figure>')
parts.append('</article></section>')
for name,title in sites.items():
 a,b=[json.loads((e/f/(name+'.json')).read_text()) for f in ('orig','new')]
 assert a['sha'].startswith('af47b1a9') and b['sha']==release
 assert not a['errors'] and not b['errors'] and a['query']==b['query']
 for k in ('q','canvas','pos','speed','track'):
  assert a['a'][k]==b['a'][k],(name,k)
 parts.append(f'<section id="{name}"><h2>{title}<a href="https://touge-run-five.vercel.app/{html.escape(b["query"])}">分段試跑 ↗</a></h2><article>')
 for tag,label in [('orig','之前 · af47b1a9'),('new','更新 · '+release[:8])]:
  img=base64.b64encode((e/tag/(name+'-phone.png')).read_bytes()).decode()
  parts.append(f'<figure><figcaption>{label}</figcaption><img alt="{title} {label}" width="844" src="data:image/png;base64,{img}"></figure>')
 parts.append('</article><a href="#index">↑ 路段列表</a></section>')
(e/'街景對照.html').write_text(''.join(parts)+'</html>')
print(len(sites),'matched pairs',release)
