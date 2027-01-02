"""Render the exterior plates with Blender 5.3. Optional arguments after -- select frames."""
import bpy as b, bmesh, sys, numpy as np
from mathutils import Vector
from math import sin,cos,pi
from pathlib import Path
base=Path(__file__).resolve().parent
out=base.parents[2]/'work/airfilm'
out.mkdir(exist_ok=True,parents=True)
b.ops.wm.open_mainfile(filepath=str(base/'Airframe.blend'))
s=b.context.scene
s.render.engine='CYCLES'
dev=b.context.preferences.addons['cycles'].preferences
if any(t[0]=='METAL' for t in dev.get_device_types(b.context)):
    dev.compute_device_type='METAL'
    dev.refresh_devices()
    for d in dev.devices:d.use=d.type=='METAL'
    s.cycles.device='GPU'
s.cycles.use_denoising=True
s.cycles.denoising_use_gpu=True
s.cycles.denoising_quality="FAST"
s.cycles.denoising_prefilter="FAST"
s.cycles.max_bounces=2
s.cycles.use_adaptive_sampling=False
s.render.use_persistent_data=True
s.render.resolution_x=1280
s.render.resolution_y=720
s.render.resolution_percentage=100
s.render.fps=24
s.render.image_settings.file_format='JPEG'
s.render.image_settings.quality=95
s.view_settings.look='AgX - Medium High Contrast'
def node(tree,kind,**kw):
    n=tree.nodes.new('ShaderNode'+kind)
    for k,v in kw.items():
        if isinstance(v,b.types.NodeSocket):tree.links.new(v,n.inputs[k])
        else:n.inputs[k].default_value=v
    return n
def ramp(tree,fac,stops):
    n=node(tree,'ValToRGB',Fac=fac)
    r=n.color_ramp
    r.elements.remove(r.elements[1])
    for i,(p,c) in enumerate(stops):
        e=r.elements.new(p) if i else r.elements[0]
        e.position=p
        e.color=(*c,1)
    return n.outputs[0]
def mat(name,col,metal=.5,rough=.38,light=0):
    m=b.data.materials.new(name)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*col,1)
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=rough
    if light:
        p.inputs['Emission Color'].default_value=(*col,1)
        p.inputs['Emission Strength'].default_value=light
    return m
skin=mat('Graphite',(.07,.09,.12))
t=skin.node_tree
pt=node(t,'TexCoord').outputs['Object']
brick=node(t,'TexBrick',Vector=pt,Scale=.56,**{'Mortar Size':.004,'Brick Width':.92,'Row Height':1.34,'Color1':(.061,.074,.096,1),'Color2':(.094,.109,.128,1),'Mortar':(.014,.017,.02,1)})
p=t.nodes.get('Principled BSDF')
t.links.new(brick.outputs[0],p.inputs[0])
grain=node(t,'TexNoise',Vector=pt,Scale=8,Detail=5).outputs[0]
bump=node(t,'Bump',Height=grain,Strength=.13,Distance=.012)
t.links.new(node(t,'Bump',Height=brick.outputs[0],Strength=.35,Distance=.04,Normal=bump.outputs[0]).outputs[0],p.inputs['Normal'])
glass=mat('Gold tint',(.074,.046,.013),.83,.1)
black=mat('Carbon',(.007,.009,.012))
steel=mat('Titanium',(.29,.32,.34),.79,.28)
for o in s.objects:
    if "Canopy" in o.name:o.location.z=.08
    o.data.materials.append(glass if 'Canopy' in o.name else skin)
mesh=b.data.objects['Wing'].data
bm=bmesh.new()
bm.from_mesh(mesh)
cut=[f for f in bm.faces if all(abs(v.co.x)<=2.451 and abs(v.co.y)<=4.601 and v.co.z<-1 for v in f.verts)]
assert len(cut)==2
bmesh.ops.delete(bm,geom=cut,context='FACES')
bm.to_mesh(mesh)
bm.free()
def box(pos,size,m,parent=None):
    b.ops.mesh.primitive_cube_add(size=1,location=pos)
    o=b.context.object
    o.parent=parent
    for v in o.data.vertices:v.co=Vector([v.co[j]*size[j] for j in range(3)])
    o.data.materials.append(m)
    bevel=o.modifiers.new('Radius','BEVEL')
    bevel.width=min(.018,min(size)*.15)
    bevel.segments=2
    return o
