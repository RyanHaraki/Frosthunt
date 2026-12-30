"""Blender 5. Run in background mode. Positive Z points south in game."""
from pathlib import Path
exec((Path(__file__).resolve().parent.parent/"site_tools.py").read_text())
out=out.parent/'ashlands'
rng.seed(4138)
# A separate surface gets metre-scale cliff mapping in the engine.
materials.append(bpy.data.materials.new('basalt'))
ROCK=48
geo=random.Random(417)
def dress():
    # Small scree follows clusters and leaves the walking lanes open.
    bounds={'Landing':(26,10),'Tubes':(10,36),'Forest':(26,32),'Bore':(30,27),
            'Ossuary':(25,30),'Rim':(19,32)}
    if key not in bounds:return
    w,d=bounds[key]
    for i in range(63):
        x,z=geo.uniform(-w,w),geo.uniform(-d,d)
        if abs(x)<(6 if key=='Landing' else 2):continue
        if key=='Bore' and abs(x)<13 and abs(z)<8:continue
        if key=='Rim' and z<9:continue
        for j in range(4):
            a=x+geo.uniform(-1.3,1.3)
            b=z+geo.uniform(-1.3,1.3)
            r=geo.uniform(.045,.32)
            rod((a,-.12,b),(a+.04,r*.57,b),r,ROCK,5,r*.58)

def tint(first,rgb):
    for j in range(first,len(faces)):tints[j]=rgb
def basalt(x,z,h,r=1.4,y=-.6):
    first=len(faces)
    n=geo.choice([5,6,7,8])
    angle=geo.uniform(0,tau)
    points=[V((cos(angle+i*tau/n),0,sin(angle+i*tau/n)))*geo.uniform(.91,1.09) for i in range(n)]
    lean=V((geo.uniform(-.36,.36),0,geo.uniform(-.36,.36)))
    rings=[]
    for f,radius in [(0,1.04),(.19,1.),(.50,.94),(.52,1.),(.91,.92),(1,.79)]:
        mid=V((x,y+f*h,z))+lean*f
        rings.append([mid+p*r*radius+Y*geo.uniform(-.04,.04)*min(h,6) for p in points])
    skin(rings,ROCK)
    face(rings[-1][::-1],ROCK,[(.5+.4*p.x,.5+.4*p.z) for p in reversed(points)])
    shade=geo.uniform(.68,1.13)
    tint(first,(shade,shade*geo.uniform(.89,1.),shade*geo.uniform(.84,1.03)))
    solid((x,y+h*.5,z),(r*1.65,h,r*1.58))
def oil_drum(x,z,index):
    # A single wrap keeps the shaded rolling hoops aligned with the silhouette.
    angle=(.46,2.4,3.67,1.32)[index]
    axes=[V((cos(angle+i*tau/12),0,-sin(angle+i*tau/12))) for i in range(12)]
    def circle(y,r):
        return [V((x,y,z))+r*a for a in axes]
    # The vertical coordinates are pixels on the painted side strip.
    profile=[(490,.48),(474,.48),(469,.455),(349,.455),(334,.48),(323,.455),
             (189,.455),(174,.48),(163,.455),(44,.455),(37,.48),(22,.48)]
    rings=[circle(.16+(490-v)*1.4/468,r) for v,r in profile]
    first=len(faces)
    for j,(low,high) in enumerate(zip(rings,rings[1:])):
        a,b=[(p[0]-22)/468 for p in profile[j:j+2]]
        for i in range(12):
            k=(i+1)%12
            face([low[i],low[k],high[k],high[i]],43+index%2,
                 [(i/12,a),((i+1)/12,a),((i+1)/12,b),(i/12,b)])
    if index>1:tint(first,(.78,.73,.63))
    lid=circle(1.536,.441)
    skin([rings[-1],circle(1.56,.441),lid],IRON,12)
    face(lid,46,[(.5+.5*cos(i*tau/12),.5+.5*sin(i*tau/12)) for i in range(12)])

