"""Roadside cuts, stonework, bridge returns, the interchange and end island."""
from xml.etree import ElementTree as ET
from zipfile import ZipFile

import numpy as np
import shapely as sh

from earthworks import keyed_edge
from geo import local, unit, xyz
from layout import BRIDGES
from model import UP, front, point, screen_right, v3, vary
from pavilions import STEEL, STONE
from stops import WHITE, INK


def leaflet(mesh, rng, start, along, across, facing, colour):
    """A folded, round-shouldered leaflet, a few centimetres long."""
    width = across*rng.uniform(.22,.37)*np.linalg.norm(along)
    tip = start+along
    ridge = facing*rng.uniform(.004,.013)
    for k in (-1,1):
        knuckle = start+along*rng.uniform(.23,.43)+k*width-ridge
        curl = start+along*rng.uniform(.69,.84)+k*width*.69-ridge*.81
        mesh.patch([start,knuckle,curl,tip],facing,vary(colour,.93+.07*k),0,
                   shade=(.63,.86,1.08,.87))


def spill(mesh,rng,top,floor,n,u):
    """An uneven mat on the coping, with short pendulous stems and paired leaves."""
    trail = unit(floor-top)
    length = np.linalg.norm(floor-top)
    spread = rng.uniform(.21,.46)
    colour = np.array([.072,.113,.052])*rng.uniform(.68,1.08)
    # Root the back of each folded moss patch *inside* the coping.
    contour = np.linspace(-spread,spread,8)
    prior = None
    for t in contour:
        q = top+u*t
        f = (1.-(t/spread)**2)**.57
        width = f*rng.uniform(.155,.207)+.035
        foot = q-n*width-UP*.067
        fold = q+n*(.016+.047*f)+UP*(.008+f*rng.uniform(.031,.088))
        drip = q+trail*(width*rng.uniform(.34,.54))+n*.023
        if prior is not None:
            a,b,c = prior
            tint = vary(colour,rng.uniform(.81,1.09))
            mesh.patch([a,foot,fold,b],UP,tint,0,shade=(.32,.36,.97,.89))
            mesh.patch([b,fold,drip,c],n,tint,0,shade=(.91,.94,.50,.47))
        prior = (foot,fold,drip)
    for offset in rng.uniform(-spread*.72,spread*.72,rng.integers(2,4)):
        root = top+u*offset
        progress = min(length*.53,rng.uniform(.21,.69))
        count = max(3,round(progress/.091))
        drift = rng.uniform(-.13,.13)
        # The first node emerges from within the cap, never above it.
        prev = root-n*.085-UP*.025
        prev_half = u*.010
        turn = rng.choice([-1.,1.])
        for j in range(count+1):
            f = j/count
            sag = .072+.048*np.sin(f*np.pi)+rng.uniform(-.014,.014)
            tip = root+n*sag+trail*(progress*f)+u*(drift*f+rng.uniform(-.019,.019))
            if j==0:
                tip += UP*.055
            half = u*(.009-.006*f)
            mesh.patch([prev-prev_half,prev+prev_half,tip+half,tip-half],n+UP*(j==0),
                       [.071,.082,.035],0,shade=(.55,.78,.86,.73))
            leaf = (.84-.31*f)*rng.uniform(.078,.163)
            direction = unit(u*turn+trail*rng.uniform(.21,1.14)+n*rng.uniform(.13,.97))
            if j==count:
                direction = unit(trail+.36*n+.29*turn*u)
            hue = vary(colour,rng.uniform(.81,1.45))
            leaflet(mesh,rng,tip,direction*leaf,unit(np.cross(n,direction)),n,hue)
            if j==0 or rng.random()<.29:
                alt = unit(-u*turn*.82+trail*rng.uniform(-.43,.58)+.61*n)
                leaflet(mesh,rng,tip,alt*leaf*.87,unit(np.cross(n,alt)),n,vary(hue,.71))
            prev,prev_half = tip,half
            turn = -turn


