"""Local set dressing. Called before each site is baked by build.py."""
def record(x,y,z,n,w=.7):
    box(x,y,z,w+.07,w+.07,.084,IRON,front=n+32)
    for s in signs:
        for t in signs:rod((x+s*w*.5,y+t*w*.5,z+.04),(x+s*w*.5,y+t*w*.5,z+.062),.016,TIN,5)

def lantern(x,y,z):
    rod((x,y,z),(x,y+.07,z),.15,IRON)
    rod((x,y+.07,z),(x,y+.34,z),.12,LAMP)
    for s in signs:rod((x+s*.13,y,z),(x+s*.13,y+.37,z),.017,IRON,4)
    rod((x,y+.34,z),(x,y+.43,z),.17,GOLD,7,.07)
    light(x,y+.28,z+.12,3,2.7)

def cord(x,y,z,length):
    pts=[(x,y,z)]
    for j in range(1,7):
        pts.append((x+.14*sin(j*.65),y-j*length/6,z+.092*sin(j)))
    path(pts,.024,MOSS,4)
    for j in range(2,6):
        a=V(pts[j])
        b=a+X*.15*(-1)**j-Y*.15
        face([a,b+Z*.09,b-Y*.18,b-Z*.09],MOSS)

def fence(x,y,z,w,h):
    for s in signs:
        rod((x+w*.5*s,y,z),(x+w*.5*s,y+h,z),.058,IRON)
        rod((x-w*.5,y+(s+1)*h*.5,z),(x+w*.5,y+(s+1)*h*.5,z),.052,IRON)
    for s in signs:
        for i in range(-10,int(w*5)+1):
            a=max(0,-i*.2)
            b=min(h,w-i*.2)
            if b>a:rod((x+s*(i*.2+a-w*.5),y+a,z),(x+s*(i*.2+b-w*.5),y+b,z),.012,TIN,4)

