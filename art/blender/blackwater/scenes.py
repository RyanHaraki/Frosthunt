"""Local set dressing. Called before each site is baked by build.py."""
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

def terminal(x,base,z,index):
    # A stepped CRT case, recessed phosphor screen and lower control strip.
    box(x,base+.038,z,.53,.076,.44,IRON)
    y=base+.37
    box(x,y-.022,z-.062,.66,.524,.45,GREEN)
    front=z+.16
    box(x,y-.022,front,.748,.54,.055,IRON)
    panel((x,y,front+.029),X*.616,Y*.417,32+index)
    for side in signs:
        box(x+side*.337,y,front+.049,.064,.422,.071,GREEN)
    box(x,y+.237,front+.049,.74,.058,.071,GREEN)
    box(x,y-.25,front+.049,.74,.086,.071,GREEN)
    for i in range(3):
        rod((x+.125+i*.061,y-.248,front+.08),(x+.125+i*.061,y-.248,front+.099),.017,TIN,8)
    box(x-.29,y-.25,front+.087,.032,.012,.007,LAMP)
    for i in range(6):box(x,y+.242,z-.189+i*.043,.39,.006,.017,IRON)

def field_glasses(x,base,z):
    y=base+.072
    for side in signs:
        a=x+.086*side
        def barrel(lo,hi,r,t,end=None,caps=True):
            rod((a,y,z+lo),(a,y,z+hi),r,t,12,end,caps)
        barrel(-.166,-.124,.041,IRON)
        barrel(-.124,-.096,.037,TIN)
        barrel(-.096,.052,.055,GREEN,.072)
        barrel(.052,.086,.072,IRON)
        barrel(.086,.097,.071,TIN)
        barrel(.097,.129,.072,IRON,caps=False)
        barrel(.096,.129,.058,IRON,caps=False)
        # Front annulus around a recessed objective.
        for i in range(12):
            def ring(j,r):return (a+r*cos(j*tau/12),y+r*sin(j*tau/12),z+.129)
            face([ring(i,.058),ring(i,.072),ring(i+1,.072),ring(i+1,.058)],IRON)
        barrel(.098,.101,.058,45)
        for j in range(5):barrel(-.092+j*.014,-.086+j*.014,.061+j*.0016,IRON)
    box(x,y,z-.01,.17,.037,.107,IRON)
    rod((x,y,z-.1),(x,y,z+.046),.018,TIN,10)
    rod((x,y+.015,z-.066),(x,y+.015,z-.016),.036,IRON,12)

# Coated glass is record atlas cell 13. Keep the glass behind the metal lip.
def objective(p,axis,r):
    axis=axis.normalized()
    side=axis.cross(Y).normalized()
    up=side.cross(axis)
    glass=p-axis*r*.12
    rod(glass-axis*.002,glass,r*.87,45,12)
    rod(glass,p,r*.86,IRON,12,caps=False)
    rod(p-axis*r*.33,p,r,IRON,12,caps=False)
    def rim(i,radius):
        angle=i*tau/12
        return p+radius*(cos(angle)*side+sin(angle)*up)
    for i in range(12):
        face([rim(i,.86*r),rim(i,r),rim(i+1,r),rim(i+1,.86*r)],TIN)

def trail_camera():
    p=V((2.165,1.68,3.54))
    # Bolted backplate on the log and a joint under the housing.
    box(2.88,1.45,3.54,.67,.38,.19,IRON)
    for z in [3.46,3.62]:
        rod((2.62,1.52,z),(2.175,1.37,z),.036,TIN)
    rod((p.x,1.32,p.z),(p.x,1.46,p.z),.078,IRON,10)
    box(p.x,1.436,p.z,.25,.038,.21,TIN)
    box(*p,.36,.46,.205,GREEN)
    box(p.x,p.y,p.z+.107,.37,.467,.034,IRON)
    box(p.x,p.y,p.z+.132,.343,.436,.025,GREEN)
    # Chamfered rain hood, latch, hinge and a rear battery door.
    box(p.x,1.922,3.601,.407,.029,.363,TIN)
    for sign in signs:
        x=p.x+sign*.184
        box(x,1.87,3.70,.022,.101,.148,TIN)
        for y in [1.53,1.79]:
            box(x,y,3.635,.034,.088,.077,IRON)
            rod((x,y-.038,3.667),(x,y+.038,3.667),.014,TIN)
        for y in [1.49,1.87]:
            a=p+X*sign*.147+Y*(y-p.y)
            rod(a+Z*.142,a+Z*.151,.01,TIN,6)
    box(p.x,1.669,3.431,.293,.337,.022,IRON)
    box(p.x,1.669,3.414,.264,.307,.014,GREEN)
    for y in [1.57,1.79]:box(p.x,y,3.403,.116,.013,.011,TIN)
    # Glass, shaded infrared window and status light.
    for z,d,r,t in [(.143,.046,.111,IRON),(.189,.018,.097,TIN),(.207,.058,.091,IRON)]:
        rod(p+Z*z,p+Z*(z+d),r,t,12)
    objective(p+Z*.285,Z,.099)
    box(p.x,1.526,3.694,.178,.054,.023,IRON)
    for i in range(-2,3):box(p.x+.029*i,1.526,3.71,.019,.033,.01,TIN)
    rod((2.05,1.811,3.682),(2.05,1.811,3.698),.013,LAMP,8)

