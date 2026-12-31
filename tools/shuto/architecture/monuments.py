"""Original landmark details anchored to the Tokyo survey in local metres."""
import math

import numpy as np
import shapely as sh

import finishes as mat
from stock import (Wall,walls,tint,MATTE,METAL,GLASS,WARM,COOL,LIGHT,HIGH,OFFICE,
                   VENT,STONE,TILE,SIGN)


def bar(m,a,b,r,col,code=METAL,tip=None):
    """Tapered square member with open, normally embedded ends."""
    x,y=np.asarray(a),np.asarray(b)
    line=y-x
    length=np.linalg.norm(line)
    if length<.01:
        return
    line=line/length
    axis=np.eye(3)[int(np.argmin(abs(line)))]
    u=np.cross(line,axis)
    u/=np.linalg.norm(u)
    v=np.cross(line,u)
    axes=[u+v,v-u,-u-v,u-v]
    q = r if tip is None else tip
    for i,j in zip(axes,axes[1:]+axes[:1]):
        m.quad((x+j*r,x+i*r,y+i*q,y+j*q),col,code)


def course(m,points,colour,code=METAL):
    for k in range(len(points)):
        m.quad((points[k-1][0],points[k][0],points[k][1],points[k-1][1]),colour,code)


def cone(m,center,y0,y1,r0,r1,col,code=METAL,n=16,phase=0.):
    u,w=center
    angles=np.arange(n)*math.tau/n+phase
    strips=[((u+r0*math.cos(a),y0,w+r0*math.sin(a)),
             (u+r1*math.cos(a),y1,w+r1*math.sin(a))) for a in angles]
    course(m,strips,col,code)


def xy(centre,angle):
    u,w=centre
    c,s=math.cos(angle),math.sin(angle)
    def plan(a,b):
        return (u+c*a-s*b,w+s*a+c*b)
    return plan


def rect(plan,left,right,front,back):
    return sh.Polygon([plan(a,b) for a,b in
                       [(left,front),(right,front),(right,back),(left,back)]])


def sloped(m,lower,h0,upper,h1,col,code):
    strips=[((u,h0,v),(x,h1,z)) for (u,v),(x,z) in zip(lower,upper)]
    course(m,strips,col,code)


