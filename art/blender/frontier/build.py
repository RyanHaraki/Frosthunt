"""Run with Blender 5 --background --python art/blender/frontier/build.py."""
from pathlib import Path
exec((Path(__file__).resolve().parent.parent/'site_tools.py').read_text())
out=out.parent/'frontier'
out.mkdir(exist_ok=True)
rng.seed(816)
ICE,SNOW,FUR,CANVAS,EMBER,CLIFF=48,64,80,96,112,128
for name,rgb in [('glacier',(.19,.54,.82)),('drift',(.92,.95,1)),('pelt',(.27,.12,.05)),('canvas',(.92,.29,.06)),('ember',(1,.48,.08)),('cliff',(.35,.31,.28))]:
    mat=bpy.data.materials.new(name)
    mat.diffuse_color=(*rgb,1)
    materials.append(mat)
def dress():pass
def lamp(x,y,z):
    rod((x,y,z),(x,y+.32,z),.105,IRON)
    rod((x,y+.05,z),(x,y+.27,z),.113,EMBER)
    rod((x,y+.28,z),(x,y+.4,z),.17,IRON,8,.05)
    light(x,y+.24,z,4,1.7)
def curve(points,r,t):
    for i,(a,b) in enumerate(zip(points,points[1:])):
        rod(a,b,r*(1-i/len(points)),t,9,r*(1-(i+1)/len(points)))
def lodge():
    start('Lodge','Last Light Lodge',0,36,187)
    for i in range(25):box(0,.016,i*.32-3.84,10,.06,.314,WOOD)
    floor(0,.046,0,10,8)
    for i in range(13):
        y=.14+i*.29
        rod((-5.23,y,-4),(5.23,y,-4),.164,BARK,9)
        for s in signs:rod((s*5,y,-4.25),(s*5,y,4.25),.163,BARK,9)
    solid((0,1.9,-4),(10,3.8,.32))
    for s in signs:
        solid((5*s,1.9,0),(.32,3.8,8))
        box(3*s,.52,4,4,1.04,.24,WOOD,True)
        for x in [1,3,5]:box(s*x,1.88,4,.18,3.76,.26,BARK,True)
        for j in range(4):
            a=V((0,6,-4.6+j*2.3))
            b=a+V((5.9*s,-2.65,0))
            panel((a+b)*.5+Z*1.15,b-a,Z*2.3,WOOD)
            panel((a+b)*.5+Z*1.15+Y*.12,b-a,Z*2.3,SNOW)
            rod(a,b,.16,BARK)
            rod((0,3.73,a.z),(5*s,3.73,a.z),.14,BARK)
        for z in [-4,4]:
            for i in range(7):
                length=5-i*.68
                rod((0,3.9+i*.3,z),(s*length,3.9+i*.3,z),.18,BARK)
    solid((0,4.1,0),(10,.22,8))
    for j in range(10):box(0,.02,4.2+j*.34,10,.06,.33,WOOD)
    floor(0,.05,5.9,10,3.4)
    for s in signs:rail((s*5,0,4),(s*5,0,7.4),3,WOOD,True)
    desk(-2.7,.046,1.6,3.1,'dispatch')
    lamp(-3.95,1.016,1.5)
    box(-1.86,1.23,1.58,.65,.43,.37,GREEN,front=RADIO)
    crate(-4,.046,-2)
    for j in range(9):
        for i in range(5):
            if j<4 and 0<i<4:continue
            lump((2.8+(i-2)*.53,.19+j*.36,-3.51),(.39,.29,.47),ROCK)
    solid((2.8,1.6,-3.49),(2.9,3.4,1.05))
    box(2.8,1.64,-3.1,3,.17,.59,WOOD)
    for i in range(6):rod((2,.13,-3.6+i*.11),(3.55,.16,-3.6+i*.11),.088,BARK)
    for i in range(25):
        a=V((rand(2.22,3.36),.21,rand(-3.54,-3.15)))
        rod(a,a+V((rand(-.12,.12),rand(.06,.34),0)),.064,EMBER,5,.004)
    for i in range(5):rod((2.12,.28,-3.17+i*.062),(3.48,.33,-3.2+i*.062),.046,BARK)
    light(2.8,.53,-2.93,5,2.2)
    lump((2.8,2.31,-3),(.27,.45,.25),BONE)
    for s in signs:
        p=V((2.8,2.46,-2.95))
        curve([p,p+X*s*.5,p+V((s*1,.38,0)),p+V((s*1.21,.95,.05))],.093,BONE)
        for j in range(3):
            q=p+V((s*(.48+.21*j),.15*j,0))
            rod(q,q+V((s*.04,.44,.14)),.045,BONE,6,.006)
    finish()