def grate(mesh,rng,p,q,n,covered):
    """Inset dark cast grating with shallow slots across the width of a short lid."""
    axis = unit(q-p)
    length = np.linalg.norm(q-p)
    extent = length if covered else min(.86,length*.78)
    centre = (p+q)*.5+UP*.009
    half = axis*extent*.5
    edge = centre-half
    a,b = edge,centre+half
    iron = np.array([.192,.212,.205])*rng.uniform(.81,1.04)
    mesh.patch([a,b,b-n*.517,a-n*.517],UP,iron,1,shade=(.88,.96,.78,.72))
    for distance in np.linspace(.078,extent-.078,round(extent/.112)):
        slot = edge+axis*distance-n*.061+UP*.008
        mesh.patch([slot,slot+axis*.041,slot+axis*.062-n*.328,slot+axis*.018-n*.328],
                   UP,[.043,.055,.052],0)


def shoulders(mesh,ground,cut,upper,back,lower,stone,rng):
    """Fold uneven earth onto the back of the coping and round the wall returns into soil."""
    mesh.section = "earth_apron"
    f = cut.frame
    count = len(f.s)
    start = rng.uniform(.28,.56,(count,1))
    lip = upper*(1-start)+back*start
    roll = lip+UP*rng.uniform(.043,.097,(count,1))
    # The exposed edge of each hump starts below the cap. The outer edge is
    # clipped against every TIN facet, not just the two ends of a panel.
    base = lip+np.column_stack([-cut.side*f.right[:,0],np.zeros(count),-cut.side*f.right[:,1]])*.094-UP*.069
    bank = cut.at(rng.uniform(2.69,2.89,count))
    tie = cut.at(rng.uniform(3.03,3.35,count))
    ridge = xyz(bank,np.maximum(ground.sample(bank)+.038,roll[:,1]+.012))
    skirt = xyz(tie,keyed_edge(ground,tie,ground.sample(tie)-.078))
    # Narrow each end of the earth strip into the back of the coping. A
    # sheer cap here would read as a hovering shelf above the tapered return.
    for k in (0,-1):
        n = v3(-cut.side*f.right[k])
        roll[k] = back[k]+n*.06-UP*.045
        base[k] = back[k]+n*.15-UP*.14
        ridge[k,1] = ground.sample(bank[k])-.063
    for j in range(count-1):
        k = j+1
        n = v3(-cut.side*f.right[j])
        rgb = np.array([.125,.142,.074])+rng.uniform(-.017,.022)*np.array([1.,.78,.53])
        mesh.patch([base[j],base[k],roll[k],roll[j]],n,rgb,0,shade=(.41,.49,.94,.83))
        mesh.patch([roll[j],roll[k],ridge[k],ridge[j]],UP,rgb,0,shade=(.92,.83,.61,.74))
        mesh.patch([ridge[j],ridge[k],skirt[k],skirt[j]],UP,rgb,0,shade=(.75,.63,.47,.51))
    mesh.section = "wall_returns"
    for k,d in ((0,-1),(-1,1)):
        along = v3(f.forward[k])*d
        inward = -cut.side*v3(f.right[k])
        # Return each end obliquely into the bank. Front and rear heels extend
        # below the true terrain, leaving no raw vertical end of the retaining face.
        a,b,c = lower[k],upper[k],back[k]
        toe = a+along*rng.uniform(1.61,2.48)-inward*.17
        heel = toe-inward*.96-along*.36
        grade = ground.sample(np.array([toe,heel])[:,[0,2]])
        toe[1],heel[1] = grade-.19
        u,v = toe+UP*.28-inward*.071,heel+UP*.11
        foot = point(c[[0,2]],min(a[1],c[1])-.21)
        mesh.patch([a,toe,u,b],inward,vary(stone,.83),0,shade=(.51,.45,.76,.95))
        mesh.patch([b,u,v,c],UP,vary(stone,.85),0,shade=(.92,.81,.56,.68))
        mesh.patch([toe,heel,v,u],along,vary(stone,.7),0)
        mesh.patch([heel,foot,c,v],-inward,vary(stone,.60),0)


