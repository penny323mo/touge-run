"""Build a display-only atlas with the road distance of every edge preserved."""
from routes import *
from collections import defaultdict
from shapely.geometry import LineString
grades=read("survey.json")['routes']
out={'zones':{},'routes':{}}
for zone,z,box,tiles in grid():
    x0,y0,x1,y1=box
    out['zones'][zone]={'tiles':[[i,j] for i,j in tiles], 'z':z,
        'origin':[round(x0,8),round(y0,8)],'size':[round(256*(x1-x0),3),round(256*(y1-y0),3)]}
for name,edges,length,line in routes():
    zone=name if name in ZOOM else 'tst'
    ref=out['zones'][zone]
    x0,y0=ref['origin']
    points=[];sections=[];levels=[]
    for k,(s,street,code,level,coords) in enumerate(edges):
        end=edges[k+1][0] if k+1<len(edges) else length
        if not sections or street!=sections[-1][1]:
            sections.append([round(s,2),street])
        if level!=0:levels.append([round(s,2),round(end,2),level])
        guide=LineString(coords).simplify(.3)
        # Preserve each official section length in distance, even where the drawing was simplified.
        dist=0.0;prev=None
        for j,p in enumerate(guide.coords):
            if j:dist+=math.dist(prev,p)
            prev=p
            if not j and points:continue
            x,y=tile(*p,ref['z'])
            points.append([round(s+(end-s)*dist/guide.length,3),round((x-x0)*256,2),round((y-y0)*256,2)])
    assert all(b[0]>a[0] for a,b in zip(points,points[1:]))
    assert all(0<x<ref['size'][0] and 0<y<ref['size'][1] for s,x,y in points)
    assert abs(points[-1][0]-length)<.01
    print(name,len(points),[round(m[0]) for m in sections],levels[:3])
    out['routes'][name]=dict(zone=zone,length=round(length,2),sections=sections,segments=len(edges),points=points,levels=levels,
                            checks=grades[name])
(home/'atlas.json').write_text(json.dumps(out,ensure_ascii=False,separators=(',',':'))+'\n')