def lake():
    start('Lake','Mirror Lake',-106,34,417)
    # Upturned canoe, bent ribs and keel.
    ribs=[]
    for i in range(21):
        u=(i-10)/10
        r=(1-u*u)**.7
        ribs.append([V((u*2.6,.05+r*.77*sin(a*pi/10),r*.73*cos(a*pi/10))) for a in range(11)])
    for i in range(20):
        for j in range(10):face([ribs[i][j],ribs[i][j+1],ribs[i+1][j+1],ribs[i+1][j]],WOOD)
        for j in (0,5,10):rod(ribs[i][j],ribs[i+1][j],.047,IRON)
    solid((0,.35,0),(4.6,.74,1.39))
    for i in range(24):
        x,z=3+.48*i+sin(i*.51)*.47,5-i*.83
        lump((x,0,z),(.118,.024,.13),ROCK)
        for j in range(4):lump((x+(j-1.5)*.069,0,z-.14+.022*abs(j-1)),(.03,.018,.055),ROCK,5)
    for i in range(23):
        p=(rand(-13,-6),0,rand(-7,1))
        lump(p,(1.3,rand(.41,1.74),.96),ICE)
        solid(p,(2,2,1.6))
    finish()
def cathedral():
    start('Vault','The Blue Cathedral',-550,88,-280)
    # Open at both ends. Two scalloped arcades meet at a split skylight.
    for s in signs:
        prev=None
        for i in range(49):
            z=-30+i*1.25
            width=12+1.2*sin(z*.24)
            height=15+3*cos(z*.27)
            ring=[]
            for j in range(17):
                a=j*pi/32
                r=rand(.988,1.012)
                top=V((s*(width*r*cos(a)+1.6*math.exp(-z*z/39)),height*r*sin(a)-.5,z))
                ring.append(top)
            if prev:
                for j in range(16):
                    face([prev[j],ring[j],ring[j+1],prev[j+1]],ICE)
                solid((s*(width+1.55),4,z-.625),(4.7,9,1.34))
            prev=ring
            if i%3==0:
                p=(s*(width-.78),0,z)
                lump(p,(1.73,rand(1,3),2.3),ICE)
                solid(p,(2.65,3,3.6))
            if i%2==0:
                a=ring[12]
                rod(a+Y,a-Y*rand(.5,4),rand(.2,.7),ICE,7,.02)
        for i in range(6):
            x=s*6.8
            rod((x,0,i*4),(x,1,i*4),.057,WOOD)
            if i:rod((x,.87,i*4),(x,.87,i*4-4),.023,GOLD)
    solid((0,7,-7),(22,1,2))
    for i in range(22):
        x=i-11
        rod((x,6-.025*x*x,-7),(x+1,6-.025*(x+1)**2,-7),1.23,ICE,10)
    lamp(6,0,19)
    finish()
def mammoth(x,z,k):
    first=len(verts)
    def p(a,b,c):return V((x+a*k,b*k,z+c*k))
    def mass(a,b,c,w,h,d):lump(p(a,b,c),(w*k,h*k,d*k),FUR,14,.045)
    mass(-.42,2.43,0,2.17,1.56,1.12)
    for side in signs:
        for j in range(62):
            u=rand(-1,1)
            a=p(-.42+1.93*u,rand(1.86,2.6),side*(1.07-.58*u*u))
            rod(a,a+V((-.19,rand(-.91,-.55),side*.074))*k,.12*k,FUR,5,.009*k)
    mass(.68,2.84,0,1.19,1.45,1.03)
    mass(1.91,2.85,0,1.01,1.22,.88)
    for s in signs:
        mass(1.44,2.77,s*.78,.56,.74,.22)
        lump(p(2.48,2.97,.74*s),(.078*k,.071*k,.058*k),IRON)
        for a in [-1.48,.91]:
            b=a+.24*s
            rod(p(a,2.54,.56*s),p(b,.2,.58*s),.63*k,FUR,11,.34*k)
            mass(b,.22,.58*s,.42,.34,.4)
        curve([p(2.28,2.35,.42*s),p(2.83,1.84,.65*s),p(3.58,1.53,.83*s),p(4.21,1.74,.96*s),p(4.53,2.21,.87*s),p(4.5,2.69,.69*s)],.19*k,BONE)
    curve([p(2.48,2.91,0),p(2.88,2.14,0),p(3,.98,0),p(3.25,.37,0),p(3.72,.35,0),p(3.87,.72,0)],.39*k,FUR)
    if key=="Steppe":
        for face_id,face_indices in enumerate(faces):
            if slots[face_id]!=FUR//16 or face_indices[0]<first:continue
            for j in face_indices:
                a,b,c=verts[j]
                uvs[j]=((a-x)/k,c/k)
    solid(p(-.3,1.9,0),(4.6*k,3.9*k,2.15*k))
    solid(p(2.41,1.63,0),(1.4*k,3.25*k,1.48*k))