def TokyoTower(m,b):
    """Two open trusses around the elevator spine and a 333 m tapered antenna."""
    low=b.levels[0][1][0]
    hull=low.minimum_rotated_rectangle
    points=np.asarray(hull.exterior.coords)
    diff=np.diff(points,axis=0)
    axis=diff[np.argmax(np.linalg.norm(diff,axis=1))]
    angle=math.atan2(axis[1],axis[0])
    top=max(b.levels[-1][1],key=lambda p:p.area).centroid
    centre=top.x,top.y
    plan=xy(centre,angle)
    y=b.base
    vermilion='eb461f'
    white='f2ebd8'
    # Square section, including the flared base below the lower arch.
    def pillar(altitude):
        return float(np.interp(altitude,[0,17,35,48,67,85,106,131,153,180,201,232,252,274],
                                [46.9,39.7,32.1,27.5,22.2,18.6,15.0,12.,10.4,8.9,7.5,5.7,4.,2.6]))
    def point(k,h,q=1.):
        i,j=((-1,-1),(1,-1),(1,1),(-1,1))[k%4]
        radius=pillar(h)*q
        x,z=plan(i*radius,j*radius)
        return (x,y+h,z)
    def deck(h,r,cut):
        return [plan(a,c) for a,c in [(-r+cut,-r),(r-cut,-r),(r,-r+cut),(r,r-cut),
                                      (r-cut,r),(-r+cut,r),(-r,r-cut),(-r,-r+cut)]]
    m.solid(low,y-1.7,y+20.6,'d4c4ab',OFFICE,'b6aa94')
    for wall in walls(m,low):
        wall.box(.2,wall.length-.2,y+18.2,y+19.6,0.,.36,'b44932',MATTE)
        for x in np.arange(1.8,wall.length-1.,3.7):
            wall.box(x,x+.37,y+.3,y+18.2,.0,.64,'deceb3',STONE)
    spine=rect(plan,-2.72,2.72,-2.72,2.72)
    m.solid(spine,y+20.4,y+242.,'53494a',GLASS)
    for w in walls(m,spine):
        for i in [0.,2.66,5.22]:
            w.box(i,i+.20,y+20.4,y+242.,0.,.25,'b94322',METAL)
    levels=[0,16,33,48,62,76,89,102,114,124,132,151,161,172,181,189,197,205,212,220,227,234,241,250,258,267,274]
    for k in range(4):
        for j,(a,c) in enumerate(zip(levels,levels[1:])):
            color = white if 181<=a<212 else vermilion
            shell = (.86 if a<40 else .91 if a<112 else .94)
            # Separate inner and outer chords leave daylight through the leg.
            weight = max(.26,pillar(a)*.046)
            bottom,upper=point(k,a),point(k,c)
            bar(m,bottom,upper,weight,color,LIGHT,tip=max(.25,pillar(c)*.046))
            if a<132:
                inside0,inside1=point(k,a,shell),point(k,c,shell)
                bar(m,inside0,inside1,weight*.64,'bc381c')
                bar(m,inside0,upper,weight*.38,'bf381e')
                bar(m,bottom,inside1,weight*.28,'bb3518')
            if a>=33:
                bar(m,bottom,point(k+1,a),min(.68,weight*.79),color,LIGHT)
            if a>=48 and (a<132 or a>=151) and not 241<=a<250:
                if a<114:
                    mid=.5*(np.array(point(k+1,a))+np.array(bottom))
                    high=.5*(np.array(point(k+1,c))+np.array(upper))
                    bar(m,mid,high,.27,color)
                    for foot,head in [(bottom,upper),(point(k+1,a),point(k+1,c))]:
                        bar(m,foot,high,.235,color,LIGHT)
                        bar(m,mid,head,.235,color)
                else:
                    r=min(.39,max(.16,pillar(a)*.03))
                    bar(m,bottom,point(k+1,c),r,color,LIGHT)
                    bar(m,upper,point(k+1,a),r,color)
        # Deep braced entrance arches between the four splayed feet.
        prev=None
        for j in range(15):
            t=j/14
            h=9.+34.*math.sin(math.pi*t)**.78
            v=(1.-t)*np.asarray(point(k,h))+t*np.asarray(point(k+1,h))
            if prev is not None:
                bar(m,prev,v,.59,vermilion,LIGHT)
            prev=v
            if j%2 and 1<j<13:
                at=(1.-t)*np.asarray(point(k,48))+t*np.asarray(point(k+1,48))
                bar(m,v,at,.32,vermilion)
    # Lower observation floors and the chamfered lip of the main box.
    bands=[(125,12.,'c83e21',METAL),(128,13.7,vermilion,LIGHT),(132,14.05,vermilion,METAL),
           (134,14.3,white,METAL),(136,14.7,white,METAL),(140.8,15.,'537583',COOL),
           (141.8,15.36,white,LIGHT),(146.7,15.45,'425860',GLASS),(148.1,15.6,white,METAL),
           (150.1,15.7,'435763',COOL),(151.,15.45,white,METAL),(151.45,14.,'70706f',MATTE)]
    for (a,r0,_,_),(c,r1,col,code) in zip(bands,bands[1:]):
        sloped(m,deck(a,r0,3.4),y+a,deck(c,r1,3.4),y+c,col,code)
    m.cap(sh.Polygon(deck(151.45,14.,3.4)),y+151.45,'816c60')
    for panel in walls(m,sh.Polygon(deck(0,15.6,3.4))):
        for u in np.arange(.2,panel.length,2.15):
            panel.box(u-.05,u+.07,y+135.,y+150.2,-.01,.09,'c9d4ce',METAL,caps=False)
    # Broad top deck, slotted microwave platforms, then the narrower mast.
    mast=[(239,4.9,'cbd3c4',METAL),(242,6.7,white,METAL),(243.5,7.7,white,METAL),
          (247.3,7.3,'758e9b',GLASS),(248.3,7.4,white,LIGHT),(251.2,6.25,'87999d',COOL),
          (252.1,6.9,white,METAL),(255,5.,white,METAL),(262.,4.84,white,METAL),
          (265.,4.2,vermilion,LIGHT),(271.,3.1,vermilion,METAL),(278.,2.45,vermilion,METAL),
          (282.,2.1,'a79f91',METAL),(299.,1.55,white,METAL),(310.,1.25,vermilion,LIGHT),
          (323.,.83,white,METAL),(332.,.67,vermilion,METAL),(333.,.31,'ff6842',LIGHT)]
    for (a,r0,_,_),(c,r1,col,code) in zip(mast,mast[1:]):
        cone(m,centre,y+a,y+c,r0,r1,col,code,n=16)
    for h,r in [(133.,16.),(151.5,14.),(154.,12.),(226.,8.),(240.,7.),(257.,6.),(260.,5.5),(278.,3.)]:
        cone(m,centre,y+h,y+h+.46,r,r,'d9d4c5',METAL,n=16)


