"""Run with Blender 5 --background --python art/blender/frontier/build.py."""
from pathlib import Path
exec((Path(__file__).resolve().parent.parent/'site_tools.py').read_text())
out=out.parent/'frontier'
out.mkdir(exist_ok=True)
rng.seed(816)
ICE,SNOW,FUR,CANVAS,EMBER,CLIFF=48,64,80,96,112,128
MASONRY,ENAMEL,RUBBER,OPTIC,BRASS=176,192,208,224,240
for name,rgb in [('glacier',(.19,.54,.82)),('drift',(.92,.95,1)),('pelt',(.27,.12,.05)),('canvas',(.92,.29,.06)),('ember',(1,.48,.08)),('cliff',(.35,.31,.28)),('crust',(.45,.76,.92)),('window',(.06,.13,.21)),('masonry',(.34,.31,.28)),('enamel',(.7,.31,.08)),('rubber',(.04,.04,.04)),('optic',(.06,.15,.19)),('brass',(.54,.42,.25))]:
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
    # Shelves, cot, field charts, split firewood and rough benches.
    for i in range(4):
        box(-4.29,.55+i*.56,-.93,.84,.095,3.6,WOOD)
        for j in range(7):
            x=-4.25
            z=-2.39+j*.461
            h=rand(.18,.38)
            rod((x,.6+i*.56,z),(x,.6+i*.56+h,z),rand(.078,.145),rng.choice([TIN,RUST,GREEN]))
    box(-4.29,1.22,-.93,.84,2.44,.11,WOOD)
    solid((-4.32,1.24,-.93),(.85,2.48,3.6))
    for z in [-2.72,.84]:box(-4.29,1.24,z,.89,2.48,.11,WOOD)
    for x in [-1.96,1.96]:
        box(x,2.39,4,.1,2.78,.22,WOOD)
    box(0,3.24,4,10,.14,.28,WOOD)
    for z in [-2.2,0,2.2]:
        box(0,3.61,z,10,.21,.25,WOOD)
        for side in signs:rod((side*4.86,2.21,z),(side*3.21,3.61,z),.137,BARK)
    wood=len(verts)
    for i in range(20):
        x=.77+i%4*.22
        y=.17+i//4*.212
        rod((x,y,-3.68),(x,y,-2.98+rand(-.06,.06)),.108,BARK)
    solid((1,.51,-3.31),(.92,1.1,.8))
    wood_end=len(verts)
    box(-1.62,.41,-3.02,3.06,.58,1.11,WOOD,True,top=TARP)
    lump((-2.69,.71,-3.06),(.51,.21,.47),TARP)
    panel((-1.67,1.98,-3.816),X*1.93,Y*1.3,MAP)
    desk(-2.7,.046,1.6,3.1,'writing')
    box(-2.71,1.036,1.6,3.33,.04,1.03,WOOD)
    # A loose square chart between the books and radio.
    panel((-2.79,1.059,1.62),X*.74+Z*.048,X*.048-Z*.74,MAP)
    box(-2.83,.51,.51,1.64,.13,.49,WOOD,True)
    for x in [-3.49,-2.17]:box(x,.28,.51,.12,.45,.4,BARK)
    for i in range(3):
        box(-3.53,1.078+i*.045,1.56,.54,.045,.38,TARP,angle=.12*i)
    rod((-2.29,1.056,1.29),(-2.29,1.27,1.29),.085,TIN)
    for i in range(8):
        a=i*pi/4
        rod((-3.95+.12*sin(a),1.08,1.5+.12*cos(a)),(-3.95+.12*sin(a),1.36,1.5+.12*cos(a)),.009,IRON)
    light(-3.34,1.69,1.34,5,2.8)
    light(3.0,1.27,1.26,6,2.8)
    lamp(-3.95,1.056,1.5)
    radio(-1.86,1.056,1.58,pi)
    hearth=len(verts)
    # Broken courses of fieldstone over a sooty firebox.
    box(2.8,1.68,-3.83,2.85,3.36,.12,RUBBER)
    for j in range(10):
        for lo,hi in ([(1.35,1.97),(3.63,4.25)] if j<4 else [(1.35,4.25)]):
            while lo<hi-.01:
                w=rand(.38,.85)
                if hi-lo-w<.29:w=hi-lo
                x=lo+w/2
                rings=[]
                for y,r in [(-.17,.85),(-.11,1),(.09,1),(.17,.81)]:
                    rings.append([V((x+a*w*r*.51,.17+j*.335+y+rand(-.022,.022),-3.43+b*r*.43+rand(-.043,.043)))
                                  for a,b in [(-1,-.75),(-.76,-1),(.71,-1),(1,-.69),(1,.7),(.74,1),(-.7,1),(-1,.75)]])
                skin(rings,MASONRY)
                for row in [rings[0],rings[-1]]:face(row,MASONRY,[(0,0)]*8)
                lo+=w
    solid((2.8,1.6,-3.49),(2.9,3.4,1.05))
    box(2.8,1.64,-3.1,3,.17,.59,WOOD)
    for i in range(6):rod((2,.13,-3.6+i*.11),(3.55,.16,-3.6+i*.11),.088,BARK)
    for i in range(3):
        rod((2.08,.23,-3.58+i*.17),(3.52,.31,-3.55+i*.17),.086,RUBBER)
    for i in range(14):
        lump((rand(2.18,3.42),.28,rand(-3.54,-3.16)),(.081,.046,.07),EMBER,5)
    lump((2.8,2.31,-3),(.27,.45,.25),BONE)
    for s in signs:
        p=V((2.8,2.46,-2.95))
        curve([p,p+X*s*.5,p+V((s*1,.38,0)),p+V((s*1.21,.95,.05))],.093,BONE)
        for j in range(3):
            q=p+V((s*(.48+.21*j),.15*j,0))
            rod(q,q+V((s*.04,.44,.14)),.045,BONE,6,.006)
    # Angle the gathering space towards both the fire and the lake.
    for j in [*range(wood,wood_end),*range(hearth,len(verts))]:
        x,y,h=verts[j]
        verts[j]=(.9+y,1.4-x,h)
    for b in info['boxes']:
        if b[0]>0 and b[2]<-3 and b[3]<3:
            b[0],b[2],b[3],b[5]=.9-b[2],b[0]-1.4,b[5],b[3]
    for s in signs:
        box(s*3,1.07,4,4.12,.11,.36,WOOD)
        box(s*3,2.2,4,4.12,.07,.18,WOOD)
    box(-2.77,.38,2.72,.64,.12,.64,WOOD)
    for side in signs:
        box(-2.77+side*.27,.53,3,.064,1,.065,WOOD)
        box(-2.77+side*.27,.2,2.46,.064,.41,.065,WOOD)
    for h in [.61,.83,.98]:box(-2.77,h,3,.58,.094,.064,WOOD)
    solid((-2.77,.5,2.72),(.62,.98,.6))
    finish()