def rest():
    start('Rest',"Mammoth's Rest",-605,58,166)
    for i in range(-6,7):
        z=-3.3+abs(i)*.57
        lump((i*2,2,z-2),(3.4,rand(6,10),3.65),ICE,12)
        solid((i*2,3,z-2),(2.1,10,6.6))
        for j in range(4):rod((i*2+j*.5,6,z+.45),(i*2+j*.5,rand(2.5,5.8),z+.45),.18,ICE,6,.01)
    mammoth(-1,-1.54,1.48)
    # Windpacked snow and chunks of blue ice around the exposed flank.
    for i in range(24):
        x=rand(-5.5,1.47)
        lump((x,.78,-.84),(rand(.5,1.3),rand(2.3,4.21),.64),ICE,10)
    solid((-2,1,-.66),(8,3,1.5))
    for i in range(32):lump((rand(-6,5),0,rand(-.84,.2)),(1,rand(.31,1.64),.82),ICE)
    for i in range(3):rod((-4,1.48,5),(-4+.63*cos(i*tau/3),0,5+.63*sin(i*tau/3)),.043,WOOD)
    box(-4,1.66,5,.54,.41,.4,GREEN)
    rod((-4,1.67,5),(-4,1.67,4.58),.15,IRON)
    solid((-4,.85,5),(.72,1.7,.72))
    for s in signs:
        for i in range(5):
            rod((6*s,0,i*2),(6*s,1.1,i*2),.046,WOOD)
            rod((6*s,.84,i*2),(6*s,1.1,i*2),.052,CANVAS)
    finish()
def passage():
    start('Pass',"Deadman's Pass",-140,120,-655)
    for i in range(-6,7):
        z=9*i
        x=rand(3.1,4.6)-14*sin(z*.033)
        rod((x,-1,z),(x,2.3,z),.055,WOOD)
        length=rand(.65,1.55)
        face([(x,2.3,z),(x-length,2.1,z+.25),(x-.87*length,rand(1.75,2),z+.13),(x,1.91,z)],CANVAS)
    for i in range(-6,7):
        z=i*3.8
        x=-9-14*sin(z*.033)
        lump((x,2,z),(3.1,rand(4,12),4.2),CLIFF,11,.18)
        solid((x,2,z),(5.84,10,5.1))
    for i in range(5):
        ring=[(-3.6+1.7*cos(j*pi/12),2.05*sin(j*pi/12),i-2) for j in range(13)]
        path(ring,.046,IRON)
        if i:
            for j in range(12):
                if i==4 and j in [4,5]:continue
                face([prev[j],prev[j+1],ring[j+1],ring[j]],CANVAS)
        prev=ring
        for s in signs:solid((-3.6+s*1.46,1,i-2),(.47,2,1))
    crate(-3.6,0,-1)
    for s in signs:
        path([(2+s*.62,.1,-1),(2+s*.62,.1,2),(2+s*.62,.49,2.45)],.082,WOOD)
    box(2,.24,.5,1.43,.15,3,WOOD,True)
    for i in range(3):crate(2,.315,i-.5)
    finish()
def plain():
    start('Steppe','The Golden Steppe',530,42,485)
    for x,z,k in [(-17,-6,1.12),(1,2,.61),(6,-4,1.02),(20,-16,.86)]:
        mammoth(x,z,k)
    for i in range(14):
        x,z=rand(-30,-19),rand(9,16)
        lump((x,.21,z),(2.2,1.8,2),ROCK)
        solid((x,.77,z),(3.68,2.7,3.58))
    finish()