def travelling_block():
    # Two guard plates flank the open cable channel. The pulley runs on a
    # through axle. Both ropes enter tangentially at the 36 cm groove radius.
    rim=[(-.35,.50),(-.50,.30),(-.50,-.18),(-.21,-.76),
         (.21,-.76),(.50,-.18),(.50,.30),(.35,.50)]
    for s in signs:
        front=[V((s*x,7+y,.26*s)) for x,y in rim]
        back=[v-Z*.11*s for v in front]
        face(front,47,[(x+.5,(.5-y)/1.26) for x,y in rim])
        face(back[::-1],GOLD,[(x+.5,(.5-y)/1.26) for x,y in reversed(rim)])
        for j in range(len(rim)):face([front[j-1],back[j-1],back[j],front[j]],GOLD)
        rod((0,7,.26*s),(0,7,.33*s),.128,IRON,6)
        rod((0,7,.33*s),(0,7,.355*s),.109,TIN,6)
        rod((0,7,.064*s),(0,7,.13*s),.414,IRON,12)
    rod((0,7,-.15),(0,7,.15),.316,TIN,12)
    rod((0,6.22,0),(0,6.62,0),.18,IRON,8)
    rod((0,6.13,0),(0,6.27,0),.239,GOLD,8)
    rod((0,5.94,0),(0,6.13,0),.136,TIN,8)
    # Sweep a forged hook from the swivel to a tapered return point.
    spine=[(0,5.96,.145),(0,5.68,.15),(-.225,5.39,.157),(-.24,5.15,.167),
           (-.11,4.94,.174),(.125,4.88,.167),(.34,4.98,.122),(.463,5.22,.072),
           (.435,5.39,.021)]
    points=[V((x,y,0)) for x,y,r in spine]
    rings=[]
    for i,p in enumerate(points):
        direction=points[min(i+1,len(points)-1)]-points[max(0,i-1)]
        side=direction.cross(Z).normalized()
        rings.append([p+spine[i][2]*(Z*cos(j*tau/7)+side*sin(j*tau/7)) for j in range(7)])
    skin(rings,IRON,7)
    face(rings[-1],IRON,[(.5+.4*cos(j*tau/7),.5+.4*sin(j*tau/7)) for j in range(7)])

