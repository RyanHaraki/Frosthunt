"""Rebuild using Blender 5 in background mode with --python build.py.
Coordinates are in local Godot metres, +Z south. One editable UV mesh per site.
Collision proxies live alongside their source geometry, not in the draw mesh.
"""
import bpy, random, json, math
from math import sin, cos, tau, pi
from pathlib import Path
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree

src=Path(__file__).resolve().parent.parent/"blackwater"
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
