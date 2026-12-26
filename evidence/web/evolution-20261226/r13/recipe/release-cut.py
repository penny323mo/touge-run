"""Keep the four already verified galleries, including their original version captions."""
import os, sys, json, re, shutil
from pathlib import Path
from tempfile import TemporaryDirectory
sys.path.insert(0,str(Path.cwd()/'tools'))
from package_comparison import inventory
from package_sunset import verify
e=Path(__file__).resolve().parents[1]
game=Path(os.environ['B'])/'game-final'
previous=Path(os.environ['BASELINE'])/'release/web'
a,b=verify(game),verify(previous)
assert a==json.loads((e/'final/BUILD_MANIFEST.json').read_bytes())
assert a['build_sha256']=='b2b5cabaa82abcf77e0fc84bc5b635f4d63edc86d6788930a56269011b099fe2'
assert b['build_sha256']=='b549b29d31a741ebce161fc90d345b9ddb7cceea1407c09486f174c49d373472'
prefix=next(game.glob('*.wasm')).stem
assert (game/(prefix+'.apple-touch-icon.png')).is_file()
release=e/'release/web'
assert not release.exists()
release.parent.mkdir(exist_ok=True)
with TemporaryDirectory(dir=release.parent) as temp:
 s=Path(temp)/'web'
 shutil.copytree(game,s)
 media=[x for x in b['files'] if x['path']=='compare.jpg' or re.fullmatch(r'(views|sunset|passes)/[a-f0-9]{20}\.(jpg|mp4)',x['path'])]
 assert len(media)==77
 for x in media:
  f=x['path']
  assert not (s/f).exists()
  (s/f).parent.mkdir(exist_ok=True)
  shutil.copyfile(previous/f,s/f)
 for name in ['compare.html','drive.html','sunset.html','pass.html']:
  text=(previous/name).read_text()
  html,n=re.subn(r'g_[0-9a-f]+_\d+(?=\.(apple-touch-icon|icon)\.png)',prefix,text)
  assert n==(1 if name in ('sunset.html','pass.html') else 2)
  assert not (s/name).exists() and 'light.html' not in html
  (s/name).write_text(html)
 files,sums,sha=inventory(s)
 assert len(files)==126 and len(a['files'])==45 and all(f in files for f in media+a['files'])
 m=dict(a,files=files,build_sha256=sha,game_sha256=a['build_sha256'],total_bytes=sum(x['bytes'] for x in files),
        archive_sha256=b['archive_sha256'],historical_gallery_sha256=b['build_sha256'])
 (s/'BUILD_MANIFEST.json').write_text(json.dumps(m,indent=2)+'\n')
 (s/'SHA256SUMS').write_bytes(sums)
 assert verify(s)==m
 s.rename(release)
 print('RELEASE_OK',sha,len(files),m['total_bytes'],'45 game files unchanged, 77 archive media unchanged, 4 archive pages retained with current icon URLs')
