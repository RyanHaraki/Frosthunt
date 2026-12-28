"""Rebuild using Blender 5 in background mode with --python build.py.
Coordinates are in local Godot metres, +Z south. One editable UV mesh per site.
Collision proxies live alongside their source geometry, not in the draw mesh.
"""
import bpy, random, json, math
from math import sin, cos, tau, pi
from pathlib import Path
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree

src=Path(__file__).resolve().parent
out=src.parents[2]/'Frosthunt/models/blackwater'
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(419)
rand=rng.uniform
materials=[]
for key in ('surfaces','details','records'):
    m=bpy.data.materials.new(key)
    m.use_nodes=True
    tex=m.node_tree.nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(out/(key+'.png')))
    tex.image.pack()
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=1
    m.node_tree.links.new(tex.outputs[0],bs.inputs[0])
    materials.append(m)

# Material numbers are the row-major cells of the two texture sheets.
WALL,IRON,GREEN,GOLD,WOOD,RUST,TIN,PLATE,BARK,MOSS,ROCK,CLAY,BONE,TARP,DUFF,MUD=range(16)
LAB,PUMP,POST,STRIPE,CRT,DIAL,RADIO,MAP,CASE,LOCKER,DRAWER,LOGO,GLASS,LAMP,TAG,CHART=range(16,32)
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
signs=(-1,1)
data={}
def start(name,title,x,y,z):
    global info,verts,faces,uvs,slots,key
    key=name
    info=data[name]=dict(title=title,origin=[x,y,z],boxes=[],decks=[],lights=[])
    verts,faces,uvs,slots=[],[],[],[]
    tints.clear()

tints={}

def solid(p,size):
    info['boxes'].append([round(v,4) for v in (*p,*size)])
def light(x,y,z,r,energy=1.5):
    info['lights'].append([x,y,z,r,energy])
def floor(x,y,z,w,d,upper=False,slope=0):
    info['decks'].append([x-w/2,z-d/2,w,d,y,slope,upper])