def retaining(mesh,ground,works):
    """Battered masonry with continuous metric UV, a narrow coping and a recessed drain."""
    rng = np.random.default_rng(26241)
    spans = []
    drape = np.random.default_rng(882700)
    earth = np.random.default_rng(76322)
    clusters = 0
    for cut in works.cuts:
        f = cut.frame
        side = cut.side
        inside = -side*f.right
        anchor = cut.at(1.43)
        crown = cut.at(1.81)
        backing = cut.at(2.74)
        lower = xyz(anchor,keyed_edge(ground,anchor,f.y-.49))
        top = keyed_edge(ground,crown,f.y+cut.height,-.08)
        upper = xyz(crown,top)
        back = xyz(backing,keyed_edge(ground,backing,top-.064))
        stone = np.array([.325,.313,.277]) if side==1 else np.array([.302,.321,.292])
        stone *= rng.uniform(.83,1.04)
        shoulders(mesh,ground,cut,upper,back,lower,stone,earth)
        # U follows the actual distance along the coping. V follows the
        # battered face from the foot, continuing over the crest to the rear.
        u = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(upper,axis=0),axis=1))]
        v = np.linalg.norm(upper-lower,axis=1)
        w = v+np.linalg.norm(back-upper,axis=1)
        uv0 = np.column_stack([u,np.zeros(len(u))])
        uv1 = np.column_stack([u,v])
        uv2 = np.column_stack([u,w])
        lip = xyz(cut.at(.956),f.y-.114)
        left = xyz(cut.at(1.032),f.y-.207)
        right = xyz(cut.at(1.306),f.y-.207)
        ledge = xyz(cut.at(1.539),f.y-.114)
        mesh.section = "surface_drain"
        for edge,direction in ((0,-1),(-1,1)):
            for x,y in ((lip,left),(left,right),(right,ledge)):
                low = f.y[edge]-.49
                p,q = x[edge],y[edge]
                mesh.patch([p,q,point(q[[0,2]],low),point(p[[0,2]],low)],
                           direction*v3(f.forward[edge]),vary(stone,.61),0,shade=(.83,.86,.56,.51))
        next_grate = f.s[0]+rng.uniform(2.1,7.1)
        for j in range(len(f.s)-1):
            k = j+1
            mesh.section = "retaining"
            a,b,c,d = lower[j],lower[k],upper[k],upper[j]
            n = v3(unit(inside[j]+inside[k]))
            tint = .935+.081*np.cos(.193*f.s[j])+.038*np.sin(.44*f.s[j])
            face = vary(stone,tint*rng.uniform(.94,1.04))
            mesh.patch([a,b,c,d],n,face,17,[uv0[j],uv0[k],uv1[k],uv1[j]],(.47,.51,.97,.93))
            mesh.patch([d,c,back[k],back[j]],UP,vary(face,1.072),17,
                       [uv1[j],uv1[k],uv2[k],uv2[j]],(.93,.97,.53,.56))
            # Small movement joints, with occasional damp staining at a weep.
            if j>0 and j%3==0:
                mesh.patch([a,a*.991+b*.009,d*.991+c*.009,d]+n*.015,n,vary(face,.43),0)
            if min(v[j],v[k])>1.14 and j%2==0:
                tangent = unit(b-a)
                mid = (a+b)*.5
                up = unit((c+d)*.5-mid)
                centre = mid+up*rng.uniform(.76,.97)+n*.039
                mesh.patch([centre-tangent*.061,centre+tangent*.068,centre+tangent*.061+.066*up,
                            centre-tangent*.067+.066*up],n,[.047,.052,.041],0)
                width = rng.uniform(.019,.057)
                stain = centre-up*rng.uniform(.28,.51)
                mesh.patch([stain-tangent*width,stain+tangent*width*.5,
                            centre+tangent*.053,centre-tangent*.055],n,vary(face,.54),0,
                            shade=(1.05,1.04,.57,.61))
            mesh.section = "surface_drain"
            for x,y,col in ((lip,left,.92),(left,right,.317),(right,ledge,.83)):
                mesh.patch([x[j],x[k],y[k],y[j]],UP,vary(face,col),0)
            mesh.patch([lip[j],lip[k],lip[k]-UP*.32,lip[j]-UP*.32],n,vary(face,.54),0)
            if f.s[j]>=next_grate or cut.start==1389:
                grate(mesh,rng,lip[j],lip[k],n,cut.start==1389)
                next_grate = f.s[j]+rng.uniform(7.5,11.1)
            density = .231+.127*np.sin(f.s[j]*.126)+.083*np.cos(f.s[j]*.351)
            if cut.start!=1389 and min(v[j],v[k])>1.03 and drape.random()<density:
                mesh.section = "wall_vines"
                ratio = drape.uniform(.25,.75)
                spill(mesh,drape,d*(1-ratio)+c*ratio,a*(1-ratio)+b*ratio,n,unit(c-d))
                clusters += 1
            if cut.start==1389:
                mesh.section = "retaining_handrail"
                mesh.beam(d,d+UP*.86,.034,STEEL,1,5)
                for h in (.44,.85):
                    mesh.beam(d+UP*h,c+UP*h,.041,STEEL,1,5)
        spans.append([cut.start,cut.end,side,len(f.s)-1])
    return spans,clusters