def tripod(p,h,t):
    # Telescoping legs with clamped joints, a spreader and rubber feet.
    for i in range(3):
        v=X*cos(i*tau/3)+Z*sin(i*tau/3)
        a=p+v*.062
        b=p+v*.55-Y*h
        rod(a,a.lerp(b,.55),.038,t,6)
        rod(a.lerp(b,.55),b,.022,TIN)
        for f in [.01,.525,.96]:rod(a.lerp(b,f),a.lerp(b,f+.04),.042,IRON)
        rod(a.lerp(b,.41),p-Y*.38,.013,IRON)
    rod(p-Y*.42,p+Y*.08,.033,TIN)
    rod(p-Y*.046,p+Y*.065,.104,IRON,10)
    rod(p+Y*.065,p+Y*.095,.089,t,10)

def spotting_scope():
    base=V((-1.76,7.19,-1.37))
    tripod(base,1.19,GREEN)
    p=base+Y*.264
    axis=(-Z+.15*Y).normalized()
    def tube(lo,hi,r,t,end=None):
        rod(p+axis*lo,p+axis*hi,r,t,12,end)
    box(base.x,7.32,base.z,.141,.114,.18,IRON)
    tube(-.33,.16,.093,GREEN,.116)
    tube(.16,.36,.116,GREEN,.164)
    tube(.36,.48,.164,IRON)
    tube(.46,.473,.168,TIN)
    objective(p+axis*.511,axis,.164)
    for i in range(5):tube(-.21+i*.021,-.194+i*.021,.111,IRON)
    tube(-.36,-.325,.101,TIN)
    tube(-.43,-.36,.061,IRON)
    tube(-.486,-.43,.069,IRON)
    objective(p-axis*.499,-axis,.069)
    rod(p+Y*.084,p+Y*.147,.047,IRON,10)
    rod(p+Y*.14,p+Y*.167,.051,TIN,10)
    rod(base,base+Z*.37-Y*.19,.013,TIN)
    rod(base+Z*.37-Y*.19,base+Z*.51-Y*.26,.025,IRON)

def survey_level():
    base=V((6,1.29,9))
    tripod(base,1.29,GOLD)
    p=base+Y*.249
    rod(base+Y*.09,base+Y*.139,.119,TIN,12)
    for side in signs:
        rod(base+Y*.099+X*side*.092,base+Y*.14+X*side*.092,.028,IRON,8)
    box(*p,.237,.215,.298,GOLD)
    box(*p,.243,.061,.302,IRON)
    box(*p,.245,.044,.296,TIN)
    rod(p-Z*.142,p-Z*.209,.093,IRON,12)
    rod(p-Z*.206,p-Z*.248,.101,GOLD,12)
    objective(p-Z*.268,-Z,.101)
    rod(p+Z*.14,p+Z*.232,.064,IRON,10)
    objective(p+Z*.244,Z,.056)
    for side in signs:
        rod(p+X*side*.11,p+X*side*.164,.05,IRON,10)
        rod(p+X*side*.154,p+X*side*.177,.043,TIN,10)
        box(p.x+side*.095,p.y+.147,p.z,.023,.096,.046,IRON)
    box(p.x,p.y+.195,p.z,.211,.027,.047,GOLD)