def falls():
    start('Falls','Frostfall',460,80,-294)
    # Continuous ice flutes with different bulges, hanging daggers and a snow apron.
    for i in range(40):
        x=(i-19.5)*.54
        jolt=sin(x*1.44)*.63+rand(-.37,.37)
        rings=[]
        for j in range(25):
            t=j/24
            y=20.04-42*t*t
            reach=4*(1-math.exp(-t*15))+8*t**4+jolt*(.52+t)
            radius=.58+.53*t+.44*sin(x+t*6)**2
            rings.append([V((x+radius*cos(k*tau/9)+.31*sin(t*8+x),y,-33+reach+radius*sin(k*tau/9))) for k in range(9)])
        skin(rings,ICE)
        for j in range(4):
            a=V((x+rand(-.37,.37),rand(16,19),-28.8+jolt*.67))
            rod(a,a-Y*rand(2,17)+Z*.48,rand(.17,.47),ICE,7,.014)
        lump((x,-19,-21+jolt),(2.1,rand(1.6,5),3),SNOW)
    for side in signs:
        for i in range(14):
            x=side*(13+i*2.36)
            z=rand(-33,-30)
            h=rand(21,28)
            r=rand(2.8,5.2)
            lump((x,8,z),(r,h-8,r),CLIFF,10,.18)
            lump((x,h-1,z),(r*.8,1.8,r*.78),SNOW)
            solid((x,10,z),(r*1.65,2*h-20,r*1.7))
    solid((0,0,-29),(22,42,5))
    solid((0,-15,-24),(22,12,7))
    for i in range(40):
        x=i-20
        def sag(a):return .012-1.7*max(0,1-(a/16)**2)
        y=sag(x)
        slope=sag(x+1)-y
        for j in [.25,.75]:box(x+j,y+j*slope-.08,0,.47,.16,2.53,WOOD,top=SNOW if i%5==0 else WOOD)
        info['decks'].append([x,-1.26,1,2.52,y,0,True,slope])
        for s in signs:
            a=V((x,y,s*1.22))
            b=a+V((1,slope,0))
            for h in [0,1.14]:rod(a+Y*h,b+Y*h,.055,BARK)
            if i%2==0:rod(a,a+Y*1.14,.038,WOOD)
            solid(a+V((.5,.58,0)),(1,1.2,.093))
    for x in [-20,20]:
        for s in signs:rod((x,-.52,s*1.22),(x,1.73,s*1.22),.15,BARK)
    finish()
def station():
    start('Polaris','Station Polaris',555,131,-660)
    box(0,1.91,0,23,.18,9,IRON,True,top=PLATE)
    floor(0,2,0,23,9,True)
    stairs(0,4.5,2.8,2,5)
    for s in signs:
        for i in range(6):
            x=s*(1.99+i*1.72)
            box(x,3.81,3,1.72,3.62,.24,CANVAS if i<2 or i==5 else WALL,True)
            if i in [2,3,4]:
                box(x,3.94,3.15,1.52,1.39,.11,IRON)
                box(x,3.94,3.22,1.34,1.2,.05,GLASS)
            for j in range(6):
                z=3.52
                rod((x+j*.29-.7,5.83,z),(x+j*.29-.7,rand(4.91,5.77),z),.069,ICE,6,.004)
        box(s*11.4,3.81,-.75,.2,3.62,7.5,WALL,True)
        rail((s*1.42,2,4.44),(s*11.4,2,4.44),8,IRON,True)
        for x in [2,6,10]:
            for z in [-4,4]:box(x*s,.91,z,.24,1.82,.24,IRON,True)
        desk(s*4,2,-3,3,'logs' if s==1 else 'dispatch')
    box(0,3.81,-4.4,23,3.62,.2,WALL,True)
    box(0,5.69,-.63,23.52,.38,8.51,IRON,True,top=SNOW)
    box(0,5.14,3,2.27,1,.24,WALL,True)
    box(0,4.92,3.22,.57,.28,.23,EMBER)
    light(0,4.7,3.65,6)
    light(0,4.8,-1,8)
    dish(8,5.88,0)
    for i in range(3):
        a=V((3+cos(i*tau/3)*.51,5.88,sin(i*tau/3)*.51))
        b=V((3+cos((i+1)*tau/3)*.51,5.88,sin((i+1)*tau/3)*.51))
        rod(a,a+Y*11,.056,IRON)
        for j in range(11):rod(a+Y*j,b+Y*(j+1),.029,IRON)
    # Snowcat parked beside the stair.
    for s in signs:
        box(-7+s*1.18,.58,10,.7,1.16,4.5,IRON,True)
        for j in range(18):box(-7+s*1.18,1.15,8+j*.232,.74,.12,.16,PLATE)
    box(-7,1.32,10,2.71,.62,4.1,CANVAS,True)
    box(-7,2.25,10.63,2.52,1.24,2.28,CANVAS,True,GLASS)
    box(-7,2.95,10.63,2.72,.19,2.49,SNOW)
    for i in range(19):
        x=rand(-11,11)
        if abs(x)>3:
            lump((x,0,rand(3.3,4.8)),(1.7,rand(.39,1.37),1.14),SNOW,10)
            solid((x,.46,4.1),(2.2,.92,1.5))
    box(-7,.54,12.66,3.82,1.07,.29,RUST,True,top=SNOW)
    finish()
for make in (lodge,lake,cathedral,rest,passage,plain,falls,station):make()
exec((src/'export.py').read_text())
