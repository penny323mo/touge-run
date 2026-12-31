"""Street-level paint and Route Twisk cross-sections. Offline only.
Original data © Hong Kong SAR Government, CSDI Portal and relevant organisations.
See data/README.md. Station d always runs in the forward race direction.
"""
import argparse
import csv
import json
from pathlib import Path
import struct

import numpy as np
import shapely as sh
from shapely import affinity

from streets import HERE, features, unit

ROOT = HERE.parents[1]


def write(folder, pixels):
    folder.mkdir(parents=True,exist_ok=True)
    h,w,channels = pixels.shape
    assert max(h,w)<=4096 and channels in [2,4] and pixels.dtype==np.uint8
    with (folder/'markings.hkm').open('wb') as out:
        out.write(struct.pack('<4sIII',b'HKP1',w,h,channels))
        out.write(pixels.tobytes())


def cells(folder,name):
    with (folder/(name+'.csv')).open(encoding='utf-8-sig') as f:
        return list(csv.DictReader(f))


def legend():
    """Draw both lines from the game's existing typeface. No image imports."""
    from fontTools.ttLib import TTFont
    from fontTools.pens.basePen import BasePen

    class Paths(BasePen):
        def __init__(self,glyphs):
            super().__init__(glyphs)
            self.area = sh.Polygon()
            self.line = []

        def _moveTo(self,a): self.line = [a]
        def _lineTo(self,a): self.line.append(a)

        def _qCurveToOne(self,a,b):
            p = np.array(self.line[-1])
            for f in [.25,.5,.75,1.]:
                self.line.append((1-f)**2*p+2*(1-f)*f*np.array(a)+f**2*np.array(b))

        def _closePath(self):
            if len(self.line)>2:
                self.area = self.area.symmetric_difference(sh.Polygon(self.line).buffer(0))

    f = TTFont(ROOT/'game/assets/fonts/ui_tc.ttf')
    glyphs = f.getGlyphSet()
    shapes = []
    # From the approaching driver: Chinese text above the English word.
    for word,low,high in [('SLOW',.044,.412),('慢駛',.526,.955)]:
        for index,char in enumerate(word):
            pen = Paths(glyphs)
            glyphs[f.getBestCmap()[ord(char)]].draw(pen)
            l,b,r,t = pen.area.bounds
            u = .82/len(word)/(r-l)
            v = (high-low)/(t-b)
            area = affinity.affine_transform(pen.area,[u,0.,0.,v,(index+.09)/len(word)-l*u,low-b*v])
            shapes.append(area.buffer(.007,quad_segs=2))
    f.close()
    ink=sh.union_all(shapes)
    sh.prepare(ink)
    x=(np.arange(512)+.5)/512
    y=(np.arange(1024)+.5)/1024
    return np.rint(sh.contains_xy(ink,x[None,:],y[:,None]).reshape(256,4,128,4).mean((1,3))*255).astype('u1')