for a in [-1,1]:
    box((4.65*a,5.55,1.39),(1.59,.093,.93),black)
    box((4.65*a,5.61,1.86),(1.61,.074,.043),steel)
    for i in range(-4,5):
        box((4.65*a+i*.165,5.61,1.37),(.019,.05,.86),skin)
s.world=b.data.worlds.new('Stratosphere')
s.world.use_nodes=True
t=s.world.node_tree
z=node(t,'SeparateXYZ',Vector=node(t,'TexCoord').outputs['Normal']).outputs[2]
fac=node(t,'MapRange',Value=z,**{'From Min':-.53,'From Max':.1}).outputs[0]
sky=ramp(t,fac,[(0,(.05,.19,.45)),(.55,(.23,.51,.89)),(.82,(1.3,1.57,1.92)),(.88,(2.8,2.5,2.2)),(1,(.9,1.2,1.7))])
t.links.new(sky,t.nodes['Background'].inputs[0])
b.ops.object.light_add(type='SUN')
sun=b.context.object
sun.rotation_euler=Vector((1,-.53,-.49)).to_track_quat('-Z','Y').to_euler()
sun.data.energy=7
sun.data.angle=.06
sun.data.color=(1,.79,.56)
# Ridged cloud deck with a travelling camera above it.
N=384
rng=np.random.default_rng(36)
Y,X=np.mgrid[:N,:N]/N
H=0
for i in [11,24,48,96,192,384]:
    field=rng.standard_normal((i+1,i+1))
    x=(X*i).astype(int)
    y=(Y*i).astype(int)
    u=(1-np.cos(pi*(X*i-x)))*.5
    v=(1-np.cos(pi*(Y*i-y)))*.5
    H+=((field[y,x]*(1-u)+field[y,x+1]*u)*(1-v)+(field[y+1,x]*(1-u)+field[y+1,x+1]*u)*v)*(11/i)**.69
b.ops.mesh.primitive_grid_add(x_subdivisions=N-1,y_subdivisions=N-1,size=9500)
deck=b.context.object
coords=np.empty(3*N*N,dtype=np.float32)
deck.data.vertices.foreach_get('co',coords)
coords[2::3]=(75*np.tanh(.7*H)+H*17).ravel()
deck.data.vertices.foreach_set('co',coords)
b.ops.object.shade_smooth()
mist=mat('Ice',(.7,.77,.83),0,.97)
deck.data.materials.append(mist)
t=mist.node_tree
noise=node(t,'TexNoise',Vector=node(t,'TexCoord').outputs['Object'],Scale=.024,Detail=6).outputs[0]
p=t.nodes['Principled BSDF']
t.links.new(node(t,'Bump',Height=noise,Strength=.78,Distance=32).outputs[0],p.inputs['Normal'])
p.inputs['Emission Color'].default_value=(.23,.34,.56,1)
p.inputs['Emission Strength'].default_value=1
distance=node(t,'CameraData').outputs['View Distance']
fog=node(t,'MapRange',Value=distance,**{'From Min':1400,'From Max':4150})
mix=node(t,'MixShader',Fac=fog.outputs[0])
t.links.new(p.outputs[0],mix.inputs[1])
t.links.new(node(t,'Emission',Color=(.9,1.2,1.7,1)).outputs[0],mix.inputs[2])
t.links.new(mix.outputs[0],t.nodes['Material Output'].inputs[0])
deck.visible_shadow=False
b.ops.object.camera_add()
cam=s.camera=b.context.object
cam.data.clip_end=20000
def look(pos,target,lens,roll):
    cam.location=pos
    cam.rotation_euler=(Vector(target)-Vector(pos)).to_track_quat('-Z','Y').to_euler()
    cam.rotation_euler.rotate_axis('Z',roll)
    cam.data.lens=lens
def smooth(x):
    v=max(0,min(x,1))
    return v*v*(3-2*v)