def wreck():
    # Twin hull ribs, open bow, folded loading ramp and wheelhouse.
    start('Landing','Blackglass Landing',-340,20.38,1090)
    box(0,-.56,0,10,1.44,24,RUST,top=PLATE)
    floor(0,.16,0,10,24)
    for s in signs:
        box(s*4.83,1.6,0,.42,3.3,24,RUST,True)
        for j in range(12):
            z=j*2-11
            box(4.56*s,1.7,z,.16,3.2,.16,IRON)
            box(5.06*s,2.86,z,.06,.32,2,GOLD)
            rod((s*4.85,3.3,z-1),(s*4.85,3.3,z+1),.12,IRON)
        rail((s*4.82,3.3,-12),(s*4.82,3.3,12),12,RUST)
        path([(s*4.7,3.2,11.8),(s*4.7,-.43,16)],.052,IRON)
        for j in range(17):
            z=-21+2.45*j
            x=s*(18+6*sin(j*.21)+geo.uniform(-1.7,1.7))
            height=9+6*sin(j*.24+s*.58)+geo.uniform(-2,2)
            if s==1:
                height*=.44+.035*j
                if 5<=j<=9:height=geo.uniform(1.6,3.4)
            if s==-1 and j>=12:height*=.49
            basalt(x,z,height,geo.uniform(2.1,3.33),-1.42)
            if s==-1 and j<13:
                basalt(x-3.76,z+1.2,height*1.18+geo.uniform(1,6),3.4,-1.54)
            if j%4!=2:basalt(x-s*2.8,z+.4,height*geo.uniform(.37,.86),geo.uniform(1.27,2.61),-1.47)
            for k in range(3):
                a=x-s*geo.uniform(3.5,6.1)
                b=z+geo.uniform(-1,1)
                r=geo.uniform(.36,1.64)
                y=-.26-min(1,max(0,(b-10)*.09))
                lump((a,y,b),(r*1.45,r,r),ROCK,7,.22)
                if r>.57:solid((a,y,b),(r*2.19,r*1.63,r*1.45))
        for j in range(6):
            a=s*geo.uniform(8,13)
            b=geo.uniform(-8,10)
            rod((a,.073,b),(a+s*geo.uniform(.44,2.5),.036,b+.8),.107,BARK,6,.047)
    # Boulders left by the slide around the unloading lane.
    for x,z,r in [(13,5,2.1),(15,3,1.4),(16,7,1.82),(-14,-1,1.4),(-13,1,.67)]:
        lump((x,.05,z),(r,r*.86,r*1.3),ROCK,8,.22)
        solid((x,.06,z),(r*1.62,r*1.46,r*2.1))
    for j in range(14):box(0,.067-j*.045,12.15+j*.3,9.52,.14,.31,PLATE)
    floor(0,.16,14.1,9.52,4.2,False,-.15)
    box(0,1.88,-9,9.6,3.5,6,IRON,True)
    box(0,4.34,-9,7,1.51,5,WALL,True)
    for i in range(-3,4):box(i,4.46,-6.46,.83,.76,.08,GLASS)
    box(0,5.21,-9,7.6,.25,5.6,TIN)
    rod((0,5,-9),(0,10,-9),.12,IRON)
    for y in [6,8]:rod((-1.6,y,-9),(1.6,y,-9),.072,IRON)
    for i in range(6):
        a=-3.4+i*.23
        top=crate(a,.16,-4+i*1.36,1.25)
        if i in (0,1,4):crate(a,top,-4+i*1.36,.82)
    for i in range(4):oil_drum(2.7,-4+1.1*i,i)
    solid((2.7,.86,-2.35),(1,1.44,4.32))
    lantern(3,.16,10)
    crate(-8,-.51,16,1.5)
    # Offshore arch.
    for s in signs:
        for i in range(6):basalt(9*s+s*i,67,20-i*2,2.5,-3)
    for i in range(-8,9):basalt(i,67,4,2,14-i*i*.046)
    finish()

def petrified():
    start('Forest','Stonewood',-889,54,-180)
    for i in range(49):
        x=rand(6.5,29)*signs[i%2]
        z=rand(-32,32)
        if abs(z-9)<5 and x>0:continue
        r=rand(.45,1.54)
        h=rand(6,22)
        k=len(faces)
        rod((x,-.7,z),(x,h,z),r,BARK,10,r*.45)
        tint(k,(.74,.61,.57))
        solid((x,h/2,z),(r*1.85,h,r*1.85))
        for j in range(4):
            a=j*1.57+i
            d=V((cos(a),0,sin(a)))
            p=V((x,0,z))
            rod(p+Y*r*2,p+d*r*1.52-Y*.25,r*.38,ROCK,6,r*.51)
            rod(p+Y*h*.6,p+d*rand(1,3)+Y*h*.81,r*.46,BARK,6,.06)
    p=V((6,1.73,10))
    rod(p,p+X*14-Z*3,1.92,BARK,14,1.3)
    solid((13,1.5,8.5),(14,3,3))
    # Agate bands across the exposed end.
    for i,color in enumerate([(.45,.24,.14),(.97,.77,.45),(.48,.17,.09),(.74,.38,.18),(.95,.71,.45),(.4,.22,.29),(.72,.4,.21),(.32,.13,.09)]):
        k=len(faces)
        a=p-X*(.01+i*.015)
        rod(a,a-X*.014,1.84-i*.22,CLAY,17)
        tint(k,color)
    for i in range(9):basalt(-5-i,-8+i*1.7,rand(1,5),.76)
    finish()