def drift(x,z,w,d,h):
    # Taper a rolling snow lip into the ground, with the crest on the lee side.
    rings=[]
    for j in range(11):
        v=j/10
        row=[]
        for i in range(28):
            a=tau*i/28
            r=(1-v)*(1+.062*sin(4*a+x)+.048*sin(7*a+z))
            y=h*(.5-.5*cos(pi*v))*(1+r*.24*sin(5*a+z))-.034
            row.append(V((x+w*(r*cos(a)+.16*v),y,z+d*(r*sin(a)-.32*v))))
        rings.append(row)
    skin(rings,SNOW,7)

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
    drift(-.4,.82,3.52,1.26,.39)
    drift(1.59,.78,1.94,1.15,.24)
    for i in range(23):
        p=(rand(-14,-9),0,rand(-9,2))
        lump(p,(1.3,rand(.31,1.06),.96),ICE)
        solid(p,(2,2,1.6))
    finish()
def cathedral():
    start('Vault','The Blue Cathedral',-550,88,-280)
    # A glacial ridge crosses the passage. Its flanks sink into the terrain.
    # Both end walls and the east buttress follow the actual tunnel rims.
    def summit(x,z):
        spine=math.exp(-((x+6+4*sin(.12*z))/15)**2-((z+8)/24)**2)
        corner=max(0,(abs(x)-14)/10)*max(0,(abs(z)-18)/14)
        return 17-8*corner+24*spine+2.2*sin(.21*x+.12*z)+1.3*cos(.24*z-.21*x)+.58*sin(.41*x+.37*z)
    def crown(x,z):
        return V((x,summit(x,z),z))
    for x in range(-24,24,2):
        for z in range(-32,32,2):
            a,b,c,d=[crown(x+dx,z+dz) for dx,dz in [(0,0),(2,0),(2,2),(0,2)]]
            face([a,b,c,d],CLIFF)
    # Recess the outer rim into the rock skirt. Its samples follow the
    # irregular ice cross-section rather than the two-metre crest grid.
    for normal,width in [(X,32),(-X,32),(Z,24),(-Z,24)]:
        tangent=Z if width==32 else X
        for i in range(-width,width,2):
            a,b=[normal*(56-width)+tangent*k for k in (i,i+2)]
            a,b=crown(a.x,a.z),crown(b.x,b.z)
            face([a,b,b-Y*2.6,a-Y*2.6],CLIFF)
    def apron(edge,normal):
        last=None
        for p in edge:
            phase=(p.x if normal.z else p.z)*.53
            peak=crown(p.x,p.z)-Y*.55
            row=[p]
            for j in range(1,8):
                t=j/8
                q=p.lerp(peak,t)
                ledge=sin(pi*t)*(1.3+sin(phase+t*4)+.48*cos(j*2+phase*.8))
                row.append(q+normal*ledge*(1.-abs(p.x)/24 if normal.z else 1.-abs(p.z)/32))
            row.append(peak)
            if last:
                for j in range(8):
                    face([last[j],row[j],row[j+1],last[j+1]],ICE if j==0 else CLIFF)
            last=row
    for side in signs:
        # Ground-level portals open into three protected approaches.
        for x in range(-23,24,2):
            if abs(x)>10:solid((x,14,side*32),(2,32,2))
        solid((0,16,side*32),(20,9,2))
    solid((-24,16,0),(2,36,64))
    for side in signs:solid((24,16,side*19),(2,36,26))
    solid((24,16,0),(2,11,12))
    solid((0,18,0),(46,2,62))
    apron([V((-24,-2,z)) for z in range(-32,33)],-X)
    west={}
    # Meltwater scallops, an off-centre skylight and an eastern branch.
    for side in signs:
        prev=None
        for i in range(65):
            z=i-32
            width=12+1.6*sin(.25*z)+side*1.21*cos(.39*z)
            height=13+2.45*cos(z*.25)+1.3*sin(z*.56)
            row=[]
            for j in range(21):
                a=j*pi/40
                r=1+.061*sin(9*a+.41*z)+.054*sin(5*a-.68*z)+.018*sin(17*a-z*.5)
                gap=3.55*math.exp(-((z-4)/4)**2)
                x=side*((width*r-2.1*sin(2*a))*cos(a)+gap*sin(a))+1.73*sin(a)*cos(z*.22)
                row.append(V((x,height*r*sin(a)-.45,z)))
            if abs(z)==32:
                foot=[V((side*x,-1,z)) for x in range(24,math.ceil(abs(row[0].x)),-1)]
                if side<0:west[z]=foot+row
                else:apron(west[z]+row[::-1]+foot[::-1],Z*(1 if z>0 else -1))
            if prev:
                open_side=side==1 and -5<z<=5
                for j in range(20):
                    if open_side and j<7:continue
                    face([prev[j],row[j],row[j+1],prev[j+1]],ICE)
                if not open_side:solid((side*(width+1),4,z-.5),(4.7,9,1.05))
            prev=row
            if side==1 and abs(z)<6:continue
            if i%2==0:
                p=(side*(width-1.35),0,z)
                lump(p,(1.9,rand(.87,3.8),2.4),ICE)
                solid(p,(2.95,3,3.65))
            if rand(0,1)<.45:
                a=row[rng.randint(9,17)]
                rod(a+Y,a-Y*rand(.5,3.4),rand(.092,.47),ICE,7,.012)
    for i in range(17):
        x=i+8
        row=[V((x,10.8*sin(j*pi/18)-.23,(5.65+.23*cos(.72*x))*cos(j*pi/18))) for j in range(19)]
        if i:
            for j in range(18):face([prev[j],row[j],row[j+1],prev[j+1]],ICE)
        else:
            # A rounded lip gives the open end of the branch visible thickness.
            for k in range(1,7):
                rim=[V((x-.75*sin(k*pi/6),a.y*(1+.18*k/6),a.z*(1+.36*k/6))) for a in row]
                if k==1:last=row
                for j in range(18):face([last[j],rim[j],rim[j+1],last[j+1]],ICE)
                last=rim
        prev=row
        for side in signs:solid((x,2,side*5.78),(1.04,5,1.6))
    apron([V((24,-1,z)) for z in range(32,5,-1)]+row+[V((24,-1,z)) for z in range(-6,-33,-1)],X)
    # A freestanding ice arch divides the two routes through the main gallery.
    for i in range(33):
        t=i/32
        x=-11+16*t
        y=6.7*sin(t*pi)**.57-.4
        r=1.12+1.53*abs(2*t-1)**3
        row=[V((x+r*cos(t*pi)*cos(j*pi/8),y-r*sin(t*pi)*cos(j*pi/8),-5+1.5*t+r*sin(j*pi/8))) for j in range(16)]
        if i:skin([prev,row],ICE)
        prev=row
    solid((4.5,2,-3.6),(3.7,5.8,4.36))
    solid((-3,6,-4),(14,1.5,2.8))
    for i in range(110):
        z=rand(-29,29)
        x=rand(2.6,8.4)*rng.choice(signs)
        if x>0 and abs(z)<4:continue
        r=rand(.09,.64)
        lump((x,.01,z),(r,r*.58,r*1.15),CLIFF,7,.27)
    for j in range(5):
        x=-6+sin(j*.61)
        z=11+j*3
        rod((x,0,z),(x,1,z),.055,WOOD)
        if j:path([(old,.91,z-3),(x,.68,z-1.5),(x,.91,z)],.023,GOLD)
        old=x
    lamp(-4,0,17)
    finish()