def face(points,t,coords=None):
    coords=coords or [(0,1),(1,1),(1,0),(0,0)]
    faces.append(tuple(range(len(verts),len(verts)+len(points))))
    slots.append(t//16)
    for (x,y,z),(u,v) in zip(points,coords,strict=True):
        verts.append((x,-z,y))
        uvs.append(((t%4+.042+.916*u)/4,1-((t%16)//4+.042+.916*v)/4))
def panel(p,u,v,t):
    p,u,v=V(p),V(u)*.5,V(v)*.5
    face([p-u-v,p+u-v,p+u+v,p-u+v],t)
def box(x,y,z,w,h,d,t=IRON,hit=False,front=None,angle=0,top=None):
    a=X*cos(angle)-Z*sin(angle)
    b=X*sin(angle)+Z*cos(angle)
    p=V((x,y,z))
    if hit:solid(p,(w,h,d))
    for s in signs:
        panel(p+b*d*.5*s,a*w*s,Y*h,front if s==1 and front is not None else t)
        panel(p+a*w*.5*s,-b*d*s,Y*h,t)
        panel(p+Y*h*.5*s,a*w,-b*d*s,top if s==1 and top is not None else t)
def rod(a,b,r,t=IRON,n=7,end=None,caps=True):
    a,b=V(a),V(b)
    axis=(b-a).normalized()
    u=axis.cross(Z if abs(axis.z)<.9 else Y).normalized()
    v=axis.cross(u)
    ring=[u*cos(i*tau/n)+v*sin(i*tau/n) for i in range(n)]
    lo=[a+p*r for p in ring]
    hi=[b+p*(r if end is None else end) for p in ring]
    for i in range(n):
        j=(i+1)%n
        face([lo[i],lo[j],hi[j],hi[i]],t,[(i/n,1),((i+1)/n,1),((i+1)/n,0),(i/n,0)])
    if caps:
        uv=[(.5+.49*cos(i*tau/n),.5+.49*sin(i*tau/n)) for i in range(n)]
        face(lo[::-1],t,uv[::-1])
        face(hi,t,uv)
def path(pts,r,t=IRON,n=6):
    for a,b in zip(pts,pts[1:]):rod(a,b,r,t,n)
def skin(rings,t,wrap=1):
    for j,(low,high) in enumerate(zip(rings,rings[1:])):
        for i in range(len(low)):
            k=(i+1)%len(low)
            u=(i%wrap)/wrap
            a=j/(len(rings)-1)
            b=(j+1)/(len(rings)-1)
            face([low[i],low[k],high[k],high[i]],t,[(u,1-a),(u+1/wrap,1-a),(u+1/wrap,1-b),(u,1-b)])
def lump(p,size,t,n=8,rough=.1,hit=True):
    rings=[]
    for y,r in [(-.97,.08),(-.52,.88),(.19,1),(.76,.67),(.99,.035)]:
        ring=[]
        for i in range(n):
            a=tau*i/n
            b=r*rand(1-rough,1+rough)
            ring.append(V(p)+V((cos(a)*size[0]*b,y*size[1],-sin(a)*size[2]*b)))
        rings.append(ring)
    skin(rings,t,2)
    if hit and key in ("Hollow","Grove") and t in (ROCK,MOSS) and p[1]<2 and size[1]>.27:
        solid(p,(1.57*size[0],1.84*size[1],1.57*size[2]))
def rail(a,b,n=4,t=GOLD,hit=False):
    a,b=V(a),V(b)
    for i in range(n+1):
        p=a.lerp(b,i/n)
        rod(p,p+Y,.057,t,5)
    for y in [.46,1]:rod(a+Y*y,b+Y*y,.046,t,6)
    if hit:solid((a+b)*.5+Y*.5,tuple(abs(v)+d for v,d in zip(b-a,(.09,1,.09))))
def crate(x,y,z,s=1,angle=None):
    a=.32*sin(x*3.7+z*2.1) if angle is None else angle
    box(x,y+.34*s,z,1.08*s,.68*s,.72*s,GREEN,False,CASE,a)
    solid((x,y+.38*s,z),((1.08*abs(cos(a))+.72*abs(sin(a)))*s,.76*s,(.72*abs(cos(a))+1.08*abs(sin(a)))*s))
    box(x,y+.7*s,z,1.13*s,.07*s,.78*s,IRON,angle=a)
    for i in signs:box(x+i*.42*s*cos(a),y+.75*s,z-i*.42*s*sin(a),.058*s,.04*s,.77*s,TIN,angle=a)
    return y+.77*s

def desk(x,y,z,w=3,kit="samples"):
    box(x,y+.91,z,w,.12,.85,PLATE)
    solid((x,y+.45,z),(w,.9,.8))
    for side in signs:box(x+side*(w*.5-.42),y+.425,z,.81,.85,.75,GREEN,False,DRAWER)
    surface=y+.97
    if kit=="computer":
        terminal(x+.45,surface,z-.1,0)
        box(x+.45,surface+.03,z+.31,.69,.06,.21,IRON,top=RADIO)
    elif kit=="dispatch":
        panel((x-.4,surface+.004,z),X*1.21+Z*.09,X*.05-Z*.72,MAP)
        if key=="Station":
            for i in range(2):rod((x+.54+i*.16,surface+.068,z-.29),(x+.61+i*.16,surface+.068,z+.29),.07,WALL)
    elif kit=="pump":
        for i in range(2):box(x-.45+i*.74,surface+.29,z-.11,.73,.58,.48,GREEN,front=DIAL)
        rod((x+1,surface+.09,z),(x+1.58,surface+.09,z),.09,RUST)
    elif kit=="logs":
        for i in range(3):box(x-.42,surface+.034+i*.068,z,.61,.068,.44,TARP,angle=i*.12,top=TARP)
        box(x+.65,surface+.19,z,.62,.38,.39,GREEN,front=RADIO)
    elif kit=="cores":
        for i in range(4):rod((x-.93,surface+.078,z-.27+i*.18),(x+.14,surface+.078,z-.27+i*.18),.08,ROCK,8)
    else:
        box(x+.46,surface+.056,z,.89,.112,.62,TIN)
        for i in range(3):
            base=(x+.19+i*.27,surface+.112,z)
            rod(base,V(base)+Y*(.24+i*.07),.105,TIN,8)
            rod(V(base)+Y*(.24+i*.07),V(base)+Y*(.28+i*.07),.11,IRON,8)

def legs(x,y,z,w,d,height):
    for i in signs:
        for j in signs:
            box(x+i*w/2,y+height/2,z+j*d/2,.065,height,.065,IRON)
def tent(x,y,z):
    for i in signs:
        for j in signs:
            rod((x+2*i,y,z+j*1.45),(x+i*1.95,y+2.24,z+j*1.45),.047,IRON)
        panel((x+i,y+2.56,z),X*2.2-Y*.81*i,-Z*3.37,LOGO if i==1 else TARP)
    panel((x,y+1.52,z-1.5),X*4,Y*1.6,LOGO)
    rod((x-1.2,y+2.3,z+1.4),(x-1.2,y+2,z+1.4),.027,IRON)
    box(x-1.2,y+1.91,z+1.4,.26,.39,.26,LAMP)
    light(x-1.2,y+1.75,z+1.65,4)
    desk(x-.26,y,z-.74,kit={"Hollow":"cores","Bones":"logs"}.get(key,"samples"))
    crate(x+1.33,y,z+.42,.84)
def track(x,y,z,s):
    # Pressed soil, with rounded toe pads narrowing to three claw marks.
    outline=[(-.11,-.17),(-.15,-.08),(-.17,-.015),(-.25,.036),
             (-.28,.085),(-.365,.155),(-.38,.205),(-.445,.31),
             (-.335,.251),(-.284,.236),(-.214,.164),(-.165,.156),
             (-.092,.098),(-.064,.142),(-.079,.244),(-.062,.288),
             (-.071,.359),(-.038,.433),(.008,.573),(.045,.427),
             (.069,.376),(.062,.286),(.081,.235),(.069,.137),
             (.103,.088),(.183,.147),(.239,.152),(.327,.208),
             (.37,.215),(.475,.262),(.405,.165),(.369,.114),
             (.277,.068),(.24,.018),(.152,-.039),(.119,-.147),
             (.068,-.213),(-.024,-.228)]
    yaw=.19*sin(z*5)
    seed=x*17+z*31
    # Expand along the outward edge bisector so the rim follows the
    # hollows between toes. Keep the impression above the terrain plane.
    def ring(width,height):
        result=[]
        for i,(u,v) in enumerate(outline):
            a,b=outline[i-1]
            c,d=outline[(i+1)%len(outline)]
            n=V((b-d,c-a)).normalized()
            offset=width*(1+.19*sin(i*43+seed))
            u+=offset*n.x
            v+=offset*n.y
            result.append((x+s*(u*cos(yaw)-v*sin(yaw)),y+height*s,z+s*(u*sin(yaw)+v*cos(yaw))))
        return result
    def soil(poly,tone):
        tints[len(faces)]=(tone,tone*.78,tone*.48)
        face(poly,MUD,[(.5+.62*(a-x)/s+.1*sin(seed),.46+.62*(b-z)/s+.08*cos(seed)) for a,_,b in poly])
    bed=ring(0,0)
    rim=ring(.026,.022)
    edge=ring(.049,0)
    soil(bed,.82)
    for i in range(len(bed)):
        shade=.68+.36*sin(i*1.3+seed)
        soil([bed[i-1],bed[i],rim[i],rim[i-1]],shade)
        soil([rim[i-1],rim[i],edge[i],edge[i-1]],1.22-.32*shade)
def egg(p,r,h,broken=False):
    # Taper toward the crown and keep a continuous mottled UV unwrap.
    rings=[]
    for y,w in [(-1,.04),(-.84,.66),(-.42,.96),(-.12,1),(.31,.94),(.64,.73),(.87,.46),(1,.04)]:
        if broken and y>.31:break
        rings.append([V(p)+V((cos(i*tau/10)*r*w,h*(y+(.29*sin(i*4.4) if broken and y==.31 else 0)),-sin(i*tau/10)*r*w)) for i in range(10)])
    skin(rings,BONE,10)
    if broken:
        for i in range(10):
            face([rings[-1][i-1],rings[-1][i],V(p)-Y*h*.66],TARP,[(0,0),(1,0),(.5,1)])
    else:
        face(rings[-1],BONE,[(.48+.02*cos(i*tau/10),.5+.02*sin(i*tau/10)) for i in range(10)])

exec((src/"scenes.py").read_text())
def finish():
    state=rng.getstate()
    dress()
    rng.setstate(state)
    mesh=bpy.data.meshes.new(key)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    for m in materials:mesh.materials.append(m)
    mesh.polygons.foreach_set('material_index',slots)
    uv=mesh.uv_layers.new()
    uv.data.foreach_set('uv',[v for pair in uvs for v in pair])
    # Bake soft contact shading once, independent of real-time shadow range.
    tree=BVHTree.FromPolygons(verts,faces)
    ao=mesh.color_attributes.new(name='AO',type='BYTE_COLOR',domain='CORNER')
    dirs=[V((cos(i*2.4),sin(i*2.4),.24+(i%5)*.3)).normalized() for i in range(10)]
    colors=[]
    for poly in mesh.polygons:
        n=poly.normal
        rot=n.to_track_quat('Z','Y')
        rays=[rot@v for v in dirs]
        for k in poly.vertices:
            p=V(verts[k]).lerp(poly.center,.046)+n*.025
            shade=sum(max(0,1-(tree.ray_cast(p,d,2.2)[3] or 3)/2.2) for d in rays)
            c=max(.27,1-.066*shade)
            # Darken the wet recess below the spill shelf (Blender Z is up).
            if key=="Hollow" and slots[poly.index]==0:
                wet=max(0,min(1,(11-abs(p.x+4))/4,(8.7-p.z)/2,(p.y+.4)/3))
                c*=1-.79*wet
            r,g,b=tints.get(poly.index,(1,1,1))
            colors.extend([c*r,c*g,c*b,1])
    ao.data.foreach_set('color',colors)
    mesh.color_attributes.active_color=ao
    obj=bpy.data.objects.new(key,mesh)
    bpy.context.collection.objects.link(obj)
    obj.location=(len(data)%4*110,len(data)//4*110,0)
    print(key,'triangles',sum(len(f)-2 for f in faces),'solids',len(info['boxes']))

def stairs(x,z,w,h,d):
    steps=math.ceil(h/.17)
    for i in range(steps):
        box(x,h*(1-(i+.5)/steps)-.072,z+(i+.5)*d/steps,w,.145,d/steps+.01,IRON,top=PLATE)
    floor(x,h,z+d/2,w,d,True,-h/d)
    for s in signs:
        a=V((x+w*.5*s,h,z))
        b=a+V((0,-h,d))
        rod(a,b,.12,IRON)
        rail(a,b,6,hit=True)
def dish(x,y,z):
    p=V((x,y,z))
    rod(p,p+Y*2,.44,IRON)
    p+=Y*2
    n=V((.39,.66,.65)).normalized()
    u=n.cross(Y).normalized()
    v=n.cross(u)
    rings=[[p+n*(r*r*.18)+(u*cos(i*tau/14)+v*sin(i*tau/14))*r for i in range(14)] for r in [.04,1.32,2.35]]
    skin(rings,TIN,2)
    for i,q in enumerate(rings[-1]):
        rod(q,rings[-1][i-1],.065,IRON)
        if i%4==0:rod(q,p+n*2.19,.04,IRON)
    rod(p+n*2.03,p+n*2.46,.22,GOLD)
def strip(x,y,z):
    box(x,y,z,2.15,.14,.48,IRON)
    panel((x,y-.075,z),X*2,Z*.44,LAMP)
    light(x,y-.19,z,4.8,2.1)

start('Station','Research Station 01',-570,60,-55)
for y in (0,3.42):
    for s in signs:
        for j in range(5):
            box(10*s,y+1.64,-2+j*2,.29,3.28,2,WALL,True)
        box(s*10.16,y+1.45,2,.04,.27,10,GOLD)
    for k in range(10):
        x=-9+2*k
        if y or x not in (-3,-1,1):box(x,y+1.68,-3,2,3.36,.25,TIN,True)
        if (not y and x in (-1,1)) or (y and x==1):continue
        box(x,y+.59,7,2,1.18,.31,WALL,True)
        box(x,y+2.95,7,2,.81,.31,WALL,True)
        box(x,y+1.85,7,.11,1.4,.23,IRON,True)
        box(x,y+.91,7.162,2,.24,.028,GOLD)
        if k%2==0:box(x-.94,y+1.66,7.19,.13,3.32,.16,IRON,True)
        if y==0 and x<0:
            for j in range(5):box(x,1.29+j*.27,7,2,.09,.29,GREEN)
    for j in range(5):
        box(-8+4*j,y+3.26,2,.16,.22,10,IRON)
    for x in [-6,4]:strip(x,y+3.,1)
    desk(5,y,-2.32,4,"logs" if y else "samples")
    for j in range(4):box(-9.26+j*1.13,y+1.11,-2.27,1.09,2.22,.87,GREEN,True,LOCKER)
for j in range(6):box(-10+j*4,6.84,2,4,.28,13,IRON,True,top=TIN)
box(6,7.64,2,6,1.52,6,WALL,True)
dish(6,8.4,2)
for x in [-8,-7.45]:rod((x,6.8,0),(x,11 if x==-8 else 9,0),.07,IRON)
for k in range(5):
    box(-8+k*4,3.33,2,4,.18,10.6,IRON,True,top=PLATE)
floor(0,3.42,2,20,10.6,True)
box(4.7,3.33,8.5,12.6,.18,2.5,IRON,True,top=PLATE)
floor(4.7,3.42,8.5,12.6,2.5,True)
stairs(8,9.74,2.6,3.42,6.8)
rail((-1.6,3.42,9.7),(6.6,3.42,9.7),6,hit=True)
rail((-1.6,3.42,7.27),(-1.6,3.42,9.7),2,hit=True)
for x in [-1.46,6.37,10.6]:box(x,1.6,9.52,.26,3.2,.26,IRON,True)
for x in [-1.83,1.83]:box(x,1.55,7.26,.31,3.1,.32,IRON,True,STRIPE)
box(0,3,7,3.7,.42,.46,IRON)
# Specimen room
desk(-5,0,1,4,"computer")
box(-5.72,1.002,1.06,.58,.064,.37,TIN,angle=-.13)
egg((-5.72,1.136,1.06),.115,.11,True)
box(-2.8,.47,3.79,2.2,.94,.91,TIN,True,DRAWER)
box(-2.8,1,3.79,3.62,.15,1.42,PLATE)
for x in [-4,-1.6]:
    box(x,1.1,3.79,.17,.05,1.45,TARP)
    for s in signs:box(x,1.16,3.79+s*.59,.29,.13,.14,IRON)
path([(-4.35,1,3.4),(-4.35,1.87,3.4),(-3.78,2.62,3.4),(-2.88,2.18,3.4)],.083,WALL)
box(-2.88,2.13,3.56,.76,.2,.57,IRON,False,LAMP,top=PLATE)
panel((-2.88,2.02,3.56),X*.71,Z*.52,LAMP)
light(-2.88,1.88,3.6,2.6)
egg((-2.79,1.36,3.79),.39,.31,True)
# Side bench under a bank of diagnostic instruments.
for j in range(5):
    z=-.5+j*1.31
    box(-9.21,.48,z,.99,.94,1.3,GREEN,True)
    panel((-8.704,.47,z),-Z*1.24,Y*.85,DRAWER)
    box(-9.18,1.02,z,1.28,.13,1.32,PLATE)
    if j in (0,4):
        box(-9.29,1.535,z,1.12,.9,.69,GREEN,front=DIAL if j==0 else RADIO,angle=pi/2)
    elif j==2:
        panel((-9.845,2.12,z),-Z*1.27,Y*1.51,CHART)
        box(-9.13,1.16,z,.72,.15,.96,TARP,top=CASE)
for j in range(6):
    track(-1.16+.22*cos(j*3),.015,2.96-.82*j,.38)
for x in [-2.68,.72]:
    box(x,1.3,-2.82,.11,2.6,.11,IRON,True)
# Sliding partition parked against the rear wall, clear of the ramp.
box(-2.1,2.78,-2.68,6.55,.14,.22,IRON)
box(-4.21,1.37,-2.68,2.74,2.68,.13,GREEN,True)
box(-3.05,1.23,-2.55,.08,.46,.14,GOLD)
light(-7.6,2.2,3,4,2.6)
top=crate(8.66,0,3,1.15,.08)
crate(8.69,top,3,.98,.01)
crate(7.27,0,3.28,1.04,-.26)
crate(8.13,0,4.26,.76,1.26)
top=crate(-6,3.42,4,1.08)
crate(-6,top,4,.9,.13)
crate(5,3.42,4,.93,1.43)
desk(-3,3.42,2,kit="dispatch")
# Downhill access through rear doorway.
for s in signs:box(-1+2*s,-.6,-7.8,.26,6.4,9.4,WALL,True)
box(-1,2.72,-7.8,4.35,.22,9.7,IRON,True)
for z in [-6,-10]:
    box(-1,2.56,z,1.13,.15,.32,LAMP)
    light(-1,2.26,z,4,2.6)
box(-1,-.17,-17,21,.34,11,IRON,True,top=WALL)
floor(-1,0,-17,21,11,True)
for s in signs:
    box(-1+s*7.5,-2,-17,.3,3.8,9,WALL,True)
    box(-1+s*4.65,-2,-12.5,5.7,3.8,.28,TIN,True)
box(-1,-2,-21.5,15,3.8,.24,TIN,True)
for x in [-6,-4,3,5]:
    rod((x,-3.9,-19),(x,-.6,-19),.79,GREEN,10)
    for y in [-3.68,-.83]:rod((x,y-.21,-19),(x,y+.21,-19),.82,IRON,10)
    solid((x,-2.22,-19),(1.5,3.35,1.5))
desk(-1,-3.9,-20.7)
strip(-1,-.52,-16)
for x in [-7,-5,4]:crate(x,-3.9,-15)
finish()

start('Post','Observation Post 3',42,24,80)
for s in signs:
    for t in signs:
        box(3*s,3,3*t,.32,6,.32,IRON,True)
        box(3*s,.4,3*t,.82,.8,.82,WALL,True)
        rod((3*s,.3,3*t),(-3*s,5.8,3*t),.11,RUST)
        rod((3*s,.3,3*t),(3*s,5.8,-3*t),.11,IRON)
        rod((3.27*s,6,3.27*t),(3.69*s,9,3.69*t),.123,IRON)
    box(3.3*s,6.48,0,.32,.96,6.6,TIN,True)
    box(s*2.36,6.48,3.35,1.87,.96,.23,TIN,True)
    if s==1:box(0,6.48,-3.3,6.6,.96,.26,TIN,True)
    for j in [-1.15,1.15]:
        rod((3.31*s,6.9,j),(3.7*s,9,j),.058,IRON)
        rod((j,6.9,-3.32),(j,9,-3.7),.058,IRON)
box(0,5.88,0,7,.24,7,IRON,True,top=WOOD)
floor(0,6,0,7,7,True)
stairs(0,3.49,2.7,6,12)
box(0,9,0,8.55,.25,8.55,IRON,True)
box(0,9.14,0,8.67,.14,8.67,GOLD)
for z in [-2,0,2]:box(0,8.83,z,7.82,.17,.16,TIN)
box(-2.71,7.85,-3.51,.9,1.77,.19,GREEN,False,LOCKER)
for s in signs:
    box(3.48*s,6.98,0,.16,.12,7,GOLD)
    box(3.48*s,6.54,0,.16,.21,7,GOLD)
box(0,8.7,3.63,7.52,.56,.24,IRON)
rod((2,9,0),(2,14,0),.062,IRON)
for j in range(5):rod((2-j*.49,13-j*.08,0),(2-(j+1)*.49,13-(j+1)*.08,0),.34-j*.05,RUST if j%2==0 else WALL,8,.29-j*.05)
desk(1.22,6,-2.61,3.6,"dispatch")
p=V((-1.76,7.27,-1.37))
for i in range(3):rod(p,p+V((.68*cos(i*2.094),-1.27,.68*sin(i*2.094))),.052,IRON)
rod(p+Z*.56,p-Z*.75+Y*.22,.18,GREEN,8,.26)
for j in [-.73,-.5,.47]:rod(p+Z*j+Y*.12,p+Z*(j+.09)+Y*.12,.24,IRON,9)
solid((-1.76,6.7,-1.37),(.8,1.4,1))
legs(2,6,.37,.54,.55,.295)
box(2,6.39,.37,.74,.19,.75,TARP,True)
box(2.33,6.62,.37,.15,.77,.72,GREEN)
crate(-2.41,6,2.35)
light(0,7.96,0,6,2.6)
finish()

start('Pump','Pumping Station',-20,20.65,510)
# Cutout over the pump sump. Concrete banks meet the deck on both ends.
for x,z,w,d in [(0,4,16,2.4),(0,-5.4,16,3.2),(-5,-.5,6,6.6),(5.6,-.5,4.8,6.6)]:
    box(x,-.11,z,w,.22,d,IRON,top=PLATE)
    floor(x,0,z,w,d)
for s in signs:
    box(7.6*s,2.54,-1,.25,5.08,11,TIN,True)
    box(7.44*s,1.42,-1,.1,.32,11,GOLD)
    for z in [-6.4,4.4]:
        box(4.86*s,2,z,5.7,4,.26,TIN,True)
        box(2*s,1.98,z,.41,4,.37,IRON,True)
        if z>0:panel((2*s,1.1,z+.19),X*.38,Y*.59,STRIPE)
        box(7.46*s,2.53,z,.31,5.06,.36,IRON,True)
    panel((s*4,6.14,-1),X*8.5-Y*2.4*s,-Z*12.4,IRON)
    for z in [-6,-2,1.7,4.57]:
        rod((0,7.19,z),(s*8,4.87,z),.155,IRON,5)
        rod((0,5,z),(s*4,6,z),.094,IRON,5)
        if s==1:box(0,4.99,z,15.2,.18,.17,IRON)
for z in [-6.4,4.4]:
    box(0,4.55,z,15,.99,.28,TIN,True)
    face([(-7.7,5,z),(7.7,5,z),(0,7.32,z)],TIN,[(0,1),(1,1),(.5,0)])
for x in [-3,3]:strip(x,4.6,-1.5)
for x in [-2.,3.2]:
    rail((x,0,-3.8),(x,0,-.75),3,hit=True)
    rail((x,0,.75),(x,0,2.8),2,hit=True)
# A narrow grating crosses the sump and meets the central survey pin.
for j in range(13):box(-1.8+.4*j,-.08,0,.371,.16,1.52,IRON,top=PLATE)
floor(.6,0,0,5.21,1.52)
for z in [-.76,.76]:rail((-2,0,z),(3.2,0,z),5,hit=True)
for z in [-3.8,2.8]:rail((-2,0,z),(3.2,0,z),4,hit=True)
for x in [-14,-11,-8.6]:
    rod((x,-1,1),(x,5,1),1.16,GREEN,10)
    rod((x,5,1),(x,5.66,1),1.16,GREEN,10,.55)
    path([(x,5.6,1),(x,6,1),(x,6.4,.5),(x,6.4,-3),(x,6,-3.4),(x,1,-3.4)],.22,IRON)
    for y in [1,3.3,4.85]:rod((x,y,1),(x,y+.2,1),1.185,RUST,10)
    solid((x,2.6,1),(2.31,5.2,2.31))
box(-11,-.11,0,7,.22,8,IRON,top=WOOD)
floor(-11,0,0,7,8)
rail((-14.5,0,4),(-8,0,4),6)
for x in [-5.22,6]:
    rod((x,1.25,-2.8),(x,1.25,.3),1.06,GREEN,12)
    solid((x,1,-1.2),(2.1,2.3,3.3))
    for z in [-2.27,-.43,.31]:rod((x,1.25,z),(x,1.25,z+.16),1.14,IRON,12)
    for i in range(10):
        a=tau*i/10
        rod((x+cos(a),1.25+sin(a),.46),(x+cos(a),1.25+sin(a),.59),.089,TIN,6)
    rod((x,1.25,.4),(x,1.25,.88),.13,IRON)
    for j in range(12):
        a=tau*j/12
        b=a+tau/12
        p=V((x,1.25,.88))
        q=p+V((.66*cos(a),.66*sin(a),0))
        rod(q,p+V((.66*cos(b),.66*sin(b),0)),.072,RUST)
        if j%3==0:rod(p,q,.049,RUST)
    for i in [-1,0,1]:box(x+i*.52,2.64,-.44,.52,.55,.33,IRON,False,DIAL)
for z in [-4,-1.45]:
    path([(6,2,z),(9,2,z),(10,1.67,z),(10.7,.88,z),(10.8,-1,z)],.85,GREEN,10)
    rod((8,2,z),(8.28,2,z),.92,RUST,10)
    solid((9.4,1,z),(3.8,3,1.76))
desk(-4.35,0,-5.76,4,"pump")
for x in [3,4.15,5.3]:box(x,1.15,-5.72,1.1,2.3,.98,GREEN,True,LOCKER)
# South approach and east boardwalk.
for j in range(19):
    box(0,-.07,7.69+j*.4,3,.14,.391,WOOD)
floor(0,0,10.15,3,10.1)
# Bevel the ends to the banks. The player follows the same slopes.
def apron(x,z,axis,width,drop):
    a=V((x,0,z))
    b=a+axis-Y*drop
    side=axis.cross(Y)*width*.5
    face([a-side,a+side,b+side,b-side],WOOD)
    for sign in signs:rod(a+side*sign-Y*.06,b+side*sign-Y*.06,.072,WOOD,5)
apron(0,15.2,Z,3,.14)
floor(0,0,15.7,3,1,False,-.14)
apron(-9.25,6,-X,3,.14)
info['decks'].append([-10.25,4.5,1,3,-.14,0,False,.14])
apron(0,4.5,-Z,3,.14)
floor(0,-.14,4,3,1,False,.14)
box(0,-.115,6,18.5,.19,3.,IRON,top=WOOD)
floor(0,0,6,18.5,3)
for j in range(110):
    x=9.465+j*.43
    box(x,-.06,6,.415,.12,3,WOOD)
    if j%8==0:
        for s in signs:box(x,-.3,6+s*1.35,.15,2.6,.15,IRON)
floor(32.9,0,6,47.3,3)
for j in range(22):box(56.84+j*.58,-.06-j*.009,6,.57,.12,3,WOOD)
info['decks'].append([56.55,4.5,12.76,3,0,0,False,-.0155])
info['decks'].append([69.31,4.5,1,3,-.198,0,False,-.142])
panel((69.81,-.269,6),X-Y*.142,-Z*3,WOOD)
for j in range(4):
    for s in signs:box(s*1.42,-.32,6+j*2.7,.23,2.5,.23,IRON)
finish()

start('Wreck','The Wreck',-632,28,498)
# Hollow cargo fuselage, sectioned to leave a through doorway.
def section(x,w,h,y):
    return [V((x,y+v*h,u*w)) for u,v in [(-.69,-1),(.69,-1),(1,-.65),(1,.55),(.65,1),(-.65,1),(-1,.55),(-1,-.65)]]
sections=[section(*r) for r in [(-5,.67,.75,1.53),(-3,1.7,1.69,1.68),(-1.85,1.7,1.69,1.68),(1.55,1.7,1.69,1.68),(2.68,1.64,1.62,1.64),(4.13,1.32,1.08,1.14),(4.86,.79,.52,.79)]]
for j,(a,b) in enumerate(zip(sections,sections[1:])):
    for i in range(8):
        k=(i+1)%8
        if j==2 and i in [1,2,6,7]:continue
        t=GLASS if j>=4 and i in [2,3,4,5,6] else GREEN
        if j==3 and i==2:t=LOGO
        face([a[i],b[i],b[k],a[k]],t)
    for i in range(1,7):
        rod(a[i],a[i+1],.065,IRON,5)
for ring in [sections[0],sections[-1]]:face(ring,GREEN,[(i/8,i%3/2) for i in range(8)])
solid((-3.49,1.65,0),(2.91,3.25,3.16))
solid((3.32,1.21,0),(2.95,2.42,2.9))
# Rescue stripe, transparent-looking painted windshield and bent side runner.
for s in signs:
    box(-2.46,1.59,s*1.704,1.,1.86,.025,WALL)
    box(-2.46,1.6,s*1.731,.64,.18,.023,RUST)
    box(-2.46,1.6,s*1.754,.18,.65,.023,RUST)
    box(-3.02,1.59,s*1.65,.16,1.82,.16,GOLD)
    rod((1.58,1.13,1.7*s),(2.7,1.13,1.66*s),.092,IRON)
    rod((2.7,1.13,1.66*s),(4.15,.81,1.31*s),.085,IRON)
    rod((2.7,2.48,1.64*s),(4.15,1.74,1.31*s),.084,IRON)
    rod((3.43,.83,1.49*s),(3.43,2.13,1.49*s),.063,IRON)
for x in [-1.94,1.6]:
    for s in signs:box(x,1.38,s*1.67,.16,2.58,.14,IRON,True)
for x in [-1.32,-.61]:
    legs(x,.0245,-.81,.47,.41,.4705)
    box(x,.56,-.81,.63,.13,.59,TARP,True)
    box(x,1.02,-1.13,.63,.87,.13,TARP)
    for s in signs:box(x+s*.23,1.13,-1.04,.06,1.12,.06,IRON)
box(-.2,.013,0,3.7,.023,2.61,PLATE)
box(2.86,.745,0,.41,1.49,2.4,IRON)
panel((2.64,1.17,0),Z*1.8,Y*.62,RADIO)
for s in signs:box(2,.49,s*.67,.69,.93,.7,IRON)
light(0,2.53,.33,4,2.5)
# Animal crate cut open on the near side.
box(1.11,.1245,-.46,1.24,.2,1.32,WOOD,True)
box(1.11,1.24,-.46,1.24,.16,1.32,TIN)
for j in range(6):
    for x in [.52,1.7]:box(x,.68,.14-j*.24,.054,1.17,.054,IRON)
for j in range(7):box(.54+j*.19,.69,-1.05,.044,1.14,.044,IRON)
panel((1.1,1.19,.218),X*.61,Y*.24,TAG)
solid((1.1,.7,-.45),(1.11,1.32,1.22))
for j in range(6):rod((1.69-j*.15,.1,.15+j*.18),(1.83-j*.15,1.1,.15+j*.18),.029,TIN)
for y in [.11,1.1]:rod((1.72,y,.14),(.89,y,1.1),.065,TIN)
rod((-1.49,.0245,.72),(-1.49,1.27,.72),.17,RUST)
box(-.3,3.52,0,3.6,.79,1.57,GREEN)
for s in signs:
    rod((-2,3.58,s*.78),(1.24,3.58,s*.78),.49,IRON,9)
    rod((-3.7,.14,s*1.38),(3,.14,s*1.38),.094,IRON)
rod((0,3.7,0),(.5,4.54,0),.26,IRON)
for i in range(4):
    a=i*pi/2+.33
    axis=X*cos(a)+Z*sin(a)
    startp=V((.5,4.54,0))
    end=startp+axis*4.1-Y*.46
    q=axis.cross(Y)*.25
    face([startp-q,startp+q,end+q,end-q],IRON)
    tip=end+axis*2.6-Y*(2.88 if i==0 else .23)
    face([end-q,end+q,tip+q,tip-q],GREEN)
    face([tip-q,tip+q,tip+q-axis*.34,tip-q-axis*.34],GOLD)
rod((-13,.55,-2.76),(-7,1.1,-1),.32,GREEN,8,.96)
rod((-13,.52,-2.76),(-14,3.68,-2.8),.59,GREEN,6,.26)
box(-13.7,2.97,-2.8,.95,.31,.85,GOLD)
solid((-10,.58,-1.9),(6,1.1,1.35))
for i in range(10):track(.16*(-1)**i+sin(i*.89)*.14,.009,2.5+i*.87,.53)
for i in range(16):box(rand(-9,-4),.085,rand(-3,4),rand(.3,1.53),.17,.32,IRON,angle=i)
finish()

start('Grove','The Ancients',-464,78,-508)
# Flared trunks with buttress roots. Keep the central tunnel clear.
for i,(x,z) in enumerate([(-10,6),(11,6),(-8,-8),(9,-11),(17,-1),(-18,-4),(-16,15),(16,16),(-16,-17),(9,-19)]):
    p=V((x,0,z))
    r=rand(2,3.2)
    rings=[]
    for y,w in [(-1,1.56),(2,1.15),(7,.9),(14,.75),(23,.55),(31,.32)]:
        rings.append([p+Y*y+V((cos(j*tau/12)*r*w*rand(.9,1.12)+sin(i)*y*.07,0,-sin(j*tau/12)*r*w)) for j in range(12)])
    skin(rings,BARK,2)
    solid(p+Y*10,(r*1.87,22,r*1.87))
    for scale in [(2.54,1.51),(1.51,2.54)]:
        solid(p+Y,(r*scale[0],4,r*scale[1]))
    for j in range(7):
        a=j*tau/7+i
        v=V((cos(a),0,sin(a)))
        base=p+v*r*.72
        tip=p+v*(r+rand(2.6,4.5))-Y*.41
        rod(base+Y*rand(3.4,6),tip,.95,BARK,6,.4)
        rod(base+Y*1.5,tip,.91,MOSS,6,.27)
        rod(p+Y*18,p+v*7+Y*23,.92,BARK,7,.3)
        for k in range(5):
            anchor=base.lerp(tip,.21+k*.18)
            solid(anchor+Y*.66,(1.15,2.25-.23*k,1.15))
# Inside and outside surfaces of the fallen tree, with breaks in the roof.
def tunnel(radius):
    return [[V((cos(i*tau/14)*radius,1.06+sin(i*tau/14)*radius,z+rand(-.64,.64))) for i in range(14)] for z in [-10,-6,-2,2,6,10]]
outer=tunnel(3.64)
inner=tunnel(2.74)
for a,b in [(outer[0],inner[0]),(outer[-1],inner[-1])]:
    for i in range(14):face([a[i-1],a[i],b[i],b[i-1]],WOOD)
for j in range(5):
    for i in range(14):
        k=(i+1)%14
        if (j,i) in [(1,3),(3,4)]:continue
        for rings,t in [(outer,MOSS if 1<=i<=5 else BARK),(inner,BARK)]:
            face([rings[j][i],rings[j][k],rings[j+1][k],rings[j+1][i]],t)
for s in signs:solid((3.04*s,1.35,0),(1.08,4,19.6))
solid((0,4.11,0),(5,.72,19.6))
for i in range(14):
    lump((-2.57,.4+i*.137,rand(-2.,2.)),(.52,.11,.29),WOOD,6,.2)
for j in range(3):
    rod((-2.59,2.01,4.4+j*.22),(-2.63,.57,3.35+j*.22),.05,CLAY,5)
box(2.37,1.65,3.49,.51,.73,.63,GREEN,False,CASE)
rod((2.35,1.68,3.74),(2.35,1.68,3.96),.17,IRON,9)
rod((2.35,1.68,3.96),(2.35,1.68,3.98),.123,45,9)
box(2.19,1.92,3.83,.07,.07,.04,LAMP)
for z in [5,-5]:light(0,3,z,6,1.6)
rod((-4,0,12),(-4,1.94,12),.036,IRON)
panel((-3.59,1.65,12),X*.82,Y*.57,LOGO)
for side in signs:
    for i in range(8):
        lump((side*(6+sin(i)),.19,-12-i*1.37),(1.22,.85,1.39),MOSS,6,.3)
for i in range(13):
    a=(i+1)*pi/14
    v=V((cos(a),sin(a),0))
    lump(V((0,1,10))+v*3.25,(.68,.49,.5),MOSS,6,.23)
for j in range(26):
    a=j*2.4
    bx=cos(a)*rand(5.,7.)
    if abs(bx)<3.:bx=math.copysign(3.65,bx)
    lump((bx,.14,sin(a)*12),(1.7,.83,1.1),MOSS,6,.3)
finish()

start('Hollow','The Hollow',0,20,-606)
# An eroded bank with a dark undercut, sloping shoulders and a moss cap.
# The central notch feeds the cataract. The east shoulder roofs the camp.
prev=None
info['cap']=[]
for i in range(33):
    x=-48+i*3
    east=max(0,1-abs(x-19)/14)
    fall=max(0,1-abs(x+3)/12)
    edge=max(0,min(1,(46-abs(x))/16))
    lip=(14.3+1.4*sin(x*.21)+rand(-.8,.8))*(1-fall)+13.1*fall
    lip=lip*edge+1.8*(1-edge)
    front=-5+sin(x*.28)*1.1+rand(-.52,.52)
    if -12<=x<=6:front-=2.4
    over=min(1,east*2.1)
    rim=front+over*18
    col=[(x,-2,front+2),(x,3.6,front+.6),(x,4.28+rand(-.4,.4),rim-.2),
         (x,4.9+rand(-.35,.35),rim+rand(.25,1.55)),(x,max(5,lip*.61),rim-1.2),
         (x,max(5,lip*.74),rim-.44),(x,lip-.61,front+over*12-1.2),
         (x,lip,front+over*11-1.8),(x,lip+.46,-10),(x,lip-.7,-17)]
    if edge<.6:
        col=[(a,min(b,lip+(j-7)*.22),c) for j,(a,b,c) in enumerate(col)]
    # Recess the plunge pool wall under a slanted spill shelf.
    if -15<=x<=6:
        lip=13.15+max(0,abs(x+6)-2)*.35
        nose=-2.45+.48*sin(x*.74)
        shelf=8.85-.11*(x+4)+.19*cos(x)
        col=[(x,-2,-2.55),(x,3.6,-2.94),(x,5.7,-3.65),
             (x,shelf-1.6,nose-1.45),(x,shelf-.38,nose+.2),
             (x,shelf,nose),(x,shelf+.49,-6.9),
             (x,lip-.45,-7.7),(x,lip,-8.1),(x,lip+.36,-17)]
        front=-3.2
    # The hunter samples these same triangles, including the overhang.
    info['cap'].append([[round(v,4) for v in pt] for pt in col[6:]])
    if prev:
        for j in range(len(col)-1):
            quad=[prev[j],col[j],col[j+1],prev[j+1]]
            if j>=6:
                for ids in [(0,1,2),(0,2,3)]:
                    face([quad[k] for k in ids],MOSS,[[(0,1),(1,1),(1,0),(0,0)][k] for k in ids])
                continue
            # Vary the bedding scale and offset. Keep adjacent sections of each
            # course continuous and break the dry stone with damp seams.
            span=[2,3,2,3,2,3][j]
            def u(k):
                return abs(((k+j*7)/span)%2-1)
            v=.12+.1*sin(i*.64+j)
            tone=.83+.16*sin(x*.35+j*1.3)
            tints[len(faces)]=(tone,tone*(.92 if j==4 else 1),tone*(.77 if j==4 else .94))
            mat=MOSS if (j==2 or j==5) and sin(x*.36+j)>.38 else ROCK
            face(quad,mat,[(u(i-1),1),(u(i),1),(u(i),v),(u(i-1),v)])
        # Cover the sloping foot of the wall, including the join at each bay.
        end=max(prev[0][2],col[0][2])
        height=min(prev[7][1],col[7][1])-.75
        solid((x-1.5,(height-2)/2,(end-10)/2),(3,height+2,end+10))
    prev=col
# Root tendrils drape over the outer edge of the exposed strata.
for bay in [-15,-12,0,3]:
    for j in range(13):
        u=(j+.5)/13
        x=bay+3*u
        z=-2.45+.48*((1-u)*sin(bay*.74)+u*sin((bay+3)*.74))
        y=8.85-.11*(x+4)+.19*((1-u)*cos(bay)+u*cos(bay+3))
        path([(x,y-.16,z-.18),(x,y+.04,z),(x,y-.31,z+.28)],.044,MOSS,5)
        cord(x,y-.31,z+.28,1.9+1.45*sin(x*4)+.35*cos(x*11))
solid((19,7.8,5),(20,6.4,16))
for x in [10,28]:
    # Leave a passage behind the western buttress to the waterfall.
    rear=.25 if x==10 else -5.2
    for z in ([3,5.8,9] if x==10 else [1,5,9]):
        depth=2.55 if z==3 else 3.43
        lump((x,1.5,z),(rand(2.35,2.57),rand(4.7,5.8),depth),ROCK,7,.075,hit=False)
    solid((x,2,(12.4+rear)/2),(5.15,8,12.4-rear))
for j in range(34):
    x=rand(-33,33)
    if 11<x<27 or -10<x<5:continue
    z=rand(-4,3)
    r=rand(.65,2.75)
    # Keep loose stone off the footpath between the spray and the camp.
    if x>0 and x<31:x=34+sin(j)*2
    lump((x,.3,z),(1.56*r,r,.95*r),MOSS if j%3 else ROCK,7,.22)
for j in range(48):
    x=rand(14,24)
    z=12.23-max(0,abs(x-19)-3)*1.23
    rod((x,5.7,z),(x+.21,rand(2.1,4.5),z+.35),rand(.04,.16),MOSS,4,.022)
for j in range(28):
    x,z=rand(15,24),rand(2,10)
    rod((x,5.33,z),(x,rand(3,4.6),z),rand(.15,.55),ROCK,6,.028)
for x,z in [(13,8),(20,3),(25,13)]:
    rod((x,0,z),(x,3,z),.81,ROCK,7,.35)
    rod((x,3,z),(x,5.8,z),.35,ROCK,7,1.12)
    solid((x,2.6,z),(1.52,5,1.52))
tent(22,.64,8)
# Open core sample case, stone cylinders, rope coil.
box(20, .78,11,1.6,.28,.71,IRON,True,CASE)
box(20,1.26,10.66,1.6,.73,.06,GREEN,False,LOGO)
for i in range(3):rod((19.29,.97,10.81+i*.2),(20.71,.97,10.81+i*.2),.087,ROCK)
for j in range(3):
    path([(18+.56*cos(i*tau/12),.68+j*.063,11+.56*sin(i*tau/12)) for i in range(13)],.042,TARP,5)
for j in range(10):
    lump(((-13 if j<5 else -11)+sin(j*4)*1.2,-.12,7+cos(j)*3),(.84,.41,.92),ROCK,7,.23)
rail((11,.6,14),(11,.6,16),2)
for j in range(6):
    x=12+j*.87+(3.3 if j>=3 else 0)
    lump((x,.46,13.9+sin(j)),(.83,.34,.94),ROCK,7,.13)
finish()

start('Nursery','The Nursery',620,49,-470)
for j in range(11):
    x=(j-5)*4
    z=-13+abs(j-5)*.98
    for k in range(2):
        lump((x,k*2.33,z),(3.85,2.34,3.),CLAY,8,.22)
    lump((x,4,z),(3.86,.64,3.07),MOSS,7,.18)
    solid((x,2,z),(4.2,5,4.6))
for x,z in [(-18,2),(18,-2),(17,5),(-17,-4)]:
    lump((x,.1,z),(3.84,3.6,5),CLAY,8,.25)
    solid((x,1,z),(5,4,7))
tent(5,0,-6.4)
for nx,nz in [(0,0),(-9,4),(10,1),(-6,-5)]:
    p=V((nx,0,nz))
    rings=[]
    for r,y in [(3.14,-.18),(2.38,.53),(1.63,.78),(1.24,.34),(.01,.34)]:
        rings.append([p+V((cos(i*tau/16)*r,y+rand(-.09,.09),sin(i*tau/16)*r)) for i in range(16)])
    skin(rings,DUFF,2)
    for i in range(43):
        a=i*2.4
        v=V((cos(a),0,sin(a)))
        b=p+v*rand(1.48,2.1)+Y*rand(.6,.81)
        rod(b,b+v.cross(Y)*rand(1.,1.7)-Y*.25,.058,WOOD,5,.028)
    for j in range(8 if nx==0 else 7):
        q=p+V((cos(j*2.4),0,sin(j*2.4)))*(.39*j**.5)
        egg(q+Y*.71,.327,rand(.41,.55))
    solid(p+Y*.41,(3.5,.92,3.5))
# Jagged shell, lost tag and dislodged sensor.
egg((.15,1.08,1.38),.42,.42,True)
egg((1.38,.93,-.55),.36,.41,True)
egg((-1.33,1.01,.73),.38,.45,True)
panel((-.51,.84,1.87),X*.74,Y*.26-Z*.35,TAG)
rod((.6,.88,1.98),(1.32,.87,1.32),.09,WALL)
path([(1.3,.87,1.32),(1.85,.83,1.1),(2.33,.49,1.5),(2.68,.05,1.83)],.034)
for i in range(15):track(2.75+sin(i*.7)*.44,.019,2.48+i*.51,.24)
finish()

start('Bones','The Boneyard',620,20.87,575)
# A broken vertebral arch. Each rib varies in reach and thickness.
for i in range(13):
    x=-14+1.63*i
    radius=2.6+1.64*sin(pi*i/12)
    h=radius*1.87
    lump((x,h,0),(1.1,.8,1.),BONE,7,.13)
    rod((x,h,0),(x-.42,h+1.2,0),.39,BONE,6,.16)
    for s in signs:
        rings=[]
        end=rand(1.83,2.08) if (i,s) not in [(3,1),(10,-1)] else 1.14
        for j in range(10):
            a=end*j/9
            p=V((x-.8*sin(a),h*(1-(1-cos(a))*.82),s*radius*sin(a)))
            rings.append([p+(X*cos(k*tau/7)+V((0,cos(a),s*sin(a)))*sin(k*tau/7))*(.43-j*.021) for k in range(7)])
        skin(rings,BONE,2)
        if end>1.5:solid((x-.8,1.51,s*radius*.97),(.61,3.2,.65))
        else:lump((x,.15,s*radius),(.39,.38,3),BONE,7)
    solid((x,h-.46,0),(1.62,1.86,3.25))
for i in range(7):lump((7+i*1.22,4.76-i*.45,.28*i),(.85,.61,.62),BONE,7)
# Lacrimal and orbital arches, low jaw and tooth row.
for s in signs:
    path([(13,.71,1+s*1.31),(14,2.63,1+s*1.51),(15.48,3.22,1+s*1.4),(16.78,2.79,1+s*1.19),(18.82,1.64,1+s*.91),(20.1,1.15,1+s*.77)],.43,BONE,8)
    path([(13,.6,1+s*1.27),(16.1,1.4,1+s*1.33),(20.16,1.18,1+s*.78)],.34,BONE,7)
    rod((16.11,1.4,1+s*1.31),(16.72,2.76,1+s*1.19),.32,BONE)
    rod((13.25,.45,1+s*1.25),(20.09,.25,1+s*.77),.32,BONE)
    for i in range(10):
        x=16.63+i*.35
        rod((x,1.14,1+s*(1.26-.05*i)),(x+.06,.62+rand(0,.24),1+s*(1.19-.05*i)),.137,BONE,6,.04)
lump((14.61,2.64,1),(1.67,.83,1.41),BONE)
lump((18.25,1.82,1),(2.09,.56,1.04),BONE)
solid((16.5,1.25,1),(7,2.75,2.97))
tent(-9,0,9)
for z in [3.5,7]:
    for j in range(6):
        x=-17+2.5*j
        rod((x,.01,z),(x,1.22,z),.073,RUST,5)
        rod((x,.91,z),(x,1.18,z),.081,GOLD,5)
        if j:rod((x-2.5,.95,z),(x,.95,z),.016,TARP,4)
box(12.1,.46,4.4,1.85,.92,.74,WOOD,True,CASE,top=WOOD)
crate(10.4,0,4.4)
# Bony plates close the back of the cranium and leave the orbit open.
lump((13.43,1.52,1),(1.02,1.38,1.35),BONE,9,.1)
for s in signs:
    lump((16.61,1.69,1+s*.85),(.54,.99,.56),BONE,8,.07)
    rod((13.34,.21,1+s*1.2),(19.85,.08,1+s*.79),.27,BONE)

crate(-3,0,-2.11)
crate(8,0,5)
for z in [4.,7.]:
    for x in range(8,22,3):rod((x,0,z),(x,1.12,z),.065,RUST)
    rod((8,.87,z),(20,.87,z),.022,TARP,4)
for i in range(3):
    top=crate(-12+i*1.47,0,1.61+.36*sin(i*4),.98)
    if i==0:crate(-12,top,1.61,.82)
for i in range(7):
    z=rand(-6,-3)
    x=rand(-10,11)
    rod((x,.19,z),(x+rand(.82,2.1),.18,z+rand(.3,.9)),.18,BONE,7,.1)
for i in range(6):track(7+i*.64,.017,4.9+sin(i)*.3,.54)
finish()
exec((src/"export.py").read_text())
