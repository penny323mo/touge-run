"""Retrieve only the six overview extents, in sequence. Keep originals and attribution intact."""
from routes import grid
from pathlib import Path
import hashlib,json,sys,time,subprocess
target=Path(sys.argv[1])
assert target.is_dir()
src='https://mapapi.hkmapservice.gov.hk/gs/api/v1.0.0/xyz/imagery/WGS84/'
def get(link,out):
    if not out.exists():
        time.sleep(2.5)
        data=subprocess.check_output(['curl','--max-time','18','--retry','1','--retry-delay','10','-fsSL',link])
        assert data.startswith((b'\x89PNG',b'\xff\xd8\xff')),data[:35]
        out.write_bytes(data)
    return hashlib.sha256(out.read_bytes()).hexdigest()
files={}
files['landsdlogo.jpg']=get('https://api.hkmapservice.gov.hk/mapapi/landsdlogo.jpg',target/'landsdlogo.jpg')
for zone,z,bounds,tiles in grid():
    for i,j in tiles:
        tag=f'{z}-{i}-{j}.png'
        files[tag]=get(f'{src}{z}/{i}/{j}.png',target/tag)
        print(tag, (target/tag).stat().st_size,flush=True)
(target/'sources.json').write_text(json.dumps(dict(credit='© Government of the Hong Kong Special Administrative Region, Lands Department and relevant organisations. Map from Lands Department. Aerial Photograph from Lands Department. Via the Common Spatial Data Infrastructure (CSDI) Portal.',documentation='https://portal.csdi.gov.hk/csdi-webpage/apidoc/ImageryMapAPI',terms='https://portal.csdi.gov.hk/csdi-webpage/doc/TNC',source=src+'{z}/{x}/{y}.png',sha256=files),indent=2)+'\n')