def sweep(points,t,n=8):
    # Parallel sections along a tapered curved limb or tusk.
    rings=[]
    for j,(p,r) in enumerate(points):
        axis=(points[min(j+1,len(points)-1)][0]-points[max(j-1,0)][0]).normalized()
        u=axis.cross(Z).normalized()
        v=axis.cross(u)
        rings.append([p+r*(u*cos(i*tau/n)+v*sin(i*tau/n)) for i in range(n)])
    skin(rings,t,n)

def mammoth(x,z,k,heading=1,buried=False):
    first=len(verts)
    def p(a,b,c):
        if buried:
            # Hindquarters sink into the bank. Cheek and near tusk tip towards the trench.
            return V((x+a*k,-.39+b*k*.83-.12*a,z+c*k+.31*b+.22*a))
        return V((x+heading*a*k,b*k,z+c*k))
    def tube(path,t):
        sweep([(p(a,b,c),r*k) for a,b,c,r in path],t)
    # A single continuous hide from the sloping rump through the withers to the brow.
    sections=[(-2.29,2.74,2.52,.13),(-2.17,3.08,1.91,.52),(-1.83,3.43,1.42,.87),
              (-1.38,3.65,1.19,1.02),(-.62,3.86,1.11,1.14),(.09,4.15,1.16,1.09),
              (.58,4.28,1.28,.99),(.99,4.12,1.51,.92),(1.25,3.85,1.88,.79),
              (1.55,4.02,2.07,.78),(1.88,4.11,2.15,.78),(2.23,4.01,2.17,.71),
              (2.52,3.73,2.21,.59),(2.68,3.31,2.39,.44),(2.71,2.97,2.7,.16)]
    rings=[]
    for a,top,foot,w in sections:
        rings.append([p(a,foot+(top-foot)*(.5+.5*cos(j*tau/12)),w*sin(j*tau/12)) for j in range(12)])
    skin(rings,FUR,12)
    if not buried:
        tube([(-2,2.9,0,.13),(-2.34,2.22,0,.095),(-2.49,1.4,.11,.05),(-2.52,1.1,.12,.12),(-2.55,.88,.14,.01)],FUR)
    for s in signs:
        lump(p(1.63,3.05,s*.71),(.46*k,.64*k,.19*k),FUR,7,.028)
        lump(p(2.4,3.12,s*.676),(.092*k,.045*k,.046*k),IRON)
        tube([(2.18,3.21,s*.71,.095),(2.42,3.24,s*.686,.067),(2.56,3.16,s*.58,.026)],FUR)
        if not buried:
            for a in [-1.53,.78]:
                stride=.32*s*(1 if a<0 else -1)*heading
                b=a+stride
                tube([(a,2.47,.51*s,.58),(a,1.83,.54*s,.555),(a+.36*stride,1.22,.57*s,.413),
                      (b,.53,.58*s,.32),(b+.046,.23,.59*s,.39),(b+.06,.03,.59*s,.415),(b+.06,-.05,.59*s,.35)],FUR)
        if k>.75:
            if buried:
                if s<0:continue
                tube([(2.44,2.68,.43,.195),(2.53,2.13,.88,.185),(2.47,1.44,1.26,.17),
                      (2.11,.86,1.67,.14),(1.36,.84,2.01,.105),(.69,.96,2.17,.065),(.26,1.38,2.23,.007)],BONE)
            else:
                tube([(2.27,2.69,.42*s,.172),(2.66,2.11,.61*s,.165),(3.15,1.69,.83*s,.14),
                      (3.69,1.57,.97*s,.115),(4.12,1.74,1.02*s,.087),(4.39,2.09,.98*s,.052),(4.43,2.53,.79*s,.008)],BONE)
    tube([(2.42,3.21,0,.37),(2.68,2.79,0,.338),(2.86,2.21,0,.262),(2.87,1.58,0,.212),
          (2.76,.84,.15,.175),(2.85,.35,.17,.148),(3.13,.23,.2,.128),(3.38,.39,.22,.094),(3.43,.57,.21,.074)],FUR)
    if not buried:
        for face_id,indices in enumerate(faces):
            if slots[face_id]!=FUR//16 or indices[0]<first:continue
            for j in indices:
                a,b,c=verts[j]
                uvs[j]=((a-x)*heading/k,c/k)
        solid(p(-.36,1.94,0),(4.16*k,4*k,2.13*k))
        solid(p(2.21,1.86,0),(1.53*k,3.78*k,1.57*k))