exec(Path(__file__).with_name("skull.py").read_text())

def grave():
    start('Ossuary','The Ossuary',-662,34,639)
    for i in range(15):
        z=17-i*2.43+.28*sin(i*2.4)
        h=8.6-i*.26+.28*sin(i*.87)
        lump((0,h,z),(.89,.73,1.42),BONE)
        for s in signs:
            if i in (2,9) and s==1:continue
            pts=[V((s*h*(.58+.04*sin(i*3+s))*sin(j*.229),h*cos(j*.216),z+j*(.1+.074*cos(i*4)))) for j in range(9)]
            for j in range(8):
                rod(pts[j],pts[j+1],.47-j*.032,BONE,8,.438-j*.032)
                if j>=5:solid(pts[j].lerp(pts[j+1],.5),(.66,abs(pts[j].y-pts[j+1].y)+.3,.58))
    skull()
    # Preserve the seed sequence of the original three eight-sided rocks and teeth.
    for _ in range(3*8*5+20):rng.random()
    tent(12,0,4)
    for j in range(17):
        z=rand(-19,16)
        x=rand(-15,-7)
        rod((x,.09,z),(x+rand(.45,2.9),.09,z+1),.15,BONE,7,.09)
    for i in range(9):track(sin(i*3)*.39,.013,14-i*1.46,.86)
    finish()

def valve(p):
    rod(p,p+Y*.52,.095,IRON)
    for i in range(8):
        a=i*tau/8
        v=p+Y*.52
        b=v+.44*(cos(a)*X+sin(a)*Z)
        rod(b,v+.44*(cos(a+.785)*X+sin(a+.785)*Z),.047,RUST)
        if i%2==0:rod(v,b,.035,RUST)
def sulfur():
    start('Sulfur','Sulfur Steps',657,20.92,-545)
    box(0,-.01,0,3.8,.26,36,IRON,top=PLATE)
    floor(0,.12,0,3.8,36)
    for s in signs:
        rail((1.84*s,.12,-18),(1.84*s,.12,18),18,RUST,True)
        for j in range(7):
            z=-15+j*5
            box(1.64*s,-.99,z,.27,2,.27,IRON,True)
        for j in range(29):
            x=s*rand(3.2,29)
            z=rand(-8,8)
            k=len(faces)
            lump((x,-1.34,z),(rand(1,3),rand(.36,1.06),rand(.86,2)),CLAY,7)
            tint(k,(1.6,1.24,.17))
    path([(-19,1,21),(-19,1,11),(-19,-1,9),(-19,-1,-10),(-19,1,-12),(-19,1,-24)],.38,RUST,10)
    for z in [-19,16]:
        valve(V((-19,1.3,z)))
        box(-19,.48,z,1.1,.96,1.24,IRON)
    for z in [-16,16]:solid((-19,.68,z),(1.05,1.48,10))
    finish()