def dress():
    if key=='Station':
        # A snapped restraint, a dropped tray and an open incubator.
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
        terminal(1.57,6.97,-2.69,3)
        field_glasses(.31,6.975,-2.47)
        # Radio chassis, side cradle and an insulated lead with both ends attached.
        box(2.51,7.19,-2.59,.62,.44,.51,GREEN,front=RADIO)
        box(2.14,7.17,-2.47,.14,.13,.21,IRON)
        box(2.125,7.18,-2.37,.105,.26,.096,TARP)
        for y in [7.08,7.29]:
            box(2.125,y,-2.327,.127,.088,.13,IRON)
        for j in range(4):
            box(2.125,7.26+j*.018,-2.259,.093,.009,.009,TIN)
        path([(2.125,7.05,-2.34),(2.125,7.025,-2.15),(2.14,6.91,-2.105),
              (2.18,6.77,-2.088),(2.24,6.73,-2.08),(2.31,6.77,-2.088),
              (2.36,6.91,-2.105),(2.36,7.025,-2.15),(2.36,7.057,-2.35)],.012,IRON,6)
        for j in range(4):
            box(-.39+.118*j,7.19,-2.75,.106,.44-.02*(j%2),.35,DUFF if j%2 else TARP)
        for h in [10,10.49,10.98]:rod((.88,h,0),(3.12,h,0),.044,TIN)
        for s in signs:
            rod((2,12,0),(3*s,9.18,2.81),.022,IRON,4)
        for j in range(9):box(-3.15+j*.79,8.76,4.16,.73,.18,.55,GOLD)
    elif key=='Pump':
        # The screen was taken off the inlet and leaned against the shed.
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
        for j in range(3):
            path([(-.4+j*.38,3.26,1),(-.27+j*.38,2.48,1.13),(-.38+j*.38,2.15+j*.18,1.24)],.034,TARP,4)
            box(-.38+j*.38,2.15+j*.18,1.24,.115,.124,.069,TIN)
        for y in [.24,1.1]:rod((-1.49,y,.72),(-1.49,y+.084,.72),.18,IRON)
        lantern(-2.18,0,2.67)
    elif key=='Grove':
        trail_camera()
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
        lantern(20.72,1.61,7.4)
        egg((22.93,1.84,7.41),.24,.23,True)
        light(14,2.9,11,8,2.3)
        # Left-bank intake hut and exposed pipe dropping to the pool.
        box(-19,13,-8,6.4,6.6,5,WALL,True)
        box(-19,16.38,-8,6.96,.28,5.7,IRON)
        box(-19,14.7,-5.41,6.44,.41,.21,GOLD)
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
        for x in [-13,-11]:
            for j in range(4):
                lump((x+rand(-1.,1.),.1,rand(1,6)),(1.5,rand(.46,1.2),1.41),ROCK,8)
    elif key=='Nursery':
        # Collapsed net on the rim. A cable runs back to the counting station.
        for x in [-9,-3]:
            rod((x,2,-12),(x,6,-12),.13,IRON)
            rod((x,5,-12),(x+1.22,3,-10.6),.083,GOLD)
        fence(-6,4,-12,6,2)
        for j in range(6):cord(-8.7+j*.94,5.94,-11.89,rand(1.6,3.4))
        lantern(3.6,.97,-7.03)
        path([(2.68,.05,1.83),(3.4,.06,1.4),(3.16,.06,-2),(4,.09,-3.84),(5.7,.06,-5.51),(5.73,.04,-6.51),(6.21,.04,-6.56)],.035,GOLD,5)
        for x,z in [(-9,4),(10,1),(-6,-5)]:
            rod((x+2.9,0,z),(x+2.9,1.44,z),.044,IRON)
            panel((x+3.14,1.27,z),X*.49,Y*.29,GOLD)
    elif key=='Bones':
        box(12.48,.947,4.47,.58,.054,.54,TARP,angle=.13,top=40)
        for i in range(10):box(11.31+i*.074,.934,4.23,.074,.028,.105,IRON if i%2 else WALL)
        box(11.59,.941,4.55,.49,.042,.048,GOLD)
        box(11.85,.946,4.55,.12,.056,.074,IRON)
        box(11.96,.947,4.55,.12,.052,.078,TARP)
        lantern(-10.51,.97,8.46)
        # Field grid, lowered sample trays, survey level and string line.
        for j in range(4):
            for z in [4.31,5.83]:
                x=-14.29+j*2.22
                box(x,.04,z,2.06,.08,1.34,MUD)
                for side in signs:box(x+side,.09,z,.07,.13,1.38,WOOD)
                for k in range(4):
                    a=rand(-.43,.2)
                    rod((x+a,.17,z-.48+k*.29),(x+a+.56,.17,z-.4+k*.29),.096,BONE,6,.062)
        survey_level()
        for j in range(4):
            rod((15.32+j*.18,.35,2.08),(15.13+j*.18,1.42,2.29),.036,CLAY)