def budokan(m,b):
    """Faceted copper roof of the octagonal hall above Kitanomaru Park."""
    # Three sides of the survey include an annexe. Use the centre of the
    # regular eight sided main roof, not the centroid of the annexed footprint.
    centre=(-491.85,-4482.5)
    base=b.base
    start=math.radians(34.3)
    rings=[(0.,46.5,'92836c',STONE),(6.2,47.,'a8997c',STONE),
           (8.4,48.,'373e40',GLASS),(9.1,50.,'b8ad94',MATTE),(9.62,50.,'8a867c',METAL),
           (10.1,46.,'656e69',METAL),(15.7,46.,'4b5454',GLASS),(16.45,53.,'655647',MATTE),
           (17.,53.4,'c0b597',METAL),(17.9,52.2,'365c5e',MATTE),(20.8,35.,'517e7b',METAL),
           (25.1,20.,'609088',METAL),(31.8,7.9,'68958d',METAL),(32.8,5.9,'567e77',METAL),
           (34.4,5.7,'313d3b',VENT),(35.,7.,'a99257',METAL),(37.,2.8,'59817a',METAL),
           (37.5,1.3,'b5a15b',METAL),(38.2,1.2,'ba9145',METAL),(39.6,1.92,'f3cd78',METAL),
           (40.5,1.45,'dcb65f',METAL),(42.,.07,'f8df96',METAL)]
    for (a,r0,_,_),(c,r1,col,code) in zip(rings,rings[1:]):
        cone(m,centre,base+a,base+c,r0,r1,col,code,n=8,phase=start)
        if 17<=a<32:
            for j in range(8):
                phi=start+math.tau*j/8
                def ridge(x,h):
                    return (centre[0]+x*math.cos(phi),base+h+.1,centre[1]+x*math.sin(phi))
                bar(m,ridge(r0,a),ridge(r1,c),.22,'84aa9d')
    for j in range(8):
        phi=start+math.tau*j/8
        x,z=centre[0]+46.*math.cos(phi),centre[1]+46.*math.sin(phi)
        bar(m,(x,base-1.6,z),(x,base+17.,z),.64,'ada491',STONE)