def dress():
    if key=='Station':
        # A snapped restraint, a dropped tray and an open incubator.
        record(-4.55,1.31,1.217,0,.6)
        record(-3.91,1.63,-2.575,11,.76)
        record(-1, -2.37,-21.317,9,.91)
        record(5.7,5.02,-2.77,1,.82)
        for x in [-4,-1.6]:
            box(x,.82,4.52,.17,.65,.055,TARP)
            box(x,.52,4.53,.23,.16,.074,TIN)
        panel((-3.43,1.082,4.09),X*.61,-Z*.86,WALL)
        panel((-3.43,.67,4.514),X*.61,Y*.82,WALL)
        for i in range(16):
            a=i*2.39
            lump((-2.82+.65*cos(a),1.087,3.72+.41*sin(a)),(.075,.032,.048),BONE,5)
        box(-1.58,.038,4.96,.7,.076,.46,TIN,angle=-.42)
        for i in range(3):
            rod((-1.74+i*.25,.12,4.91+i*.08),(-1.56+i*.25,.12,4.82+i*.08),.043,GLASS)
        fence(1.96,0,-2.64,1.84,2.55)
        solid((1.96,1.28,-2.64),(1.84,2.56,.11))
        # Emergency route lighting and conduit down the ramp.
        for j in range(6):
            z=-3.5-j*1.58
            rod((.75,1.26-.65*j,z),(.75,.61-.65*j,z-1.58),.053,GOLD)
        for x in [-8.7,9.25]:
            path([(x,0,7.54),(x,6.58,7.54),(x,6.74,8.41)],.094,RUST)
        for j in range(35):
            x=rand(-10,10)
            cord(x,6.72,8.37,rand(.46,2.97))
        for j in range(8):
            x=-8.2+(j%4)*1.22
            top=crate(x,0,10.8+1.27*(j//4),.95)
            if j in (0,1,3,4):crate(x,top,10.8+1.27*(j//4),.81)
        lantern(-6.36,.97,1.14)
    elif key=='Post':
        # Unanswered radio, coiled lead, logbooks, binoculars, signal mast.
        record(1.62,7.275,-2.64,3,.54)
        box(1.62,7.22,-2.85,.65,.5,.38,GREEN)
        for j in range(4):
            box(-.39+.118*j,7.19,-2.75,.106,.44-.02*(j%2),.35,DUFF if j%2 else TARP)
        for side in signs:
            rod((.27+side*.1,7.065,-2.31),(.29+side*.1,7.065,-2.57),.09,IRON,8,.056)
        box(.28,7.07,-2.44,.24,.057,.054,TIN)
        path([(2.35+.029*sin(j*2),7.19-j*.022,-2.14+.03*cos(j*2)) for j in range(34)],.013,RUST,4)
        record(-2.72,7.78,-3.375,13,.72)
        for h in [10,10.49,10.98]:rod((.88,h,0),(3.12,h,0),.044,TIN)
        for s in signs:
            rod((2,12,0),(3*s,9.18,2.81),.022,IRON,4)
        for j in range(9):box(-3.15+j*.79,8.76,4.16,.73,.18,.55,GOLD)
    elif key=='Pump':
        # The screen was taken off the inlet and leaned against the shed.
        record(-5.45,1.57,-6.221,2,.98)
        record(4.35,1.62,-5.19,10,.73)
        fence(4.6,0,3.2,2.63,2.0)
        solid((4.6,1,3.2),(2.66,2,.13))
        for j in range(6):
            rod((3.33+j*.5,.06,3.86),(3.33+j*.5,.18,3.86),.091,IRON,6)
        for x in [-5.22,6]:
            box(x,.105,-1.18,2.14,.21,2.99,IRON)
            for dx in [-.52,0,.52]:
                rod((x+dx,1.95,-.48),(x+dx,2.52,-.48),.063,RUST)
            for j in range(3):
                path([(x+j*.22,2,-1.69),(x+j*.22,3.7,-1.69),(x+j*.22,3.7,-6.3)],.07,GOLD)
        for j in range(3):
            box(-5.51+j*.88,2.73,4.55,.77,1.24,.15,IRON)
            for k in range(6):box(-5.51+j*.88,2.23+k*.2,4.66,.73,.061,.16,TIN)
        lantern(-3.98,.97,-5.47)
    elif key=='Wreck':
        # Seat harnesses, oxygen bottle, exposed control runs and a torn cargo net.
        for x in [-1.32,-.61]:
            for s in signs:
                path([(x+.19*s,1.43,-1.04),(x+.12*s,.67,-1.025),(x+.21*s,.64,-.61)],.035,TARP,4)
                box(x+s*.2,.64,-.63,.1,.057,.11,TIN)
        for s in signs:
            path([(-2.6,2.74,s*1.36),(-1.7,2.86,s*1.38),(.64,2.73,s*1.37),(2.1,2.81,s*1.31)],.052,GOLD)
            for j in range(7):
                x=-1.75+j*.54
                box(x,.034,s*1.18,.48,.021,.19,STRIPE)
        record(1.16,.74,-1.014,4,.67)
        record(-1.41,1.96,-1.215,12,.51)
        rod((-1.45,2.255,-1.22),(-1.45,3.19,-1.04),.05,IRON)
        for j in range(3):
            path([(-.4+j*.38,3.26,1),(-.27+j*.38,2.48,1.13),(-.38+j*.38,2.15+j*.18,1.24)],.034,TARP,4)
            box(-.38+j*.38,2.15+j*.18,1.24,.115,.124,.069,TIN)
        for y in [.24,1.1]:rod((-1.49,y,.72),(-1.49,y+.084,.72),.18,IRON)
        for j in range(4):
            box(-3-j*1.39,.019,2.68+j*.45,2.11,.036,.38,MUD,angle=.29)
        lantern(-2.18,0,2.67)
    elif key=='Grove':
        for z in [3.24,3.67]:
            rod((2.57,1.55,z),(3.23,1.55,z),.084,TARP)
        record(2.21,1.17,3.72,5,.51)
        box(2.36,1.24,3.52,.57,.53,.33,IRON)
        for i in range(19):
            z=9.85-i*.89
            x=-2.4+.22*sin(i*.73)
            y=1.41+.77*cos(i*.41)
            for j in range(3):
                lump((x-.18*j,y+.19*j,z+.09*j),(.51,.081,.32),BONE if not j else WOOD,7)
        for j in range(23):
            x=rand(-2.38,2.38)
            cord(x,1+math.sqrt(10-x*x),10.11,rand(.5,2.08))
        for j in range(16):track(.45*sin(j*.91),.018,8-j*1.16,.34)
        for j in range(4):
            rod((-2.88,.92,6+j*.23),(-2.43,2.23,6.6+j*.23),.045,CLAY,5)
    elif key=='Hollow':
        box(22.39,1.94,7.11,.71,.66,.31,IRON)
        record(22.39,1.94,7.29,6,.61)
        lantern(20.72,1.61,7.4)
        egg((22.93,1.84,7.41),.24,.23,True)
        light(14,2.9,11,8,2.3)
        # Left-bank intake hut and exposed pipe dropping to the pool.
        box(-19,13,-8,6.4,6.6,5,WALL,True)
        box(-19,16.38,-8,6.96,.28,5.7,IRON)
        box(-19,14.7,-5.41,6.44,.41,.21,GOLD)
        record(-19,14.94,-5.24,14,1.85)
        for x in [-21,-17]:
            box(x,15.43,-5.29,1.46,.68,.2,GLASS)
            rod((x,16.5,-8),(x,19+rng.random(),-8),.052,IRON)
        path([(-17,14,-6),(-17,14,-2),(-17,13,-1),(-17,5,-1),(-17,3,1),(-17,3,4),(-17,-1,5)],.41,GREEN,9)
        for i in range(4):rod((-17,6+i*2,-1),(-17,6.22+i*2,-1),.53,RUST,9)
        for j in range(47):
            x=rand(-30,30)
            if -11<x<6:continue
            z=-6+max(0,min(1,(14-abs(x-19))/7))*11
            cord(x,12.5+sin(x*.21),z,rand(1.6,6))
        for x in [-11,-9,6,8]:
            for j in range(4):
                lump((x+rand(-1.,1.),.1,rand(1,6)),(1.5,rand(.46,1.2),1.41),ROCK,8)
    elif key=='Nursery':
        # Collapsed net on the rim. A cable runs back to the counting station.
        for x in [-9,-3]:
            rod((x,2,-12),(x,6,-12),.13,IRON)
            rod((x,5,-12),(x+1.22,3,-10.6),.083,GOLD)
        fence(-6,4,-12,6,2)
        for j in range(6):cord(-8.7+j*.94,5.94,-11.89,rand(1.6,3.4))
        record(5.62,1.44,-7.06,7,.82)
        box(5.62,1.41,-7.25,.94,.88,.31,GREEN)
        lantern(3.6,.97,-7.03)
        path([(2.68,.05,1.83),(3.4,.06,1.4),(3.16,.06,-2),(4,.09,-3.84),(5.7,.06,-5.51),(5.73,.09,-6.51),(5.73,1.33,-7.01)],.035,GOLD,5)
        for x,z in [(-9,4),(10,1),(-6,-5)]:
            rod((x+2.9,0,z),(x+2.9,1.44,z),.044,IRON)
            panel((x+3.14,1.27,z),X*.49,Y*.29,GOLD)
    elif key=='Bones':
        record(-8.1,1.37,8.33,8,.72)
        box(-8.1,1.33,8.15,.8,.72,.33,WOOD)
        lantern(-10.51,.97,8.46)
        record(12.89,1.41,4.38,15,.61)
        rod((12.89,.91,4.26),(12.89,1.7,4.26),.047,WOOD)
        # Field grid, lowered sample trays, survey level and string line.
        for j in range(4):
            for z in [4.31,5.83]:
                x=-14.29+j*2.22
                box(x,.04,z,2.06,.08,1.34,MUD)
                for side in signs:box(x+side,.09,z,.07,.13,1.38,WOOD)
                for k in range(4):
                    a=rand(-.43,.2)
                    rod((x+a,.17,z-.48+k*.29),(x+a+.56,.17,z-.4+k*.29),.096,BONE,6,.062)
        for j in range(3):
            rod((6,1.44,9),(6+.76*cos(j*tau/3),0,9+.76*sin(j*tau/3)),.047,GOLD)
        box(6,1.58,9,.43,.33,.38,IRON)
        rod((6,1.62,8.58),(6,1.62,9.36),.14,GOLD)
        for j in range(4):
            rod((15.32+j*.18,.35,2.08),(15.13+j*.18,1.42,2.29),.036,CLAY)