def twisk(road,survey,dest):
    row = np.loadtxt(road/'trk17.csv',delimiter=',',skiprows=1)
    paint = cells(survey,'paint')
    hardware = cells(survey,'aids_sections')
    raw = np.array([float(r['s_m']) for r in paint])
    assert len(raw)==len(hardware)==5720 and all(float(p['s_m'])==s for p,s in zip(hardware,raw))
    m = np.arange(int(np.ceil(row[-1,-1]))+1)
    pos = np.interp(m,row[:,-1],row[:,0])
    nearest = np.searchsorted((raw[1:]+raw[:-1])*.5,pos)
    # RGBA8 index area has one sample per metre, in forward survey space.
    # Two different distances can coexist when both lanes carry lettering.
    table = np.zeros((288,1024,4),dtype='u1')
    code = table[:16].reshape(-1,4)[:len(m)]
    mid = {'RM1001':1,'RM1002':2,'RM1003':3,'RM1103':4,'RM1104':5}
    edge = {'RM1109':1,'RM1107':2}
    for j,k in enumerate(nearest):
        p,h = paint[k], hardware[k]
        line = mid.get(p['centre_code'],0)
        code[j,0] = (line + (8 if p['surface_code']=='2' else 0)
                     + 16*edge.get(p['left_code'],0)+64*edge.get(p['right_code'],0))
        for side,weight in [('L',1),('R',4)]:
            guard = h['rail_'+side+'_code']
            fence = h['fence_'+side+'_code']
            kind = 0
            if guard=='CBARRIER' or (not guard and fence):
                kind = 1
            elif guard:
                kind = 2 if guard=='SOLID' else 3
            code[j,1] += weight*kind
    # Avoid one-sample changes of crash barrier at a survey tile seam.
    for weight in [1,4]:
        a = (code[:,1]//weight)%4
        votes = np.stack([np.convolve((a==k).astype(int),np.ones(7),mode='same') for k in range(4)])
        code[:,1] = code[:,1] - weight*a + weight*votes.argmax(0)
    slow = np.loadtxt(HERE/'data/slow.csv',delimiter=',',skiprows=1)
    for s,left,_ in slow:
        d = np.interp(s,row[:,0],row[:,-1])
        mask = abs(m-d)<3.5
        col = 2 if left>0 else 3
        assert not np.any(code[mask,col]), 'Two SLOW markings in one lane'
        code[mask,col] = np.rint(128.+(m[mask]-d)*32.)
    table[32:,:128,0] = legend()
    write(dest,table)
    return dict(stations=len(raw),double_solid=int(np.sum((code[:,0]%8)==1)),
                concrete=int(np.sum((code[:,0]&8)>0)),slow_forward=int(sum(slow[:,1]>0)),
                slow_reverse=int(sum(slow[:,1]<0)),profile_m=len(m),
                steel_l=int(np.sum(code[:,1]%4==1)),steel_r=int(np.sum(code[:,1]//4==1)))


def pack_paint(sheet):
    """4 m of road per tile, at 5 cm. Row zero maps station to tile XY.
    Preserve the next four texels of adjoining road at both ends, even when
    a strip begins just beyond an otherwise empty section. Guard on all
    four sides to level two. See hk_junction() for the matching lookup.
    """
    rows, cols, channels = sheet.shape
    length, pad, across = 80, 4, 6
    h, w = length+2*pad, cols+2*pad
    assert cols == 320 and channels == 2
    chunks = (rows+length-1)//length
    assert chunks<w*across
    table = np.zeros((chunks,2),dtype='u1')
    tiles = []
    for j in range(chunks):
        selected = sheet[(j*length+np.arange(-pad,length+pad))%rows]
        if not selected.any():
            continue
        table[j] = (1+len(tiles)%across,1+len(tiles)//across)
        tiles.append(np.pad(selected,((0,0),(pad,pad),(0,0))))
    packed = np.zeros((8+(len(tiles)+across-1)//across*h,w*across,2),dtype='u1')
    packed[0,:chunks] = table
    for j,tile in enumerate(tiles):
        x,y = (j%across)*w, 8+(j//across)*h
        packed[y:y+h,x:x+w] = tile
    for j,(x,y) in enumerate(packed[0,:chunks].astype(int)):
        expected = sheet[j*length:(j+1)*length]
        if not x:
            assert not expected.any()
            continue
        a,b = (x-1)*w+pad,8+(y-1)*h+pad
        assert np.array_equal(packed[b:b+len(expected),a:a+cols],expected)
        assert np.array_equal(packed[b-pad:b+length+pad,a:a+cols],
                              sheet[(j*length+np.arange(-pad,length+pad))%rows])
    assert packed.nbytes<=1920*2048*2+2*1024**2
    return packed,len(tiles),chunks


def harbour(road,survey,dest):
    row = np.loadtxt(road/'trk16.csv',delimiter=',',skiprows=1)
    # Clip, project and supersample the painted crosswalk polygons and yellow
    # junction grid lines at their actual XZ. Never draw surface paint through
    # the underpass. Exclude turn arrows from public, two-way intersections.
    width,step = 320,.05
    count = int(np.ceil(row[-1,-1]/step))
    sheet = np.zeros((count,width,2),dtype='u1')
    base = sh.LineString(row[:,[1,3]]).buffer(8.)
    zones,lines,white=[],[],[]
    sources = []
    for p,obj in features(survey/'markings.geojson'):
        cls = p['class']
        station = p['s_m']
        if cls not in ['crossing','yellow_box_line','yellow_box_area','marking','marking_c']:
            continue
        if 117. < station < 476. or not obj.intersects(base):
            continue
        if cls=='yellow_box_area':
            if not obj.is_valid:
                obj = obj.buffer(0)
            zones.append(obj)
            lines.append(obj.boundary.buffer(.085))
            # Paint the hatching only within the surveyed perimeter.
            x0,z0,x1,z1=obj.bounds
            x,z=obj.centroid.coords[0]
            extent=max(x1-x0,z1-z0)*1.6
            for i in np.arange(-extent,extent,2.9):
                for side in [-1.,1.]:
                    grid=sh.LineString([(x-extent,z+i-side*extent),(x+extent,z+i+side*extent)])
                    lines.append(grid.buffer(.077).intersection(obj))
        elif cls=='yellow_box_line':
            lines.append(obj.buffer(.078))
            zones.append(obj.convex_hull)
        elif cls=='crossing':
            bars=[]
            for g in sh.get_parts(obj):
                if g.is_closed and len(g.coords)>3:
                    bars.append(sh.Polygon(g).buffer(0))
                else:
                    bars.append(g.buffer(.116))
            lines.extend(bars)
            zones.append(obj.convex_hull)
        elif p.get('LINETYPE') in ['RM1009','RM1011','RM1013']:
            white.append(obj.buffer(.126))
        else:
            continue
        sources.append([round(station,2),cls])
    assert zones and white and lines
    polygons=[sh.union_all([g.buffer(.3) for g in zones]),sh.union_all(lines),sh.union_all(white)]
    for g in polygons: sh.prepare(g)
    centres=np.c_[row[:,1],row[:,3]]
    axes=np.c_[np.cos(row[:,5]),-np.sin(row[:,5])]
    # Each batch is contiguous in 3D. Skip stretches without junctions.
    values = np.c_[centres,axes]
    padding = sh.union_all(polygons).buffer(10.)
    for start in range(0,count,192):
        stop = min(start+192,count)
        d=(np.arange(start*3,stop*3)+.5)*step/3
        ax=np.column_stack([np.interp(d,row[:,-1],v) for v in values.T])
        if not sh.intersects_xy(padding,ax[:,0],ax[:,1]).any():
            continue
        lateral=(np.arange(width*3)+.5)*step/3.-8.
        xy=ax[:,None,:2]+unit(ax[:,2:])[:,None,:]*lateral[None,:,None]
        coverage=[]
        for geometry in polygons:
            mask=sh.intersects_xy(geometry,xy[:,:,0],xy[:,:,1])
            coverage.append(mask.reshape(stop-start,3,width,3).mean((1,3)))
        reserve,yellow,stop_line=coverage
        sheet[start:stop,:,0]=np.rint(32.*reserve+223.*yellow)
        sheet[start:stop,:,1]=np.rint(255.*stop_line)
    packed,blocks,chunks = pack_paint(sheet)
    assert np.max(sheet[:,:,0])==255 and np.max(sheet[:,:,1])>150
    write(dest,packed)
    return dict(features=sorted(sources),height=packed.shape[0],width=packed.shape[1],
                blocks=blocks,sections=chunks,step=step,station_count=count,bytes=packed.nbytes,
                yellow_texels=int(np.sum(sheet[:,:,0]>64)),white_texels=int(np.sum(sheet[:,:,1]>110)))


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    for key in ['road','harbour','twisk','dest']:
        cli.add_argument(key,type=Path)
    a=cli.parse_args()
    report=dict(trk16=harbour(a.road,a.harbour,a.dest/'hk16'),trk17=twisk(a.road,a.twisk,a.dest/'hk17'))
    (a.dest/'markings.json').write_text(json.dumps(report,indent=2)+'\n')
    for key,r in report.items():
        print(key,{k:v if k!='features' else len(v) for k,v in r.items()})