def spring():
    start('Spring','Fernspring',740,20.78,529)
    # Keep the original random streams for the three sites built after this one.
    for stream,count in [(rng,4504),(geo,5726)]:
        for _ in range(count):stream.getrandbits(32)
    state=rng.getstate()
    rng.seed(8093)
    # Sample the baked terrain triangles, including the PNG's inverted Y axis.
    image=bpy.data.images.load(str(out.parents[1]/'textures/maps/ashlands/altitude.png'))
    image.colorspace_settings.name='Non-Color'
    pixels=image.pixels[:]
    bpy.data.images.remove(image)
    def ground(x,z):
        u,v=(740+x)*1024/3000+512,(529+z)*1024/3000+512
        i,j=int(u),int(v)
        def h(a,b):
            k=4*((1024-b)*1025+a)
            return (256*round(255*pixels[k])+round(255*pixels[k+1]))/200-20.78
        u-=i
        v-=j
        if u+v<1:return h(i,j)*(1-u-v)+u*h(i+1,j)+v*h(i,j+1)
        return h(i+1,j+1)*(u+v-1)+(1-v)*h(i+1,j)+(1-u)*h(i,j+1)
    # Fractured slabs break out of the banks in clusters along the bedding.
    for x,z,r in [(-26,-2,3),(-17,1,4),(-13,-4,2.6),(-11,2,1.5),
                  (2,-4,2.3),(6,1,3.1),(10,-2,3),(20,-3,4),(27,2,2.2),
                  (13,8,1.6),(-19,10,1.4),(-14,14,1.1),(9,15,.95)]:
        tilt=rand(-.29,.29)
        for i in range(9):
            a=x+rand(-1.6,1.6)*r
            b=z+rand(-1,1)*r
            size=r*(1 if i==0 else rand(.16,.68))
            if -11.3-size<a<1.6+size:continue
            height=size*rand(.36,.81)
            depth=size*rand(.5,.95)
            y=ground(a,b)-height*.27
            first=len(verts)
            lump((a,y,b),(size,height,depth),ROCK,12,.14,False)
            for k in range(first,len(verts)):
                vx,vy,vz=verts[k]
                verts[k]=(vx,vy,vz+(vx-a)*tilt)
            if height>.34:solid((a,y,b),(size*1.56,height*1.64,depth*1.56))
    rng.setstate(state)
    finish()

def bore():
    start('Bore','Meridian Borefield',637,52,43)
    for s in signs:
        for j in signs:
            a=V((s*4.6,0,j*4.6))
            b=V((s*1.65,24,j*1.65))
            rod(a,b,.31,RUST)
            box(a.x,.36,a.z,1.16,.72,1.16,ROCK,True)
            for n in range(6):
                p=a.lerp(b,n/6)
                q=a.lerp(b,(n+1)/6)
                for axis in (X,Z):
                    if s*j==1:
                        rod(p,p-2*axis*p.dot(axis),.16,IRON)
                        if n:rod(p,q-2*axis*q.dot(axis),.105,RUST)
    box(0,24,0,4.6,.37,4.6,PLATE)
    for s in signs:
        rod((.36*s,24,0),(.36*s,7,0),.046,IRON)
        rail((s*2,24,-2),(s*2,24,2),4)
    travelling_block()
    for j in range(3):
        x=-11-j*4
        rod((x,0,-7),(x,7,-7),1.79,TIN,14)
        solid((x,3.5,-7),(3.25,7,3.25))
        for h in [.47,4.86,6.86]:rod((x,h,-7),(x,h+.17,-7),1.85,RUST,14)
        path([(x,7,-7),(x,8,-7),(x,8,-3),(x,.81,-3),(x,.81,6)],.24,RUST)
        valve(V((x,1,4)))
        solid((x,.6,1.5),(.52,1.3,9))
    # Raised control room with an open stair landing.
    box(9,1.41,0,9,2.74,8,IRON,True)
    box(9,2.89,0,9,.22,8,PLATE,True)
    floor(9,3,0,9,8,True)
    stairs(9,4,3,3,7)
    for s in signs:
        box(9+s*4.41,4.68,-1,.18,3.36,6,TIN,True)
        rail((9+4.4*s,3,3),(9+1.53*s,3,3),4,GOLD,True)
        for h in [3.26,6.14]:box(9+s*4.52,h,-1,.06,.11,6,RUST)
    box(9,4.68,-3.92,9,3.36,.16,WALL,True)
    box(9,6.44,-1,9.6,.16,6.53,TIN,True)
    desk(11,3,-3,kit='pump')
    desk(6.9,3,-3,kit='cores')
    strip(9,6.28,0)
    for j in range(3):
        h=crate(14+j*1.46,0,7,1.19)
        if j==1:crate(15.44,h,7,.93)
    finish()