def palace(m,b):
    """Two offset office wings, deep horizontal screens and two white cores."""
    base=b.base
    roof=b.levels[0][0]
    plan=xy((198.4,-4217.),math.radians(10.39))
    for x0,x1,z0,z1 in [(-101.,24.,-25.10,-1.92),(-50.,101.,1.94,25.11)]:
        shape=rect(plan,x0,x1,z0,z1)
        m.solid(shape,base-1.7,base+3.7,'948a7f',STONE,'6a6256')
        for wall in walls(m,shape):
            n=wall.length
            if n<30.:
                wall.face(0,n,base+3.7,roof,0.,'6f705f',TILE,.68)
                wall.box(.1,n*.29,base+3.4,roof+.51,.02,.51,'777569',TILE)
                wall.box(n*.65,n-.1,base+3.4,roof+.52,.02,.5,'6a695d',TILE)
                wall.box(n*.29,n*.515,base+3.4,roof+2.67,.0,.76,'744533',TILE)
                wall.face(n*.515,n*.65,base+3.77,roof-.1,.024,'27343d',GLASS)
                for k in range(10):
                    y=base+3.78+(roof-base-3.78)*k/9.
                    wall.box(n*.52,n*.65,y-.18,y+.15,.04,.33,'474842',METAL)
                    wall.face(.14,n*.286,y-.071,y+.071,.53,'575649',METAL)
                    wall.face(n*.66,n-.1,y-.071,y+.071,.52,'4b4e49',METAL)
                for k in range(4):
                    u=n*(.299+k*.068)
                    wall.face(u,u+.085,base+3.51,roof+2.52,.78,'8c614a',TILE)
                continue
            # Broad reflected strips recessed behind bronze brise-soleil.
            wall.face(0,n,base+3.68,roof,0.,'6d7474',mat.LOUVRE,.75,mat.grid(b.seed,round(n/1.525),9))
            for level in range(9):
                y=roof-(level+1)*(roof-base-3.7)/9.
                wall.box(.03,n-.03,y,y+.91,0.,.89,'696766',METAL,caps=False)
                wall.face(.15,n-.15,y+.93,y+1.18,.92,'353637',METAL)
                wall.box(.1,n-.1,y+1.25,y+1.36,.22,1.12,'918f89',METAL,caps=False)
                if level in (0,3,6,8):
                    for j in range(3):
                        u=1.34+((level*17+j*11+3)%26)/30.*n
                        wall.face(u,u+3.5,y+1.56,y+3.79,.095,'766f61',WARM)
            for u in np.arange(1.5,n,3.05):
                wall.face(u-.054,u+.054,base+3.88,roof,.071,'384049',METAL)
                wall.box(u-.05,u+.05,base+3.7,roof+1.02,.78,1.06,'4a4845',METAL)
            wall.box(.0,n,roof-.25,roof+.78,.04,.95,'514f4a',METAL)
        m.cap(shape,roof,'928875')
        for i in range(6):
            x=x0+4.+i*(x1-x0-9.)/6.
            m.solid(rect(plan,x,x+9.,z0+3,z0+5.5),roof,roof+.38,'787568',MATTE,'647250')
    # Survey fixes both cylinder centres. The cores are fluted shafts with
    # dark slits in white panels, a distinct silhouette from either approach.
    for poly in b.levels[-1][1]:
        center=poly.centroid.x,poly.centroid.y
        high=b.roof-(.49 if center[0]<180 else 0.)
        radius=math.sqrt(poly.area/math.pi)+.045
        cone(m,center,base-.88,high,radius-.2,radius-.2,'747470',METAL,n=48)
        for i in range(72):
            x=i*math.tau/72
            def corner(angle,r):
                return (center[0]+math.cos(x+angle)*r,center[1]+math.sin(x+angle)*r)
            a,c=corner(-.035,radius+.11),corner(.035,radius+.11)
            w=Wall(m,a,c)
            w.box(0.,w.length,base-.40,high-.18,-.41,0.,'bfc4bd',TILE)
            for k in [0,1,2,3]:
                y=high-1.15*k-1.
                w.face(.04,w.length-.04,y,y+.6,.022,'939a99',VENT)
        for step in range(11):
            y=base+3.7+(high-base-8.)*step/11
            cone(m,center,y,y+.14,radius+.18,radius+.18,'c9cac5',MATTE,n=36)
        m.cap(sh.Point(center).buffer(radius-.23,quad_segs=14),high-.1,'606568')
        for k in range(4):
            p=xy(center,.24+k*1.35)
            x,z=p(5.94,0.)
            cone(m,(x,z),high-.44,high+2.8,.86,.78,'7e8685',METAL,n=8)
            bar(m,(x,high+1.2,z),(x,high+5.4+k*.55,z),.064,'acafab')
        # Link podiums and the cores above the street on the public side.
        u,w=(-54.,12.) if center[0]<180. else (28.,-11.)
        m.solid(rect(plan,u-5.,u+5.,w-3.,w+3.),base+3.5,roof-1.2,'5d6463',HIGH,'9a9483')
        x,z=plan(u,w)
        cone(m,(x,z),base+5.9,base+8.45,8.8,1.54,'5d6463',METAL,n=20)


