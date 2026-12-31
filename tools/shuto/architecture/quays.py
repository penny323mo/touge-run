"""Close riverfront buildings on measured lots around the old Gofukubashi merge.

The service faces in driving photographs have deep ventilation slots, tank
screens and tight, irregularly occupied windows. Keep this relief on the sides
visible from the elevated carriageway. No facade textures or advertising.
"""
import numpy as np

import finishes as mat
from nihonbashi import bays
from stock import walls, METAL, GLASS, WARM, COOL, VENT, STONE, TILE


def machinery(mesh, b, start, cladding):
    """Retain the individual outlines of roof lifts and mechanical enclosures."""
    for tier, (top, plans) in enumerate(b.levels[start:], start):
        bottom = b.levels[tier-1][0]
        for plan in plans:
            mesh.cap(plan,top,'656765')
            for w in walls(mesh,plan):
                w.face(0,w.length,bottom,top,0.,cladding,STONE,.72)
                if w.length>3.7 and top-bottom>1.41:
                    w.face(.41,w.length-.41,bottom+.7,min(top-.48,bottom+2.3),
                           .054,'465053',VENT)
                    w.box(0,w.length,top-.19,top,0.,.16,'81888b',METAL,caps=False)


def graphite(mesh, b):
    """Narrow dark office block showing two small openings on the west end."""
    top,(plan,) = b.levels[0]
    mesh.cap(plan,top,'535a60')
    lo = b.base+4.54
    floors = b.row['f']-1
    pitch = (top-lo)/floors
    for w in walls(mesh,plan):
        width = w.length
        w.face(0,width,b.base-1.34,lo,0.,'45443e',STONE)
        w.face(0,width,lo,top,0.,'42474b',TILE,.8)
        w.box(0,width,top-.30,top,0.,.21,'596468',METAL,caps=False)
        if w.dx>.8:
            w.box(.22,.46,lo,top-.2,.0,.19,'6d797e',METAL)
            w.face(.56,1.,lo+.19,top-.63,.056,'2c3035',VENT)
            continue
        count = max(1,round(width/3.26))
        step = width/count
        if width>15.:
            b.storefront(w,b.base,lo)
        for k in range(count):
            x = (k+.50)*step
            half = step*(.164 if count<3 else .215)
            for j in range(floors):
                sill = lo+(j+.26)*pitch
                head = sill+pitch*.51
                tag = (GLASS,GLASS,GLASS,COOL,GLASS,WARM,GLASS)[(k//2+3*j)%7]
                w.face(x-half-.11,x+half+.11,sill-.083,head+.119,.045,'283030',METAL)
                tint = ('293b43','39464d','293238','394455')[(k+3*j)%4]
                w.face(x-half,x+half,sill,head,.093,tint,tag)
                if tag==GLASS and (k+5*j)%3:
                    lower = head-pitch*(.18 if (k+5*j)%3==1 else .32)
                    w.face(x-half+.023,x+half-.023,lower,head-.05,.121,'5f676a',VENT)
                w.face(x-half,x+half,head-.50,head-.44,.148,'808583',METAL)
                w.box(x-half-.135,x-half-.018,sill-.046,head+.079,0.,.204,'4b5053',METAL)
                w.box(x+half+.018,x+half+.135,sill-.046,head+.079,0.,.204,'4b5053',METAL)
                w.box(x-half-.1,x+half+.1,sill-.105,sill,.0,.226,'60635d',METAL,caps=False)
        if width>12.:
            for x in np.arange(2,count,3)*step:
                w.box(x-.05,x+.05,lo,top,.0,.138,'5a6468',METAL)
            for j in range(2,floors,2):
                h = lo+j*pitch
                w.face(0,width,h-.079,h+.016,.057,'242d2e',METAL)
    machinery(mesh,b,1,'52595b')


def service_front(mesh, b):
    """Finned office skin and adjacent recessed galleries below the roof line."""
    top,(plan,) = b.levels[0]
    mesh.cap(plan,top,'605c58')
    gallery = b.id=='874ae7cd'
    start = b.base+4.11
    count = max(2,round((top-start)/3.65))
    rise = (top-start)/count
    for w in walls(mesh,plan):
        span = w.length
        w.face(0,span,b.base-1.5,start,0.,'594f48',STONE)
        if span>7. and (w.dx<-.5 or w.dz<-.5):
            b.storefront(w,b.base,start)
        if gallery:
            bays(w,b,start,top,round(span/3.24),count,'936556',mat.BALCONY)
            if w.dx<-.8 or w.dz<-.8:
                for j in range(count):
                    y = start+rise*j
                    w.box(.10,span-.10,y-.14,y+.13,0.,.92,'b39b89',STONE)
                    w.face(.12,span-.12,y+.13,y+.76,.79,'796b59',METAL,.68)
                    w.box(.1,span-.1,y+.89,y+.98,.745,.864,'c5b8a5',METAL,caps=False)
                    for x in np.linspace(.2,span-.2,1+round(span/1.63)):
                        w.face(x-.038,x+.038,y+.09,y+.90,.838,'594d42',METAL)
        else:
            bays(w,b,start,top,round(span/1.67),count,'657279',mat.CURTAIN)
            if w.dx<-.8 or w.dz<-.8:
                # Project the lighter extrusions through the dark spandrels.
                # At an oblique angle these hide and reveal the windows in turn.
                cols = round(span/1.67)
                for k in range(cols+1):
                    x = .17+(span-.34)*k/cols
                    w.box(x-.107,x+.107,start-.24,top,.0,.544,'bbb9ad',METAL)
                for j in range(count):
                    y = start+rise*j
                    w.box(0,span,y-.23,y+.33,0.,.27,'928d82',METAL,caps=False)
                    if j%3==1:
                        w.face(.19,span-.19,y+.33,y+.94,.068,'3a4246',VENT)
        w.box(0,span,top-.29,top,0.,.35,'a7a299',METAL,caps=False)
    machinery(mesh,b,1,'847e76' if gallery else 'a7acaa')


def post_office(mesh, b):
    """North-facing white metal panels, paired slots and dark granite base."""
    bottom = b.base
    total = b.levels[1][0]-bottom
    # The parcel steps back after the third upper row. Align the glazing on
    # both halves of the block, including the face looking upstream.
    for i,(top,plans) in enumerate(b.levels[:2]):
        for plan in plans:
            mesh.cap(plan,top,'767571')
            for w in walls(mesh,plan):
                width = w.length
                if i==0:
                    w.face(0,width,bottom-1.55,bottom+4.45,0.,'4c4643',STONE)
                    if width>11.:
                        bays(w,b,bottom+4.45,bottom+7.16,round(width/2.65),1,
                             '353c40',mat.CURTAIN)
                    else:
                        w.face(0,width,bottom+4.45,bottom+7.16,0.,'303638',GLASS)
                    start = bottom+7.16
                else:
                    start = bottom
                if w.dz>.4 or w.dx<-.76:
                    bays(w,b,start,top,round(width/2.7),round((top-start)/3.9),
                         'cecac1',mat.RIBBON)
                    continue
                pitch = (top-start)/(2 if i==0 else 4)
                w.face(0,width,start,top,0.,'c7c8c3',METAL,.83)
                count = max(1,round(width/5.9))
                size = width/count
                for j in range(2 if i==0 else 4):
                    sill = start+pitch*(j+.31)
                    head = sill+pitch*.465
                    for k in range(count):
                        u = size*k+.31
                        v = size*(k+1)-.31
                        tag = (GLASS,GLASS,COOL,GLASS,WARM,GLASS)[(k+5*j+2*i)%6]
                        w.face(u,v,sill,head,.052,'2e3842',tag)
                        for x in np.linspace(u,v,5)[1:-1]:
                            w.face(x-.042,x+.042,sill,head,.105,'565653',METAL)
                    w.box(0,width,sill-.12,sill,.0,.16,'9c9e9d',METAL,caps=False)
                for x in np.linspace(0,width,count*2+1)[1:-1]:
                    w.face(x-.026,x+.026,start,top,.018,'969791',METAL)
                if w.dx>.96 and width>30.:
                    # The red vertical strip returns at the floor break.
                    x = width*.30
                    low = start if i else b.base+total*.25
                    high = top-1.06 if i else top
                    w.box(x-.38,x+.38,low,high,.0,.42,'a42222',METAL)
                    if i:
                        w.face(x-.275,x+.275,high-.8,high-.39,.444,'f2e7d2',STONE)
        bottom=top
    machinery(mesh,b,2,'8d908e')