def tubes():
    start('Tubes','Cinder Tubes',-580,70,-771)
    # Twin passages with a central arcade. Daylight slots at the junctions.
    for i in range(-9,10):
        z=i*4
        for x in [-12,0,12]:
            if x==0 and i%4 in (1,2):continue
            basalt(x,z,8.9,2.73)
        for x in [-6,6]:
            for s in signs:
                p=V((x+4.45*s,3.88,z))
                q=V((x+1.7*s,8,z))
                rod(p,q,1.33,ROCK,7,1.7)
                solid((p+q)*.5,(2.26,4.3,3.1))
            if i%5!=1:
                box(x,9,z,12,2.2,4.03,ROCK,True)
                floor(x,10.1,z,12,4,True)
                lump((x,9.65,z),(6,.77,2.45),ROCK)
            if i%3==0:
                # Anchor both runs to the continuous outer walls.
                side=1 if x>0 else -1
                mount=side*8.3
                box(side*9.65,2,z,3.36,.13,.54,IRON)
                for dz in [-.2,.2]:
                    rod((side*10.9,.83,z+dz),(mount,1.94,z+dz),.074,RUST)
                lantern(mount,2.065,z)
    for i in range(12):
        z=geo.uniform(-34,34)
        x=geo.choice([-9,-3,3,9])
        light(x,.45,z,4,2.4)
        for j in range(5):
            r=geo.uniform(.16,.78)
            lump((x+geo.uniform(-.52,.52),0,z+geo.uniform(-1.5,1.5)),(r,r*.55,r),ROCK,6)
    for side in signs:
        for z in range(-36,36,12):
            path([(side*8.5,2,z),(side*8.68,1.68,z+3),(side*8.7,1.57,z+6),
                  (side*8.68,1.68,z+9),(side*8.5,2,z+12)],.032,IRON)
    crate(8,0,6)
    finish()
def rim():
    start('Rim','Rim Station',0,137,-99)
    # Geodesic observatory with a shutter slot, undercroft and open control room.
    for i in range(20):
        a=i*tau/20
        p=V((cos(a),0,sin(a)))*7
        if abs(p.x)<2.5 and p.z>0:continue
        box(p.x,2,p.z,2.31,4,.29,TIN,False,angle=-a-pi/2)
        for j in [-.6,.6]:solid(p+Y*2+V((-sin(a),0,cos(a)))*j,(1,4,1))
    rod((0,4,0),(0,4.4,0),7.4,IRON,20)
    solid((0,4.2,0),(12, .4,12))
    for i in range(20):
        a=i*tau/20
        if i in [4,5]:continue
        def point(t,b):
            return V((7*cos(b)*cos(t),4.4+7*sin(t),7*sin(b)*cos(t)))
        for j in range(7):
            p,q,r,s=[point(t*pi/14,b) for t,b in [(j,a),(j,a+tau/20),(j+1,a+tau/20),(j+1,a)]]
            face([p,s,r,q],WALL)
            rod(p,s,.054,IRON,5)
            rod(p,q,.044,TIN,5)
    rod((0,5,0),(0,10,7),.71,IRON,12)
    desk(0,0,-5,kit='dispatch')
    desk(4,0,-2,kit='logs')
    strip(0,3.8,0)
    dish(-11,0,-4)
    solid((-11,1,-4),(.9,2,.9))
    for i in range(19):box(0,.031,8+i*1.48,3,.062,1.32,PLATE)
    for s in signs:rail((s*1.55,0,7),(s*1.55,0,35),13,RUST,True)
    for i in range(12):basalt(rand(9,16),rand(4,24),rand(1,4),rand(.57,1.54))
    finish()
for make in (wreck,petrified,grave,sulfur,spring,bore,tubes,rim):make()
exec((src/'export.py').read_text())