jets=[]
def fire(x,trail=False):
    mesh=b.data.meshes.new('Vapour')
    L=125 if trail else 12
    verts=[]
    colors=[]
    for i in range(101):
        u=i*.01
        for j in range(29):
            w=(j-14)/14
            width=(.4+3*u if trail else 1.35+.36*u)
            v=width*w+u*.12*sin(43*u+x)
            verts.append((v,-u*L,0))
            if trail:
                k=.5*min(1,u*20)*(1-u)**2*np.exp(-8*w*w)
                colors.append((k,k,k,1))
            else:
                r=w+.036*u*sin(91*u+3*j)
                k=(1-u)**1.7*np.exp(-(13+2*cos(u*41))*r*r)
                core=12*k**4
                colors.append((core+6*k,core*.85+1.35*k,core*.7+.18*k+6*k*max(0,1-6*u),1))
    mesh.from_pydata(verts,[],[(a,a+1,a+30,a+29) for i in range(100) for j in range(28) for a in [29*i+j]])
    attr=mesh.color_attributes.new(name='Heat',type='FLOAT_COLOR',domain='POINT')
    attr.data.foreach_set('color',np.array(colors,dtype=np.float32).ravel())
    o=b.data.objects.new('Jet',mesh)
    s.collection.objects.link(o)
    o.location=(x,-11.8 if trail else -5.97,0 if trail else .8)
    m=mat('Additive',(0,0,0))
    m.cycles.emission_sampling='NONE'
    t=m.node_tree
    attr=node(t,'VertexColor')
    attr.layer_name='Heat'
    light=node(t,'Emission',Color=attr.outputs[0])
    add=node(t,'AddShader')
    t.links.new(light.outputs[0],add.inputs[0])
    t.links.new(node(t,'BsdfTransparent').outputs[0],add.inputs[1])
    t.links.new(add.outputs[0],t.nodes['Material Output'].inputs[0])
    mesh.materials.append(m)
    o.visible_shadow=False
    jets.append((o,light,trail))
motor=mat('Reheat',(1,.24,.046),0,.45,1)
for a in [-1,1]:
    box((a*4.65,-5.69,.8),(2.39,.57,.61),black)
    for i in range(12):
        for h in [.52,1.09]:
            box((a*(3.57+.196*i),-5.79,h),(.18,.57,.085),steel)
    for x in [4.11,5.19]:
        box((a*x,-5.98,.8),(.96,.06,.29),motor)
        fire(a*x)
    fire(a*25.9,True)
def chase(f):
    u=(f-301)/119
    k=smooth((f-325)/12)
    deck.location=(0,420-u*660-u*u*400,-590+220*u)
    look((13-19*u,-24-58*u*u,7+11*u*u),(0,-4,.3),38+2*u,.105*sin(6*u))
    motor.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=.07+22*k
    for o,light,trail in jets:
        o.rotation_euler.y=.43 if not trail else 0
        if not trail:
            o.scale.y=.012+k*(.91+.1*sin(f*2.57+o.location.x))
            light.inputs['Strength'].default_value=k*(1.2+.19*cos(f*3.78))
exterior=set(s.objects)
def empty(name,pos):
    o=b.data.objects.new(name,None)
    s.collection.objects.link(o)
    o.location=pos
    return o
def label(text,pos,size,color,parent,turn=0):
    c=b.data.curves.new(text,'FONT')
    c.body=text
    c.size=size
    c.align_x='CENTER'
    c.align_y='CENTER'
    c.materials.append(color)
    o=b.data.objects.new(text,c)
    s.collection.objects.link(o)
    o.parent=parent
    o.location=pos
    o.rotation_euler=(pi,0,turn)
def pipe(pos,radius,length,m,parent=None):
    b.ops.mesh.primitive_cylinder_add(vertices=48,radius=radius,depth=length,location=pos,rotation=(pi*.5,0,0))
    o=b.context.object
    o.parent=parent
    o.data.materials.append(m)
    for face in o.data.polygons:face.use_smooth=len(face.vertices)==4
    return o
yellow=mat('Safety',(.83,.41,.036),.17)
ink=mat('Stencil',(.55,.61,.61),.13)
olive=mat('Shell',(.134,.163,.125),.37)
red=mat('Latch',(.51,.048,.015))
lamp=mat('Service light',(1,.32,.08),0,.4,9)
with b.data.libraries.load(str(base/'Payload.blend')) as (src,dst):
    dst.objects=['Casing']
shell=dst.objects[0]
s.collection.objects.link(shell)
rack=empty('Release',(0,0,-.35))
rack.scale=(.84,)*3
shell.parent=rack
shell.rotation_euler.x=pi*.5
shell.data.materials.append(olive)
for y in [-.71,-.51,.8,1.16]:
    pipe((0,y,0),.565,.057,yellow if y>1 or y==-.71 else steel,rack)
