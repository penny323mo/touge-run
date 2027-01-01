"""Local replay of the exported Pages directory. No external requests or changed game data.
Usage: python3 -B serve.py path/to/touge-run port scratch [KiB/s on optional packs or 0] [override-dir]
Set SHARED_GZIP=1 to share the limit between all compressed responses.
Set TMPDIR to a dedicated external batch directory. Only the selected shell files can be overridden in trials.
"""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
import threading
import gzip,os,sys,time,shutil,hashlib,json

root=Path(sys.argv[1]).resolve()
assert root.name=='touge-run' and (root/'BUILD_MANIFEST.json').is_file()
port=int(sys.argv[2])
scratch=Path(sys.argv[3]).resolve()
assert scratch.is_relative_to(Path(os.environ['TMPDIR']).resolve()) and root!=scratch
scratch.mkdir(parents=True,exist_ok=True)
limit=int(sys.argv[4])*1024 if len(sys.argv)>4 else 0
override=Path(sys.argv[5]).resolve() if len(sys.argv)>5 else None
man=json.loads((root/'BUILD_MANIFEST.json').read_bytes())
index={r['path']:r['sha256'] for r in man['files']}
def encoded(f,sha):
    target=scratch/(sha+'.gz')
    if not target.exists():
        tmp=target.with_suffix('.'+str(os.getpid())+'.draft')
        with gzip.open(tmp,'wb',compresslevel=5) as out, f.open('rb') as raw:
            shutil.copyfileobj(raw,out)
        assert hashlib.sha256(gzip.decompress(tmp.read_bytes())).hexdigest()==sha
        tmp.replace(target)
    return target
# Do compression ahead of the run using the current release only.
for file,sha in index.items():
    if 'g_'+man['commit'][:8]+'_' in file and file.endswith(('.pck','.wasm')):
        encoded(root/file,sha)
shared=os.environ.get('SHARED_GZIP')=='1'
wire=threading.Lock()
tick=0.0
class Serve(SimpleHTTPRequestHandler):
    protocol_version='HTTP/1.1'
    extensions_map={**SimpleHTTPRequestHandler.extensions_map,'.pck':'application/octet-stream','.wasm':'application/wasm','.js':'text/javascript'}
    def translate_path(self,path):
        f=Path(super().translate_path(path)).resolve()
        if f==root:f=f/'index.html'
        if not f.is_relative_to(root):return str(root/'__not_found__')
        n=f.relative_to(root).as_posix()
        if override and n in ('index.html','touge_shell.js') and (override/n).is_file():
            return str(override/n)
        return str(f)
    def send_head(self):
        f=Path(self.translate_path(self.path))
        self.rate=0
        if not f.is_file():
            self.send_error(404);return
        choice=f
        info={}
        if f.suffix in ('.pck','.wasm') and 'gzip' in self.headers.get('Accept-Encoding',''):
            choice=encoded(f,index[f.relative_to(root).as_posix()])
            info={'Content-Encoding':'gzip','Vary':'Accept-Encoding'}
            if shared or 'packs' in f.parts:self.rate=limit
        self.send_response(200)
        self.send_header('Content-Type',self.guess_type(str(f)))
        self.send_header('Content-Length',str(choice.stat().st_size))
        self.send_header('Cache-Control','no-cache' if f.name.endswith('.html') else 'public, max-age=600')
        for k,v in info.items():self.send_header(k,v)
        self.end_headers()
        return choice.open('rb')
    def copy_shared(self,src,dst):
        global tick
        if not self.rate:return super().copyfile(src,dst)
        f=Path(urlsplit(self.path).path).name
        begun=time.monotonic()
        sent=0
        status='done'
        try:
            while data:=src.read(16384):
                with wire:
                    tick=max(tick,time.monotonic())+len(data)/self.rate
                    due=tick
                time.sleep(max(0,due-time.monotonic()))
                dst.write(data)
                sent+=len(data)
        except (ConnectionResetError,BrokenPipeError):
            status='aborted'
        finally:
            print(f,round(begun,3),round(time.monotonic(),3),sent,status,flush=True)
    def copyfile(self,src,dst):
        if shared:return self.copy_shared(src,dst)
        try:
            if not self.rate:return super().copyfile(src,dst)
            total=0
            t=time.monotonic()
            while data:=src.read(16384):
                dst.write(data)
                total+=len(data)
                later=t+total/self.rate-time.monotonic()
                if later>0:time.sleep(later)
        except (ConnectionResetError, BrokenPipeError):
            pass
    def log_message(self,*args):
        if 'packs/' in self.path:
            print(int(time.time()*1000),self.command,Path(urlsplit(self.path).path).name,flush=True)
http=ThreadingHTTPServer(('127.0.0.1',port),partial(Serve,directory=str(root.parent)))
print('READY',port,man['commit'],limit,flush=True)
http.serve_forever()
