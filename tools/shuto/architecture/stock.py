"""C1 building shells and street-facing relief. X/Z in metres, Y in TP."""
import hashlib
import json
import gzip
from pathlib import Path
import math
import sys

import numpy as np
import shapely as sh

import finishes as mat

# Use the same indexed hard-edge writer and material numbers as the TST bake.
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'hk'/'harbour'))
from mesh import (Surface,Wall,walls,tint,MATTE,METAL,GLASS,WARM,COOL,LIGHT,
                  HIGH,OFFICE,VENT,STONE,TILE,SIGN)
sys.path.pop(0)


def read_data(folder):
    data=gzip.decompress((folder/'plans.json.gz').read_bytes())
    source=json.loads((folder/'source.json').read_bytes())
    if hashlib.sha256(data).hexdigest()!=source['plans_json_sha256']:
        raise ValueError("Unexpected Tokyo plans")
    return json.loads(data),source


def floors(row):
    for z, shapes in row['levels']:
        yield z*.01,[sh.Polygon(np.asarray(shape[0],float)*.01,
                                [np.asarray(r,float)*.01 for r in shape[1:]]) for shape in shapes]


# Pearl concrete, tiled apartment, bronze, shadowed office and cool mineral.
CEMENT = ('c4bdaf','dedbd3','cacbca','cdc4b3','b9bec0','c2b7a7','dfdacf','bbb4ae')
METALS = ('70868f','657580','937e67','898589','6b7779','8a9398','8a877d','839aa6')
GLAZING = ('374e5f','476576','384c5b','526d73','3d5862','36465a','426370','364b52')
TILES = ('af8e78','d0ad90','b39380','9c806f','916d5f','bb947d','d9bda4','c69889')


class Skyline:
    """Bake surrounding roof angles into the skyline's existing colour ramp."""
    def __init__(self,rows):
        roofs=[(poly,top) for r in rows for top,parts in floors(r) for poly in parts]
        self.blocks=sh.STRtree([p for p,_ in roofs])
        self.y=np.array([y for _,y in roofs])

    def cover(self,w,base,top):
        # The central and oblique rays share an origin just outside the wall.
        # Keep open riverfronts bright, and progressively darken lower floors
        # behind other surveyed towers. This measures sky access, not sun time.
        mid=w.length*.5
        origin=w.xz(mid,.16)
        rays=sh.linestrings([[origin,w.xz(mid+side,105.)] for side in (-66.,0.,66.)])
        which,ids=self.blocks.query(rays,predicate='intersects')
        if not len(ids):
            return 0.,0.
        # Distance to the first intersection on each ray is needed on long
        # oblique towers, whose nearest corner can be behind the observer.
        hit=sh.intersection(rays[which],self.blocks.geometries[ids])
        dist=sh.distance(sh.Point(origin),hit)
        heights=self.y[ids,None]-np.array([base,top])
        rise=np.maximum(heights,0.)
        blocked=rise/(rise+dist[:,None]+4.)
        horizon=np.zeros((3,2))
        np.maximum.at(horizon,which,blocked)
        return horizon.mean(axis=0)

    def wall(self,b,w,base,top,extension,plant):
        low,high=self.cover(w,base,top)
        bottom=base-extension
        # A glazed facade and its plant screen meet at the same measured
        # edge. Avoid overlapping decals at kilometre-scale viewing ranges.
        if plant:
            w.face(0.,w.length,bottom,top,0.,tint(b.metal,.94-.18*high),VENT,.79)
            return
        if w.length<2.4 or top-base<2.24:
            w.face(0.,w.length,bottom,top,0.,tint(b.tile,.91-.17*high),STONE,.76)
            return
        # Round cumulative storeys at each measured setback. A tower with
        # several setbacks must not restart the same rows of lights at each.
        below=round((base-b.base)/b.rise)
        count=max(1,round((top-b.base)/b.rise)-below)
        mode=b.mode
        colour=b.colour
        if b.height>=76. and not b.residential:
            # A short commercial podium and the office shaft above it have
            # separate envelopes. Keep the survey's actual setback height.
            if base==b.base and top<b.roof and top-base<.42*b.height:
                mode=(mat.PIER,mat.RIBBON,mat.LOUVRE)[b.seed%3]
                colour=tint(b.tile,.86)
            elif top==b.roof and count>=9:
                # One or two screened service floors within the top storeys.
                span=1+(b.seed%3==1 and count>=24)
                ledge=top-span*(top-base)/count
                w.face(0.,w.length,ledge,top,0.,tint(b.metal,1.11-.22*high),VENT,.72)
                count-=span
                top=ledge
        first=-extension*count*3./(top-base)
        uv=mat.grid(b.seed,mat.bays(w.length,mode),count,first)
        uv=tuple((x,y+3.*below) for x,y in uv)
        value=1.-.21*high
        foot=(.76 if base>b.base else .68)*(1.-.33*low)
        w.face(0.,w.length,bottom,top,0.,tint(colour,value),mode,foot/value,uv)