def temple(m,b):
    """Zōjō-ji roof ridges, curved copper eaves and a cloister plinth."""
    shape=b.levels[0][1][0]
    y=b.base
    for wall in walls(m,shape):
        wall.face(0.,wall.length,y-1.7,y+10.6,0.,'cebd9f',STONE,.81)
        if wall.length>6:
            for x in np.arange(1.,wall.length-.4,4.7):
                wall.box(x-.18,x+.18,y+.25,y+10.55,0.,.55,'7c4330',MATTE)
            wall.box(.04,wall.length-.04,y+9.86,y+10.84,.05,1.18,'4b554e',METAL)
    m.cap(shape,y+10.53,'676f65')
    c=b.levels[-1][1][0].centroid
    point=xy((c.x,c.y),.120)
    # Four side halls occupy separate roof polygons in the survey. Draw the
    # hipped copper roofs over their own footprint and keep the courtyards.
    for p in b.levels[1][1]:
        if p.area>1000.:
            continue
        lower = sh.orient_polygons(p.minimum_rotated_rectangle)
        upper = sh.affinity.scale(lower,xfact=.20,yfact=.43,origin='center')
        m.solid(p,y+10.5,y+12.35,'d5c4ac',STONE)
        sloped(m,list(lower.exterior.coords)[:-1],y+12.18,
               list(upper.exterior.coords)[:-1],y+17.7,'485c59',METAL)
        m.cap(upper,y+17.7,'455854')
        for w in walls(m,lower):
            w.box(0.,w.length,y+11.5,y+12.24,0.,.49,'724335',MATTE)
    main=rect(point,-19.,19.,-21.,21.)
    m.solid(main,y+9.,y+22.,'9b5737',MATTE)
    for w in walls(m,main):
        length=w.length
        w.face(.06,length-.06,y+11.,y+20.,.065,'432d28',MATTE)
        for j in range(10):
            x=.42+(length-.84)*j/9.
            w.box(x-.31,x+.31,y+10.52,y+21.74,.03,1.12,'a94e30',MATTE)
            w.box(x-.61,x+.61,y+19.47,y+20.25,.02,1.35,'dcb184',MATTE)
            if j<9:
                left=x+.41
                right=left+(length-.84)/9.-.82
                w.face(left,right,y+12.36,y+17.5,.10,'927452',METAL)
                w.face(left,right,y+17.84,y+19.3,.09,'ded1aa',MATTE)
        for level in (11.45,17.51,19.4):
            w.box(0.,length,y+level,y+level+.27,.02,.6,'9a4029',MATTE)
    m.solid(rect(point,-12.,12.,-15.,15.),y+22.,y+29.,'714232',MATTE)
    for w,h in [(22.,22.),(18.,29.)]:
        ends={-1:[],1:[]}
        for side in (-1.,1.):
            x=side*w
            prev=None
            for t in np.linspace(-1.,1.,15):
                ridge=point(0.,15.*t)
                crest=(ridge[0],y+h+9.9+1.12*float(t)**6,ridge[1])
                hip=point(x*.52,21.*t)
                knee=(hip[0],y+h+2.9+1.73*float(t)**6,hip[1])
                end=point(x*1.16,25.*t)
                eave=(end[0],y+h-.75+2.3*float(t)**6,end[1])
                now=(crest,knee,eave)
                if prev:
                    for j in (0,1):
                        q=(prev[j],now[j],now[j+1],prev[j+1])
                        m.quad(q if side<0 else q[::-1],'485c59',METAL)
                    bar(m,prev[2],eave,.37,'7b4231',MATTE)
                    if side>0:
                        bar(m,prev[0],crest,.42,'9ca189',METAL)
                if abs(t)>.999:
                    ends[int(t)].append(now)
                prev=now
        # Sloping end cheeks meet the long eaves at the four lifted hips.
        for sign,(left,right) in ends.items():
            crest=left[0]
            knee=point(0.,sign*20.2)
            lip=point(0.,sign*25.)
            middle=(knee[0],y+h+3.88,knee[1])
            edge=(lip[0],y+h+.24,lip[1])
            for side in (left,right):
                for a,c in [(side[0],side[1]),(side[1],side[2]),(side[2],edge)]:
                    bar(m,a,c,.30,'8e9b87',METAL)
                tri=[(crest,side[1],middle),(middle,side[1],edge),(side[1],side[2],edge)]
                faces=np.array(tri)
                n=np.cross(faces[:,1]-faces[:,0],faces[:,2]-faces[:,0])
                faces[n[:,1]>0]=faces[n[:,1]>0,::-1]
                m.triangles(faces,'485c59',METAL)


def jp_tower(m,b):
    """Azabudai Hills, rounded walls rising into the tilted petal crown."""
    low=b.base-1.85
    for top,polys in b.levels[:-1]:
        for p in polys:
            for w in walls(m,p):
                b.shell(w,low,top)
                if w.length>14:
                    w.box(.0,w.length,top-.58,top,0.,.46,'91a598',METAL)
            m.cap(p,top,'77836a')
        low=top
    roof=b.levels[-1][1][0]
    center=roof.centroid
    p=xy((center.x,center.y),math.radians(25.9))
    ring=[]
    for i in range(4):
        phi=math.pi*(i+.5)*.5
        x,z=math.copysign(25.,math.cos(phi)),math.copysign(25.,math.sin(phi))
        for theta in np.linspace(0.,math.pi*.5,9):
            a=i*math.pi*.5+theta
            ring.append(p(x+13.65*math.cos(a),z+13.65*math.sin(a)))
    top=b.base+330.
    # Warm slender edge rails between the four dark curved faces.
    for j in range(len(ring)):
        w=Wall(m,ring[j-1],ring[j])
        length=w.length
        e0=top-10.1+10.1*math.sin(math.pi*(j-1)/18+.89)**2
        e1=top-10.1+10.1*math.sin(math.pi*j/18+.89)**2
        w.face(0,length,low,top-14.,0.,'5e7888',GLASS,.76)
        n=round((top-14.-low)/4.06)
        for k in range(n):
            y=low+(top-14.-low)*k/n
            tone='343e48' if k%7 else '768487'
            w.face(0.,length,y,y+.88,.062,tone,METAL)
            if k in (2,8,16,24,32,40,48,56,61):
                w.face(.02,length-.02,y+.37,y+.69,.08,'b7a786',SIGN if j%4==0 else METAL)
        m.quad((w.point(0.,top-14.),w.point(length,top-14.),w.point(length,e1),w.point(0.,e0)),
               '708288',GLASS)
        bar(m,w.point(0.,e0,.11),w.point(length,e1,.11),.24,'d8b984',SIGN)
        if length>12.:
            for k,u in enumerate(np.linspace(.32,length-.32,22)):
                edge=e0+(e1-e0)*u/length
                w.box(u-.055,u+.055,low+.05,edge,.0,.27,'959fa2',METAL)
                if k==11:
                    w.box(u-.45,u+.45,low+.04,edge,0.,.65,'c4af86',SIGN)
        else:
            w.face(.02,.14,low,e0,.077,'8d989e',METAL)
    m.cap(sh.Polygon(ring),top-10.12,'536468')