def rest():
    start('Rest',"Mammoth's Rest",-605,58,166)
    # Return the ice over the brow and bury both ends in the moraine.
    mammoth(-1,-2.89,1.74,buried=True)
    for i in range(73):
        x=-18+i*.5
        toe=-.61+.016*x*x+.36*sin(x*.72)
        ridge=9+.23*x+sin(x*.49)+.65*cos(x*.92)
        row=[]
        for j in range(24):
            t=j/23
            z=toe-4*t+.39*sin(1.51*x+8*t)+.51*cos(x*.77-13*t)
            row.append(V((x,ridge*t-.35,z)))
        brow=row[-1]
        for j in range(1,7):
            t=j/6
            row.append(brow+V((0,1.1*sin(t*pi)-3*t,-6*t)))
        if i:
            for j in range(len(row)-1):face([prev[j],row[j],row[j+1],prev[j+1]],ICE)
        prev=row
        solid((x,3,toe-2.56),(.53,10,5.6))
        if i%3==0:
            lump(brow,(1.64,.54,1.26),SNOW)
            for j in range(4):
                a=brow+V((rand(-.71,.71),0,rand(.43,.77)))
                rod(a,a-Y*rand(.5,3.1),rand(.085,.16),ICE,6,.01)
    # Thin ablation crust in front of the hide. The ivory stays exposed.
    for i in range(40):
        x=-7+i*.285
        row=[]
        for j in range(19):
            y=j*.36
            z=.57+.42*sin(x*.66+y*.38)-.58*max(0,y-4.1)-.34*max(0,abs(x+1)-4)
            row.append(V((x,y,z)))
        if i:
            for j in range(18):face([prev[j],row[j],row[j+1],prev[j+1]],144)
        prev=row
    solid((2,.98,1.42),(4.5,2.3,1.58))
    for i in range(94):
        a=rand(-15,15)
        b=rand(.19,.86)+.016*a*a
        r=rand(.18,.46) if -2<a<4 else rand(.35,1.46)
        lump((a,.03,b),(r,r*rand(.51,1.58),r*.91),ICE if i%4 else SNOW,8,.26)
    for i in range(36):
        x=rand(-11,11)
        z=rand(2,11)
        if abs(x)<5:continue
        lump((x,0,z),(.91,rand(.24,.84),1.31),CLIFF)
        solid((x,.12,z),(1.4,.6,1.86))
    # Folding survey tripod and a weather-sealed film camera facing the dig.
    for i in range(3):
        v=V((cos(i*tau/3),0,sin(i*tau/3)))
        a=V((-4,1.33,5))+v*.07
        b=V((-4,0,5))+v*.57
        rod(a,a.lerp(b,.6),.031,TIN)
        rod(a.lerp(b,.6),b,.021,IRON)
        for t in [.05,.56,.97]:rod(a.lerp(b,t),a.lerp(b,t+.04),.04,RUBBER)
        rod(a.lerp(b,.35),(-4,.74,5),.01,IRON)
    rod((-4,.64,5),(-4,1.42,5),.034,IRON)
    rod((-4,1.3,5),(-4,1.4,5),.094,RUBBER,10)
    rod((-4,1.37,5),(-3.86,1.22,5.31),.012,TIN)
    rod((-3.86,1.22,5.31),(-3.81,1.17,5.42),.024,RUBBER)
    box(-4,1.42,5,.23,.05,.18,TIN)
    box(-4,1.56,5,.39,.24,.15,RUBBER)
    for y in [1.46,1.675]:box(-4,y,5,.401,.032,.157,TIN)
    for x in [-4.16,-3.85]:
        rod((x,1.45,5),(x,1.68,5),.067,RUBBER,10)
        rod((x,1.69,5),(x,1.72,5),.04,IRON,10)
    rod((-4.16,1.72,5),(-4.16,1.734,5),.021,BRASS)
    box(-4,1.711,5,.145,.067,.14,IRON)
    box(-4,1.755,5,.089,.023,.13,RUBBER)
    box(-4,1.706,5.078,.087,.06,.034,RUBBER,front=OPTIC)
    box(-4,1.56,5.081,.22,.13,.012,IRON)
    box(-4.12,1.628,4.921,.048,.026,.013,BRASS)
    for j in range(3):
        rod((-3.86,1.54+j*.034,4.95),(-3.86,1.54+j*.034,4.92),.009,TIN)
    for side in signs:
        path([(-4+side*.21,1.62,5),(-4+side*.24,1.62,5.02),(-4+side*.21,1.58,5)],.007,BRASS)
    for z,r,d,t in [(4.93,.109,.038,TIN),(4.89,.092,.077,RUBBER),(4.822,.099,.022,BRASS),
                    (4.80,.104,.077,RUBBER),(4.723,.109,.014,TIN),(4.71,.106,.026,RUBBER),(4.683,.088,.006,OPTIC)]:
        rod((-4,1.56,z),(-4,1.56,z-d),r,t,16)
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
    # The broken ridgepole leaves a low, wind-torn lee beside the rock wall.
    for j in range(12):
        z=-2.6+j*.41
        peak=V((-3.83+.18*sin(z),2.37-.72*math.exp(-z*z*1.2),z))
        for side in signs:
            root=V((-3.6+side*1.61,.025,z))
            mid=root.lerp(peak,.47)+V((side*(.27+.05*sin(j*2)),.09*sin(j*3),0))
            row=[root,mid,peak]
            if j:
                for k in range(2):
                    if side==1 and j in [7,8] and k==1:continue
                    a,b=prior[side][k:k+2]
                    face([a,b,row[k+1],row[k]],CANVAS)
            if j in [0,11]:
                path(row,.039,TIN)
                rod(peak,root+X*side*.82,.012,TARP)
                if j==0:face([root,peak,peak-X*.1,V((-3.8,0,z))],CANVAS)
            if j==0 and side==-1:prior={}
            prior[side]=row
            if j in (2,5,9):
                path(row,.016,TARP)
                anchor=root+X*side*.87
                rod(mid,anchor,.015,BARK)
                rod(anchor-Y*.08,anchor+Y*.18,.032,WOOD)
    for side in signs:drift(-3.6+side*1.68,-.23,.97,3.51,.57)
    for s in signs:solid((-3.6+s*1.42,.84,-.42),(.54,1.68,4.76))
    crate(-3.6,0,-1)
    lump((-3.42,.08,.82),(.58,.23,1.13),TARP)
    for s in signs:
        path([(2+s*.62,.1,-1),(2+s*.62,.1,2),(2+s*.62,.49,2.45)],.082,WOOD)
    box(2,.24,.5,1.43,.15,3,WOOD,True)
    for i in range(3):
        z=i-.5
        lump((2,.57,z),(.71,rand(.44,.66),.67),GREEN,10)
        path([(1.32,.26,z),(1.39,.81,z),(1.74,1.09,z),(2.34,1.06,z),(2.67,.72,z),(2.68,.22,z)],.04,CANVAS)
        solid((2,.61,z),(1.44,1.06,.98))
    path([(1.4,.32,2.36),(1.61,.07,2.97),(2.66,.068,3.25),(3.5,.067,4.17),(4.1,.069,4.03)],.034,BARK)
    drift(3.68,-.42,1.94,5.31,.76)
    drift(4.73,2,1.46,2.36,.42)
    finish()