for i in range(4):
    a=i*pi*.5+pi*.25
    fin=box((.57*sin(a),-1.16,.57*cos(a)),(.055,.92,.74),steel,rack)
    fin.rotation_euler.y=a
label('FH   /   7042',(0,.16,-.554),.108,ink,rack,pi*.5)
for i in range(14):
    box((0,-.215-i*.016,-.553),(.11,.005+.006*(i%2),.003),ink,rack)
hinges=[]
box((0,0,.46),(4.92,9.24,.2),black)
for a in [-1,1]:
    hinge=empty('Door',(2.45*a,0,-1.1))
    hinges.append(hinge)
    box((0,a*4.61,-.34),(4.9,.055,1.5),black)
    box((a*2.45,0,-.34),(.07,9.2,1.5),black)
    box((-a*1.22,0,.01),(2.43,9.16,.085),skin,hinge)
    for d in [.13,2.29]:
        box((-a*d,0,-.035),(.035,9.04,.009),black,hinge)
    label('DANGER    /    STAND CLEAR',(-a*1.22,1.56,-.037),.093,ink,hinge,pi*.5)
    label('07' if a==1 else 'L',(-a*1.22,-1.7,-.037),.43,ink,hinge,pi*.5)
    for y in [-3.75,3.75]:
        box((-a*1.22,y,-.042),(.66,.41,.019),black,hinge)
        box((-a*1.22,y,-.054),(.59,.35,.016),steel,hinge)
        box((-a*1.22,y,-.067),(.09,.26,.021),red,hinge)
    for i in range(-4,5):
        box((-a*1.2,i,.087),(2.26,.082,.082),steel,hinge)
        box((a*2.31,i,-.34),(.2,.13,1.48),steel)
        box((-a*.055,i,-.045),(.14,.37,.068),steel,hinge)
        box((-a*2.19,i,-.038),(.083,.23,.012),yellow,hinge)
        for d in [.34,2.02]:
            box((-a*d,i,-.037),(.045,.045,.013),steel,hinge)
        if i%2==0:
            box((a*2.15,i,-.64),(.17,.37,.044),lamp)
            b.ops.object.light_add(type='POINT',location=(a*2.08,i,-.7))
            l=b.context.object.data
            l.energy=27
            l.shadow_soft_size=.22
            l.color=(1,.31,.074)
    for d in [.23,1.2,2.2]:
        box((-a*d,0,.09),(.09,9.08,.1),steel,hinge)
    for j in range(3):
        pipe((a*(1.67+j*.125),0,-.45),.044,8.4,steel if j!=1 else yellow)
    box((a*1.49,0,.26),(.26,8.7,.43),steel)
    for y in [-.42,.38]:
        box((a*.62,y,.15),(.28,.24,.5),steel)
        box((a*.32,y,.24),(.64,.21,.26),black)
        box((a*.68,y,-.13),(.38,.28,.15),black)
    box((a*.535,0,0),(.059,1.43,.12),steel,rack)
bay=set(s.objects)-exterior
def release(f):
    deck.location=(0,0,0)
    u=(f-421)/105
    t=max(0,(f-505)/24)
    fall=4.905*t*t
    rack.location.z=-.35-fall
    for h in hinges:h.rotation_euler.y=-1.69*smooth((f-443)/43)*(1 if h.location.x>0 else -1)
    look((5-3*u,-4+3.3*u,-11+5.9*u-.79*fall),(0,.6-.7*u,-.63-.93*fall),32+3*u,-.16)
def pose(f):
    for o in bay:o.hide_render=f<=420
    for o,light,trail in jets:o.hide_render=f<301 or f>420
    if f<301 or f>420:motor.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value=1
    if f>420:return release(f)
    if f>=301:return chase(f)
    u=(f-1)/107
    deck.location=(0,400-u*800,-650)
    look((44-32*u,48-19*u,14-7*u),(1,-3+8*u,.7),37+13*u,.095*cos(u*pi))
frames=list(map(int,sys.argv[sys.argv.index('--')+1:])) if '--' in sys.argv else [*range(1,109),*range(301,527)]
for f in frames:
    s.cycles.samples=6 if f>420 else 2
    pose(f)
    s.render.filepath=str(out/f'{f:04}.jpg')
    b.ops.render.render(write_still=True)