def bridge_returns(mesh, road, ground):
    mesh.section = "bridge_edges"
    for j,(start,end) in enumerate(BRIDGES):
        s = np.linspace(start,end,max(3,round((end-start)/2.25)+1))
        f = road.frame(s)
        for side in (-1,1):
            q = f.at(side*(f.w+1.51))
            edge = f.at(side*(f.w+1.01))
            lower = keyed_edge(ground,q,f.y-.72,.19)
            low_in = keyed_edge(ground,edge,f.y-.46)
            # Both sides use the deck gradient. The old horizontal blocks left gaps.
            cap = f.y + (.034 if j>=2 else -.116)
            for k in range(len(s)-1):
                t = k+1
                normal = f.right[k]*side
                col = (WHITE if k%2==0 else [.20,.21,.19]) if j>=2 else STONE
                mesh.wall(q[k],q[t],lower[k:t+1],cap[k:t+1],normal,vary(STONE,.75),10)
                mesh.patch([point(edge[k],cap[k]),point(q[k],cap[k]),
                            point(q[t],cap[t]),point(edge[t],cap[t])],UP,col,10)
                mesh.wall(edge[k],edge[t],low_in[k:t+1],cap[k:t+1],-normal,vary(col,.76),10)
            for k,direction in ((0,-1),(-1,1)):
                mesh.wall(edge[k],q[k],[low_in[k],lower[k]],cap[k],f.forward[k]*direction,STONE,10)


def noise_screens(mesh, study, road, ground, sites):
    """Plan linework near Tsuen Kam interchange. Screens are a stylised sectional model."""
    mesh.section = "noise_screens"
    with ZipFile(study/"ib1000/7-SW-16A.zip") as z:
        layer = next(n for n in z.namelist() if n.endswith("/CartoTransLine.gml"))
        doc = ET.fromstring(z.read(layer))
    protected = road.corridor(1.34)
    for member in doc.findall("{*}featureMember"):
        record = member[0]
        key = record.findtext("{*}CARTOTRANSPORTATIONLINEID")
        if key not in ("1100600239","1100608251"):
            continue
        xy = np.vstack([np.fromstring(e.text,sep=" ").reshape(-1,3)[:,[1,0]]
                        for e in record.findall(".//{*}posList")])
        line = sh.LineString(local(xy)).simplify(.31).difference(protected)
        for part in sh.get_parts(line):
            if part.length<2:
                continue
            sites.clear.append(part.buffer(.44))
            pts = sh.get_coordinates(part.segmentize(3.15))
            grade = ground.sample(pts)
            h = 2.83 if key=="1100608251" else 3.23
            for j,(a,b) in enumerate(zip(pts,pts[1:])):
                if np.linalg.norm(b-a)<.02:
                    continue
                u = unit(b-a)
                y = grade[j:j+2]
                mesh.box(a,u,.114,.174,y[0]-.28,h+.42,STEEL,1)
                for k in (-1,1):
                    n = front(u)*k
                    v = n*.048
                    for lo,hi,tint,mat in ((-.38,.73,[.413,.471,.433],10),
                                           (.73,.86,[.257,.424,.412],1),
                                           (.86,h-.18,[.40,.601,.611],2),
                                           (h-.18,h,[.232,.398,.38],1)):
                        mesh.wall(a+v,b+v,y+lo,y+hi,n,tint,mat)
            mesh.box(pts[-1],u,.114,.174,grade[-1]-.28,h+.42,STEEL,1)