def plain():
    start('Steppe','The Golden Steppe',530,42,485)
    for i in range(14):
        x,z=rand(-30,-19),rand(9,16)
        lump((x,.21,z),(2.2,1.8,2),ROCK)
        solid((x,.77,z),(3.68,2.7,3.58))
    finish()
    for i,(x,z,k) in enumerate([(-17,-6,1.12),(-1,5,.61),(7,-5,1.02),(21,-10,.86)]):
        name='Mammoth'+str(i)
        start(name,name,530+x,42,485+z)
        info['size']=k
        mammoth(0,0,k)
        finish()
def falls():
    start('Falls','Frostfall',460,80,-294)
    # The stream fans out around two ledges and widens into the talus.
    levels=[(-35,20.06,10),(-32,20.26,10),(-30,19,10.4),(-29,14,10.4),
            (-28,6,11),(-25,3,12),(-24,-4,12),(-21,-8,13),(-19,-15,13),(-15,-20.3,14)]
    for i in range(97):
        u=i/48-1
        row=[]
        for j,(z,y,width) in enumerate(levels):
            t=j/(len(levels)-1)
            rib=.47*sin(38*u)+.38*cos(21*u+t)+.17*sin(136*u-2*t)
            lobe=sin(6*u+2*t)+cos(12*u-3*t)
            row.append(V((width*u+.54*sin(u*4+t*4)*t,y+min(1,t*4)*(lobe+rand(-.24,.24)),z+(rib+1.1*lobe)*min(1,t*4))))
        if i:
            for j in range(1,len(row)):
                face([prev[j-1],row[j-1],row[j],prev[j]],ICE)
        prev=row
        if i%2==0:
            for j in [3,5,7,8]:
                q=row[j]
                lump(q,(rand(.66,1.8),rand(.83,3.2),rand(.68,1.67)),ICE,9,.05)
                if j>4:lump(q+Y*.83,(1.34,.42,1.17),SNOW)
        for j in [2,5,7]:
            a=row[j]+Z*.25
            rod(a,a-Y*rand(1.,8.)+Z*.5,rand(.06,.26),ICE,6,.012)
    for side in signs:
        for i in range(40):
            x=side*rand(12.7,42)
            z=rand(-34,-28)+.18*(abs(x)-12)
            h=rand(18,26)+2*sin(x*.32)
            r=rand(1.9,4.4)
            bottom=rand(-8,5)
            lump((x,bottom,z),(r,h-bottom,r),CLIFF,11,.29)
            for j in range(4):
                ledge=V((x+rand(-1,1),rand(1,h),z+r*.52))
                lump(ledge,(r,rand(1.3,3.1),2.2),CLIFF,9,.23)
                lump(ledge+Y*1.34,(r*.92,.47,2.05),SNOW)
            solid((x,9,z),(r*1.48,2*h-18,r*1.72))
        for i in range(26):
            z=rand(-22,-5)
            x=side*rand(11,16)
            lump((x,-12,z),(3.1,rand(6,13),3.7),CLIFF,11,.22)
            solid((x,-11,z),(5,16,5))
    for j in range(1,len(levels)):
        z,y,w=levels[j]
        old_z,old_y,_=levels[j-1]
        solid((0,(y+old_y)/2,(z+old_z)/2-1.3),(w*2,abs(y-old_y)+.6,z-old_z+3))
    for i in range(40):
        x=i-20
        def sag(a):return .012-1.7*max(0,1-(a/16)**2)
        y=sag(x)
        slope=sag(x+1)-y
        for j in [.25,.75]:
            box(x+j,y+j*slope-.08,rand(-.05,.05),.47,.16,rand(2.47,2.68),WOOD)
            if rand(0,1)<.72:lump((x+j,y+j*slope,rand(-.95,.95)),(.29,.032,rand(.28,.69)),SNOW,7)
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
def excavator():
    # Extruded side profiles keep the tracks and articulated boom readable.
    def profile(x,width,outline,t):
        rings=[[V((x+s*width/2,h,z)) for z,h in outline] for s in signs]
        skin(rings,t)
        for row in rings:face(row,t,[(0,0)]*len(row))
    def hub(x,h,z,w,r,t):
        rod((x-w/2,h,z),(x+w/2,h,z),r,t,12)
    for s in signs:
        x=-7+s*1.12
        profile(x,.68,[(7.71,.48),(7.89,.87),(8.23,1.03),(11.79,1.03),(12.17,.83),(12.3,.46),(12.04,.09),(11.72,0),(8.14,0)],RUBBER)
        solid((x,.5,10),(.7,1,4.5))
        for j in range(6):
            z=8.24+j*.7
            hub(x+s*.36,.49,z,.11,.34,IRON)
            hub(x+s*.43,.49,z,.07,.22,ENAMEL)
            hub(x+s*.47,.49,z,.05,.093,TIN)
        for j in range(17):box(x,1.04,8.16+j*.224,.73,.059,.11,IRON)
    rod((-7,.87,10),(-7,1.32,10),1.08,RUBBER,14)
    profile(-7,2.83,[(7.82,1.42),(8.18,1.13),(11.72,1.13),(11.99,1.52),(11.7,1.69),(7.9,1.69)],ENAMEL)
    solid((-7,1.41,10),(2.8,.64,4.1))
    profile(-7,2.72,[(7.85,1.53),(7.94,2.06),(8.28,2.28),(9.5,2.28),(9.73,1.55)],ENAMEL)
    solid((-7,1.98,8.77),(2.7,.62,1.74))
    for s in signs:
        box(-7+s*1.37,1.96,8.88,.036,.42,.91,RUBBER)
        for j in range(6):box(-7+s*1.4,1.8+j*.06,8.88,.046,.018,.87,TIN)
    path([(-7.94,2.24,8.52),(-7.94,2.96,8.52),(-7.94,3.08,8.31)],.071,IRON)
    # Access steps and recessed fuel cap on the service side.
    for s in signs:
        path([(-7+s*1.43,1.21,9.95),(-7+s*1.66,.84,9.95),(-7+s*1.66,.84,10.91),(-7+s*1.43,1.21,10.91)],.034,TIN)
        box(-7+s*1.61,.86,10.43,.22,.063,.93,PLATE)
        box(-7+s*1.425,1.45,9.11,.032,.14,1.33,RUBBER)
    rod((-7.44,2.27,8.7),(-7.44,2.36,8.7),.13,IRON,10)
    # Offset cab with raked windscreen, black rubber seals and roof overhang.
    frame=[(9.39,1.66),(9.51,3.32),(9.79,3.55),(11.19,3.55),(11.67,2.46),(11.67,1.66)]
    profile(-6.32,1.29,frame,160)
    solid((-6.32,2.55,10.54),(1.32,1.83,2.19))
    for s in signs:
        x=-6.32+s*.655
        path([(x,h,z) for z,h in frame],.055,ENAMEL)
        rod((x,1.75,10.12),(x,3.51,10.12),.039,RUBBER)
        box(x,2,10.52,.08,.63,2.23,ENAMEL)
        box(x+s*.05,2.11,10.38,.05,.046,.24,IRON)
        path([(x,2.24,11.5),(x+s*.18,2.26,11.5),(x+s*.18,2.96,11.28),(x,2.99,11.28)],.025,TIN)
        box(x,3.5,11.37,.22,.15,.17,IRON,front=LAMP)
    box(-6.32,3.58,10.43,1.51,.12,1.98,ENAMEL,top=SNOW)
    box(-6.32,2,11.68,1.32,.62,.075,ENAMEL)
    rod((-6.91,2.37,11.74),(-6.24,3.12,11.45),.019,RUBBER)
    # Parked stick, two hydraulic cylinders, knuckles and a toothed bucket.
    x=-7.76
    profile(x,.57,[(10,1.61),(10.57,1.59),(12.64,3.66),(14.21,3.98),(14.22,4.33),(12.43,4.29)],ENAMEL)
    profile(x,.41,[(13.86,4.47),(14.27,4.54),(15.14,1.11),(14.84,.85)],ENAMEL)
    for z,h in [(10.5,1.86),(12.55,3.96),(14.05,4.13),(14.92,1.03)]:
        hub(x,h,z,.73,.167,RUBBER)
        hub(x,h,z,.79,.095,TIN)
    hub(x,4.45,12.44,.82,.126,IRON)
    rod((x,4.16,12.47),(x,4.47,12.44),.11,ENAMEL)
    hub(x,1.07,15.23,.84,.12,IRON)
    for s in signs:
        a=x+s*.34
        for start,end in [((a,1.57,11.54),(a,3.95,12.58)),((a,4.5,12.42),(a,4.36,14.12)),((a,3.62,14.28),(a,1.07,15.23))]:
            rod(start,end,.048,TIN)
            rod(start,V(start).lerp(V(end),.61),.087,IRON)
        path([(a,1.75,10.26),(a,4.46,12.36),(a,4.5,13.4),(a,4.3,14.1)],.024,RUBBER)
    profile(x,1.42,[(13.69,.06),(14.93,.07),(15.37,.37),(15.37,.85),(14.89,1.23),(14.48,.51)],IRON)
    for j in range(5):box(x-.61+j*.3,.07,13.63,.13,.11,.41,TIN)
    solid((x,2.28,11.64),(1,2.46,1.98))
    solid((x,3.96,13.19),(.83,.8,1.93))
    solid((x,2.3,14.58),(.86,3.12,.93))
    solid((x,.56,14.48),(1.48,1.13,1.94))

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
                box(x,3.94,3.22,1.34,1.2,.05,160)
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
    # Windward service annex, struts, downpipes and inset window frames.
    box(7.52,3.54,4.1,7.8,3.66,2.51,WALL,True)
    box(7.52,5.49,4.1,8.14,.31,2.93,IRON,top=SNOW)
    for x in [4.82,6.53,8.24,9.95]:
        box(x,3.93,5.38,1.46,1.45,.14,IRON)
        box(x,3.93,5.47,1.31,1.25,.08,160)
        box(x,3.93,5.53,.08,1.31,.06,TIN)
        box(x,3.27,5.53,1.52,.09,.21,SNOW)
        for j in range(5):
            a=V((x+rand(-.81,.81),5.58,5.56))
            rod(a,a-Y*rand(.14,.93),.053,ICE,6,.009)
    for x in [-11,-7,-3,3,7,11]:
        z=5.68 if x>3 else 3.46
        path([(x,.04,z),(x,5.71,z),(x,5.71,z-.76)],.093,TIN)
        for y in [1.1,2.7,4.6]:rod((x,y,z),(x,y+.14,z),.122,IRON)
        for side in signs:
            rod((x,0,4),(x+side*1.69,1.89,4),.069,IRON)
    box(0,4.71,3.7,3.1,.17,1.68,IRON,top=SNOW)
    box(0,4.53,3.85,.67,.23,.23,EMBER)
    light(0,4.25,4.3,6,2.9)
    for s in signs:
        box(1.13*s,3.32,3.14,.16,2.68,.3,IRON)
        box(s*9,2.92,-1.5,1.4,1.83,.88,GREEN,True,LOCKER)
    excavator()
    box(0,.94,2.8,22.7,1.96,.35,IRON,True)
    for s in signs:
        drift(s*7.5,4.61,6.02,4.23,2.52)
        drift(s*4.3,4.7,2.84,3.86,1.75)
        drift(s*10.2,5.8,3.03,3.75,1.36)
        solid((s*7,1,4.42),(8.7,2,4.27))
    drift(-7.8,12.86,3.35,2.32,1.38)
    drift(-5.37,12.16,1.9,2.36,.72)
    finish()
for make in (lodge,lake,cathedral,rest,passage,plain,falls,station):make()
exec((src/'export.py').read_text())