# Structural rhythm comes from the principal elevation rather than the
# order of buildings along the road. Bronze, aluminium and glass are kept
# separate so dawn, rain and reflected sky can all change independently.
STYLE = {
    '1867a421': ('apartment','c2b9a8','475963',3.10),
    'fbf728df': ('waist','9eb8c1','385468',4.42),
    '96c9d242': ('ribbed','c5cbd0','4b6d82',4.45),
    '6006c155': ('bands','b3c0c8','617488',4.30),
    'e9cf689b': ('blade','c5c6c5','415667',4.22),
    '5545a210': ('blade','97a5ac','526e7d',4.20),
    '46d4fde0': ('green','9dada5','406e61',4.29),
    '70d589f5': ('arc','909689','425761',3.93),
    '5114fe31': ('blade','c2c7c5','637985',4.41),
    '051c4801': ('screen','e9e1cd','909184',4.1),
    '3dc2d170': ('gallery','c3c3b9','47545e',4.2),
    '29ca007f': ('ribbed','c2c6c2','557282',4.25),
    '1902e359': ('blade','9eafb6','385976',4.25),
    '71e4dcdd': ('blade','8498a6','37516a',4.25),
    'd07a05ac': ('bands','bec8c6','496273',4.32),
    '27d27cc1': ('bands','858982','44535c',4.64),
    '60a2bd45': ('arc','bdb09c','525555',4.1),
    '76445d39': ('green','94aaa2','345e64',4.40),
    'adbbc1eb': ('sail','93a3ac','5a7a8b',4.08),
    'a9f2c24c': ('ribbed','a0afba','526987',4.45),
    'c8cd1a8a': ('frame','aeb6b6','506475',4.60),
    'bd7748f9': ('apartment','b4a69a','53606a',3.6),
    '2ba068a7': ('frame','a5aebc','515f73',4.17),
}


def armour(m,b):
    """Folded metal corners and stepped crown of the Mori Tower at Roppongi."""
    top=b.roof
    ring=b.levels[-1][1][0]
    p=ring.centroid
    for w in walls(m,ring):
        # Fold each corner across the true survey chord. A sharper return
        # and a sloping shoulder break the silhouette above the viewing floor.
        l=w.length
        if l<1.8:
            continue
        def crest(u):
            x,z=w.xz(u)
            angle=math.atan2(z-p.y,x-p.x)
            return top-6.7+11.36*(.5+.5*math.cos(4.*angle+1.95))
        left,mid,right=[crest(u) for u in (0,l*.5,l)]
        for u,v,y0,y1,d0,d1,col in ((0.,l*.5,left,mid,.12,1.6,'8f9ea9'),
                                      (l*.5,l,mid,right,1.6,.12,'b0bdc4')):
            q=(w.point(u,top-22.,d0),w.point(v,top-22.,d1),
               w.point(v,y1,d1),w.point(u,y0,d0))
            m.quad(q,col,METAL)
            bar(m,q[3],q[2],.21,'b9c7ce')
        w.box(.04,.28,top-22.,left,.04,.73,'506774',METAL)
        w.face(0.,l,top-22.65,top-20.6,.91,'273949',GLASS)
        x,z=w.xz(l*.5)
        angle=math.atan2(z-p.y,x-p.x)
        if math.cos(angle*8.+.84)>.73:
            # Accent blade extending through multiple floor plates.
            w.box(l*.46,l*.54,b.base+51.,mid-.45,.05,1.72,'546879',METAL)
            w.face(l*.47,l*.49,b.base+51.,mid-.5,1.75,'bfced1',METAL)