def sheung_tsuen(mesh, road, sites, ground):
    """An octagonal raised garden just beyond the finish, with directional chevrons."""
    mesh.section = "roundabout"
    c = sites.exit
    f = road.frame(road.length)
    p = f.forward
    level = ground.sample(c)
    theta = np.arange(8)*np.pi*.25+np.pi*.125
    outer = f.right*np.cos(theta[:,None])+p*np.sin(theta[:,None])
    for k in range(8):
        j = (k+1)%8
        a,b = outer[k],outer[j]
        normal = unit(a+b)
        mesh.wall(c+a*4.98,c+b*4.98,level-.45,level+.31,normal,STONE,10)
        mesh.wall(c+a*4.76,c+b*4.76,level+.29,level+.77,normal,[.26,.389,.161],0)
        mesh.patch([point(c+a*4.98,level+.31),point(c+b*4.98,level+.31),
                    point(c+b*4.76,level+.31),point(c+a*4.76,level+.31)],UP,WHITE,0)
        mesh.patch([point(c+a*4.76,level+.77),point(c+b*4.76,level+.77),
                    point(c,level+.83)],UP,[.263,.412,.196],0)
        for t in np.linspace(.09,.91,5):
            q = c+3.81*(a*t+b*(1-t))
            mesh.post(q,level+.62,.59,.63,[.238,.368+.04*t,.173],0,6,end_radius=.41,cap=True)
    for k in (-1,0,1):
        n = unit(-p + f.right*k*.53)
        u = screen_right(n)
        at = c+n*4.77
        for sign in (-1,1):
            mesh.post(at+u*.51*sign,level+.22,.69,.055,STEEL,1,4)
        mesh.box(at,u,1.88,.076,level+.84,.65,WHITE,12,bottom=True)
        for t in (-.61,0,.61):
            mid = point(at+u*t+n*.045,level+1.165)
            for sign in (-1,1):
                mesh.patch([mid-v3(u)*.23,mid+v3(u)*.00,mid+v3(u)*.245+sign*UP*.296,
                            mid+v3(u)*.012+sign*UP*.296],v3(n),INK,0)


def roadside(mesh,study,road,ground,sites):
    cuts,clusters = retaining(mesh,ground,sites.works)
    bridge_returns(mesh,road,ground)
    noise_screens(mesh,study,road,ground,sites)
    sheung_tsuen(mesh,road,sites,ground)
    approaches(mesh,road,ground,sites)
    return {"cut_sections":cuts,"draped_vines":clusters,"drainage_span_m":sum(b-a for a,b,_,_ in cuts),
            "mapped_river_banks":len(sites.works.banks)}


def approaches(mesh,road,ground,sites):
    """Low wall returns, concrete kerb and white marking fragments beyond both timing lines."""
    mesh.section = "feeder_roads"
    avoid = road.corridor(1.0)
    sh.prepare(avoid)
    for axis,width,screen in ((sites.entry_street,7.7,True),(sites.exit_street,5.1,False)):
        for side in (-1,1):
            points = sh.get_coordinates(axis.offset_curve(width*side).segmentize(2.75))
            grade = ground.sample(points)
            for j,(a,b) in enumerate(zip(points,points[1:])):
                if (np.linalg.norm(a-b)<.1 or sh.intersects(avoid,sh.LineString([a,b])) or
                    (not screen and sh.LineString([a,b]).distance(sh.Point(sites.exit))<13.6)):
                    continue
                n = side*front(unit(b-a))
                z = grade[j:j+2]
                h = .65 if screen else .164
                low = [point(a,z[0]-.54),point(b,z[1]-.54)]
                top = [point(a,z[0]+h),point(b,z[1]+h)]
                mesh.patch([*low,*top[::-1]],-v3(n),STONE,10,shade=(.54,.56,.99,.99))
                mesh.patch([top[0],top[1],top[1]+v3(n)*.23,top[0]+v3(n)*.23],UP,vary(STONE,1.14),0)
                mesh.wall(a+n*.23,b+n*.23,z-.48,z+h,n,vary(STONE,.81),10)
                if screen:
                    mesh.beam(top[0]+UP*.34,top[1]+UP*.34,.051,STEEL,1,6)
                    mesh.beam(top[0],top[0]+UP*.38,.053,STEEL,1,4)
    f = road.frame(road.length)
    for k in range(11):
        at = f.xz+f.forward*4.25 + f.right*(k-5)*.93
        mesh.box(at,f.right,.62,.25,ground.sample(at)+.018,.017,WHITE,0)
    p = f.xz+f.forward*2.8-f.right*2.18
    points = np.array([p+f.right*1.05,p-f.right*1.05,p-f.forward*2.25])
    small = p+(points-p)*.69-f.forward*.17
    for j in range(3):
        k=(j+1)%3
        q = np.array([points[j],points[k],small[k],small[j]])
        mesh.patch(xyz(q,ground.sample(q)+.034),UP,WHITE,0)