class Building:
    def __init__(self,r,course):
        self.id = r['g'][:8]
        self.row = r
        self.kind = r['m']
        self.levels = list(floors(r))
        self.seed = n = int(self.id,16)
        self.base = r['b']*.01
        self.roof = self.levels[-1][0]
        self.height = self.roof-self.base
        self.d = r['d']
        self.station = r['s']
        self.residential = r['u'] in (411,412,413,415) or (r['u']==461 and self.height<40 and n%4==0)
        self.old = self.residential and self.height<36 and n%3==0
        station = course.s[self.station] if course is not None else 0.
        self.mode,finish = mat.surface(self,station)
        self.tile = (TILES if self.old else CEMENT)[(n>>4)%8]
        if self.mode in (mat.HOTEL,mat.MASONRY,mat.BRICK,mat.LOUVRE):
            self.tile = tint(finish,1.12)
        self.glass = GLAZING[(n>>7)%8]
        self.metal = METALS[(n>>10)%8]
        self.rise = 3.03 if self.residential else 3.86
        self.occupied = self.roof
        if self.kind=='s' and len(self.levels)>1:
            attic=self.levels[-2][0]
            if self.roof-attic<min(12.,self.height*.13):
                self.occupied=attic
        if r['f']>0:
            measured=(self.occupied-self.base)/r['f']
            if 2.66<measured<(6.5 if self.kind=='s' and self.height>76. else 4.9):
                self.rise=measured
        self.route = course
        self.colour = tint(finish,.96+((n>>20)%7)*.011)

    def shell(self,w,base,z,ground_extension=0.):
        """Keep a constant floor height and complete bays around every corner."""
        length = w.length
        h = z-base
        bays = mat.bays(length,self.mode)
        occupied = h-ground_extension
        stories = max(1,round(occupied/self.rise))
        # A skirt below sloping terrain must not shift the floor grid away
        # from the actual parapets and projecting balcony slabs.
        first = -ground_extension*stories*3./max(.2,occupied)
        uv = mat.grid(self.seed,bays,stories,first)
        # Short blind service faces stay opaque. Narrow end walls should
        # not acquire a stretched bank of windows from the next frontage.
        if length<2.4 or occupied<2.24:
            w.face(0,length,base,z,0,self.tile,STONE,.76)
        else:
            w.face(0,length,base,z,0,self.colour,self.mode,.76 if base>self.base else .68,uv)

    def edges(self,mesh,sky=None):
        """Return exposed panels ordered by their solid angle from the road."""
        candidates=[]
        # A side wall may face the car 40 m before the closest point,
        # at which it is nearly invisible.
        s=(self.route.s[self.station]-min(88.,max(36.,self.d*1.4)))%self.route.s[-1]
        previous=int(np.searchsorted(self.route.s,s))
        eyes=self.route.xz[[self.station,previous if self.route.open[previous] else self.station]]
        bottom=self.base
        for tier,(top,polys) in enumerate(self.levels):
            for poly in polys:
                mesh.cap(poly,top,tint(self.metal,1.09),MATTE)
                for w in walls(mesh,poly):
                    extension = 1.9 if not tier else 0.
                    if sky is not None:
                        sky.wall(self,w,bottom,top,extension,bottom>=self.occupied)
                        continue
                    self.shell(w,bottom-extension,top,extension)
                    if w.length<4.3 or top-bottom<3.4 or self.d>155:
                        continue
                    mid=np.asarray(w.xz(w.length*.5))
                    delta=eyes-mid
                    front=delta @ [w.dz,-w.dx]
                    if max(front)<.6:
                        continue
                    angle=front/np.maximum(1.,(delta*delta).sum(axis=1))
                    factor=min(w.length,68.)*max(angle[0],angle[1]*1.34)
                    if bottom>self.route.y[self.station]+35.:
                        factor*=.57
                    candidates.append((factor,w,tier,bottom,top))
            bottom=top
        return sorted(candidates,key=lambda part: -part[0])

    def storefront(self,w,base,top):
        """Split deep shop windows with opaque piers and a projecting marquee."""
        n=self.seed
        length=w.length
        hi=min(top-.15,base+min(self.rise*1.23,5.5))
        bottom=base+.16
        w.face(0,length,base-.29,hi,.044,'2d3032',VENT)
        count=max(1,min(7,round(length/4.8)))
        for k in range(count):
            l,r = length*k/count+.25,length*(k+1)/count-.25
            col = self.glass if (n+k)%4 else '665f53'
            lamp = (GLASS,GLASS,WARM,COOL)[(n+3*k)%4]
            w.face(l,r,bottom,hi-.52,.089,col,lamp)
            # Switch between recessed glass and closed shutters in small
            # retail bays. The canopy and the windows have independent depth.
            if k%2 and (n>>6)%3==0:
                w.face(l+.15,r-.18,bottom,hi-.77,.124,'626467',VENT)
            else:
                c=(l+r)/2.
                w.face(c-.045,c+.045,bottom,hi-.5,.14,'a5a59e',METAL)
            w.box(l-.21,l+.04,bottom,hi-.31,.07,.31,self.tile,STONE,top=False)
        w.box(.03,length-.03,hi-.56,hi-.16,.045,.92,self.metal,METAL)
        accent=('c58d53','526d83','d0d6d7','af523e','82a7a3','717a86')[(n>>9)%6]
        w.face(.12,length-.12,hi-.48,hi-.30,.939,accent,SIGN)

    def balconies(self,w,base,top,slots):
        """Projecting pale slab, dark soffit and shaded balcony parapet."""
        length=w.length
        count=max(1,round((top-base)/self.rise))
        rise=(top-base)/count
        eye=self.route.y[self.station]+2.
        full=range(1,count)
        eligible=sorted(full,key=lambda j:abs(eye-(base+rise*j)))[:slots]
        cut=.31+.065*(self.seed%4)
        for j in eligible:
            y=base+rise*j
            w.box(cut,length-cut,y-.19,y,.0,1.05,self.tile,MATTE)
            w.face(cut+.08,length-cut-.08,y,y+.91,1.017,self.glass if self.seed%3 else self.tile,
                   GLASS if self.seed%3 else STONE)
            w.face(cut,length-cut,y+.91,y+1.,1.045,self.metal,METAL)
        if eligible:
            left=min(eligible);right=max(eligible)
            low,hi=base+rise*left-.22,base+rise*right+1.
            for i in range(1,min(7,round(length/6.))):
                x=cut+(length-cut*2)*i/min(7,round(length/6.))
                w.box(x-.06,x+.06,low,hi,.01,1.093,self.tile,MATTE)

    def verticals(self,w,base,top,budget):
        length=w.length
        phase=(self.seed>>7)%3
        count=max(2,min(max(2,round(length/(2.7 if phase==2 else 4.5))),budget))
        depth=(.28,.59,.43)[phase]
        width=(.17,.48,.26)[phase]
        for j in range(count+1):
            centre=.22+(length-.44)*j/count
            w.box(centre-width*.5,centre+width*.5,base+.08,top-.06,.0,depth,
                  self.metal if phase==2 else self.tile,METAL if phase==2 else STONE)
        if phase==1:
            for i in range(1,min(5,round((top-base)/15.))):
                y=base+(top-base)*i/min(5,round((top-base)/15.))
                w.face(0.,length,y-.68,y+.39,depth*.7,'455861',VENT)

    def ribbons(self,w,base,top,slots):
        h=(top-base)
        count=max(1,round(h/self.rise))
        key=max(1,math.ceil(count/slots))
        for j in range(1,count,key):
            y=base+j*h/count
            w.box(.02,w.length-.02,y-.46,y+.14,.0,.42,self.tile,STONE,caps=False)
        if key>1:
            w.face(.1,.65,base,top,.47,self.metal,METAL)
            w.face(w.length-.65,w.length-.1,base,top,.47,self.metal,METAL)

    def reveal(self,w,base,top):
        """Oblique return wall visible before a driver reaches a block."""
        n=self.seed
        span=w.length
        count=max(1,round((top-base)/self.rise))
        rise=(top-base)/count
        # A dark glass stairwell sits behind two deep piers. On short
        # service returns, a bank of external condensers occupies its place.
        left = .29 if n%2 else span-min(span*.38,3.)-.29
        right = left+min(span*.38,3.)
        if span>10.5 or (n>>12)%3==0:
            w.face(left,right,base+.11,top-.11,.048,self.glass,GLASS,.65)
            for x in (left,right):
                w.box(x-.107,x+.107,base+.05,top+.14,.005,.68,self.tile,STONE)
            w.face((left+right)*.5-.047,(left+right)*.5+.047,base+.11,top-.11,.077,self.metal,METAL)
            for j in range(1,count):
                y=base+rise*j
                w.face(left+.03,right-.03,y-.6,y+.23,.083,self.metal,METAL)
        else:
            x = left+.17
            w.box(x,x+.16,base+.07,top-.1,.006,.18,self.metal,METAL)
            eye=self.route.y[self.station]+2.9
            start=max(0,min(count-2,round((eye-base)/rise)-1))
            for j in range(start,min(start+2,count)):
                y=base+rise*(j+.23)
                w.box(x+.27,x+1.41,y,y+.68,.035,.55,'c7c7bf',MATTE)
                w.face(x+.34,x+1.14,y+.08,y+.58,.57,'525c60',VENT)
                w.face(x+.20,x+1.46,y-.11,y+.05,.62,'737874',METAL)

    def apparatus(self,mesh):
        """Roof mechanical enclosure fitted inside a real roof polygon."""
        top,polys=self.levels[-1]
        roof=max(polys,key=lambda p:p.area)
        if roof.area<90:
            return
        inset=roof.buffer(-1.24,join_style='mitre')
        if inset.is_empty:
            return
        anchor=inset.representative_point()
        w,h=(min(9.,math.sqrt(roof.area)*.35),min(5.,math.sqrt(roof.area)*.19))
        block=sh.box(anchor.x-w*.5,anchor.y-h*.5,anchor.x+w*.5,anchor.y+h*.5)
        rect=roof.minimum_rotated_rectangle.exterior.coords
        theta=math.atan2(rect[1][1]-rect[0][1],rect[1][0]-rect[0][0])
        block=sh.affinity.rotate(block,theta,origin=anchor,use_radians=True)
        if not roof.contains(block):
            return
        mesh.solid(block,top,top+1.2+.28*(self.seed%4),'686f72',VENT,'a4a6a3')

    def stock(self,mesh,sky=None):
        candidates=self.edges(mesh,sky)
        if self.kind=='s':
            return
        if self.d<96. and len(self.levels)==1 and self.seed%4!=3:
            self.apparatus(mesh)
        if not candidates:
            return
        close=self.d<32.
        medium=self.d<63.
        major=self.height>72
        limit=(3 if close else 2 if medium or major else 1)
        for k, (factor,w,tier,bottom,top) in enumerate(candidates[:limit]):
            length=w.length
            h=top-bottom
            # Physical cornice and independently shaded reveal.
            if self.d<110 and length>5:
                w.box(.03,length-.03,top-.39,top+.09,0.,.42,self.metal,METAL,
                      caps=False)
            if self.d>=99. and not major:
                continue
            if k==0 and not tier and h>6.8 and self.d<38. and self.route.y[self.station] < self.base+9.:
                self.storefront(w,bottom,top)
                bottom+=min(self.rise*1.23,5.5)
            if top-bottom<4.85:
                continue
            slots=(12 if close else 7 if medium else 4) if not k else (5 if close else 3)
            if not k and not tier and self.d<45. and not self.residential and length>5.:
                self.reveal(w,bottom,top)
            if self.residential and self.d<72. and (self.seed%3 or not k):
                self.balconies(w,bottom,top,slots)
            elif (self.seed>>12)%3==1:
                self.ribbons(w,bottom,top,slots)
            elif (self.seed>>13)%4==1 and not major:
                # Solid service spine, vents and stone return visibly
                # separate the end bay from the occupied floor plates.
                u=.12 if self.seed%2 else length*.68
                v=u+min(4.5,length*.26)
                w.box(u,v,bottom,top,.01,.84,self.tile,STONE)
                w.face(u+.18,v-.18,bottom+.27,top-.23,.849,'565653',VENT)
            else:
                self.verticals(w,bottom,top,slots)