def takebashi(m,b):
    """Slender exterior pilasters face the bend opposite Palaceside."""
    y=b.base
    # Broad lower wing and stepped shaft stay on independent roof plans.
    for tier,(top,plans) in enumerate(b.levels):
        base=y-(1.7 if tier==0 else 0.)
        for p in plans:
            m.cap(p,top,'737774')
            for wall in walls(m,p):
                width=wall.length
                if width<4.5 or tier==3:
                    wall.face(0,width,base,top,0.,'717674',VENT,.72)
                    continue
                levels=max(1,round((top-y)/3.81))
                n=max(2,round(width/1.95))
                uv=mat.grid(b.seed,n,levels,-(y-base)*levels*3./(top-y))
                wall.face(0,width,base,top,0.,'5c6666',mat.LOUVRE,.73,uv)
                look=np.dot(b.route.xz[b.station]-wall.xz(width*.5),[wall.dz,-wall.dx])
                if look<0. and width<40.:
                    continue
                # Deep horizontal returns and overhanging vertical knife fins
                # give the west and south elevations different shadow depth.
                for k in range(1,levels+1):
                    f=y+(top-y)*k/levels
                    wall.box(.015,width-.015,f-.43,f-.04,.0,.49,'585f60',METAL,caps=False)
                    wall.face(0.,width,f-.64,f-.44,.17,'272e31',VENT)
                for k in range(n+1):
                    u=.11+(width-.22)*k/n
                    col='838987' if k%4 else '697176'
                    wall.box(u-.083,u+.083,base+.02,top-.02,0.,.83,col,METAL)
                if tier==0 and width>16.:
                    wall.box(.06,width-.06,top-.36,top+.42,.0,.92,'94968b',STONE)
                    for start in np.arange(1.,width-1.,4.6):
                        wall.face(start-.31,start+.29,top-2.45,top-.47,.93,'45484b',VENT)
        y=top


def heritage(m,b):
    """Recessed masonry bays, projecting pediments and aged copper coping."""
    low=b.base
    bank=b.id=='55be59b9'
    for tier,(top,plans) in enumerate(b.levels):
        high=tier>=2
        for p in plans:
            cornice='536e64' if bank else '5f766d'
            m.cap(p,top,cornice if not high else '74766f')
            for w in walls(m,p):
                width=w.length
                y=low-(1.7 if not tier else 0.)
                h=top-low
                if width<2.5 or h<3.:
                    w.face(0,width,y,top,0.,'938e7e',STONE)
                    continue
                n=max(1,round(width/(3.51 if bank else 3.03)))
                levels=max(1,round(h/(4.62 if bank else 4.39)))
                uv=mat.grid(b.seed,n,levels,(y-low)*3.*levels/h)
                palette='9a9385' if bank else 'b8b1a0'
                w.face(0,width,y,top,0.,palette,mat.MASONRY,.73,uv)
                if width<5.5:
                    continue
                if not high:
                    w.box(.01,width-.01,top-.63,top-.14,.0,.65,'999080',STONE,caps=False)
                    w.box(.01,width-.01,top-.17,top+.34,.0,.88,cornice,METAL,caps=False)
                else:
                    w.box(.01,width-.01,top-.54,top+.06,.0,.51,'aca89d',STONE,caps=False)
                facing=np.dot(b.route.xz[b.station]-w.xz(width*.5),[w.dz,-w.dx])
                if facing<0 or high:
                    continue
                for k in range(n+1):
                    x=.19+(width-.38)*k/n
                    if k%2 and width<16.:
                        continue
                    r=.18 if k%4 else .28
                    w.box(x-r,x+r,low+.18,top-.54,.0,.58,'b4ac99',STONE)
                    w.box(x-r-.11,x+r+.11,top-1.19,top-.76,.04,.81,'9d998a',STONE)
                if width>15.:
                    w.box(.01,width-.01,low+.53,low+.73,.03,.59,'a59b85',STONE)
        low=top


def highrise(m,b):
    style,cladding,glass,step=STYLE[b.id]
    y=b.base-1.7
    for tier,(top,polys) in enumerate(b.levels):
        height=top-y
        stories=max(1,round(height/step))
        h=height/stories
        for shape in polys:
            m.cap(shape,top,tint(cladding,.74))
            for wall in walls(m,shape):
                width=wall.length
                if width<2.45 or height<3.:
                    wall.face(0,width,y,top,0.,cladding,METAL,.71)
                    continue
                front=wall.face
                block=wall.box
                # Curved frontage needs continuous spandrels even around
                # short chords. Long wings use regularly spaced mullions.
                facing=np.dot(b.route.xz[b.station]-wall.xz(width*.5),[wall.dz,-wall.dx])>0.
                close=facing and b.d<170.
                main=width>=8.4 and height>6.
                if (not main and style not in ('arc','sail','bands','apartment')) or not facing and b.d>240.:
                    b.shell(wall,y,top)
                    continue
                if style in ('bands','apartment','arc','gallery','screen'):
                    finish=mat.BALCONY if style=='apartment' else mat.RIBBON
                    if style in ('arc','screen'):
                        finish=mat.PIER
                    if b.id=='27d27cc1':
                        finish=mat.LOUVRE
                    cladding_col=cladding
                else:
                    finish=mat.CURTAIN
                    cladding_col=tint(glass,1.38)
                bays=mat.bays(width,finish)
                front(0,width,y,top,0.,cladding_col,finish,.76,mat.grid(b.seed,bays,stories))
                slot=1 if close or height<50 or b.id in ('6006c155','1867a421') else 2
                # Layers seen from the motorway catch the sun on the top
                # and are independently shaded under the projection.
                for k in range(0,stories,slot):
                    at=y+k*h
                    panel=min(h*.55,1.24 if style in ('arc','apartment') else .68)
                    if style=='apartment' and close and main:
                        block(.01,width-.01,at,at+.29,.01,.87,cladding,STONE,caps=False)
                        front(.02,width-.02,at+.29,at+1.09,.78,'586d76',GLASS)
                    elif style in ('ribbed','blade','green','frame'):
                        front(0.,width,at,at+panel,.041,tint(glass,.62),METAL)
                    elif main and close:
                        block(.0,width,at,at+panel,0.,.4,cladding,METAL,caps=False)
                    else:
                        front(0,width,at,at+panel,.067,cladding,METAL)
                    if style=='sail' and k%5==0:
                        front(.028,width-.036,at+panel,at+panel+.28,.091,'546571',METAL)
                    if close and main and step>=3.3 and (k+wall.length)%5.<1.8:
                        for a in range(2):
                            left=width*(.06+((b.seed+k*9+a*7)%13)*.051)
                            span=width*(.096+a*.081)
                            if left+span<width:
                                front(left,left+span,at+panel+.05,at+h-.18,.102,
                                      '605752' if a else '475c69',WARM if a else COOL)
                if not main:
                    continue
                if style=='apartment':
                    pitch=5.4
                elif style in ('ribbed','blade','green','sail'):
                    pitch=2.55
                elif style=='screen':
                    pitch=2.3
                else:
                    pitch=4.65
                n=max(2,min(42,round(width/pitch)))
                for j in range(n+1):
                    x=.21+(width-.42)*j/n
                    solid=style in ('screen','ribbed','blade','apartment')
                    r=.27 if style=='screen' else .13 if solid else .075
                    d=.88 if style in ('screen','apartment') else .59 if solid else .16
                    if j in (0,n) and style in ('blade','frame','waist'):
                        r,d=.4,1.05
                    if close or j%3==0:
                        block(x-r,x+r,y,top,0.,d,cladding,METAL)
                    else:
                        front(x-r,x+r,y,top,d*.4,cladding,METAL)
                if style=='frame':
                    bays=math.ceil(width/23.)
                    groups=max(1,round(height/36.))
                    for ix in range(bays):
                        a,c=(width*ix/bays,width*(ix+1)/bays)
                        for j in range(groups):
                            lo,hi=y+height*j/groups,y+height*(j+1)/groups
                            if (ix+j)%2:
                                lo,hi=hi,lo
                            bar(m,wall.point(a,lo,.8),wall.point(c,hi,.8),.37,cladding)
                if style in ('screen','gallery'):
                    for j in range(1,stories,2):
                        at=y+j*h
                        block(.05,width-.05,at-1.14,at+.3,0.,.96,cladding,STONE)
                if style in ('sail','green','ribbed','waist','blade'):
                    for k in range(8,stories,10):
                        at=y+k*h
                        front(.12,width-.12,at+.01,at+min(h,2.3),.21,'425260',VENT)
                if close:
                    # Extruded cornice. Avoid adding seams on tiny
                    # service walls and inside the original footprint.
                    block(.02,width-.02,top-.72,top+.06,0.,.62,cladding,METAL)
                    if b.id in ('5545a210','5114fe31','a9f2c24c','1902e359'):
                        front(.1,width-.1,top-.34,top-.095,.63,'f5d4a8',SIGN)
                if not tier and width>15 and b.d<45. and close and height>8.:
                    b.storefront(wall,b.base,top)
        y=top


def build(m,b):
    special={'7aff4a51':TokyoTower,'d4c6fe12':budokan,'b9cd8027':palace,
             'e1565e4f':temple,'433bc5b3':jp_tower,'36eafd32':takebashi,
             '55be59b9':heritage,'6c22d3d1':heritage}
    special.get(b.id,highrise)(m,b)
    if b.id=='6006c155':
        armour(m,b)
