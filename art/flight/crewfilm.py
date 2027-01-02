"""Blender -b -P art/flight/crewfilm.py -- output_folder [sample frame numbers]"""
from pathlib import Path
import bpy as b
import numpy as np
from math import sin,cos,pi,exp
from mathutils import Vector
import sys

base=Path(__file__).resolve().parent
args=sys.argv[sys.argv.index('--')+1:]
out=Path(args[0]).resolve()
out.mkdir(exist_ok=True,parents=True)
b.ops.wm.open_mainfile(filepath=str(base/'Crew.blend'))
D=b.data
s=b.context.scene
p=b.context.preferences.addons['cycles'].preferences
p.compute_device_type='METAL'
p.refresh_devices()
for d in p.devices: d.use=d.type=='METAL'
s.render.engine='CYCLES'
s.cycles.device='GPU'
s.cycles.samples=6
s.cycles.use_denoising=True
s.cycles.denoising_use_gpu=True
s.cycles.denoising_quality="FAST"
s.cycles.denoising_prefilter="FAST"
s.cycles.max_bounces=2
s.cycles.diffuse_bounces=1
s.cycles.glossy_bounces=1
s.cycles.sample_clamp_indirect=3
s.render.use_persistent_data=True
s.render.resolution_x=1280
s.render.resolution_y=720
s.render.resolution_percentage=100
s.render.image_settings.file_format='JPEG'
s.render.image_settings.quality=96
s.world=D.worlds.new('Cabin')
s.world.color=(.06,.12,.16)
s.view_settings.look='AgX - Medium High Contrast'

def shader(m):
    m.use_nodes=True
    return m.node_tree.nodes.new,m.node_tree.links.new,m.node_tree.nodes.get('Principled BSDF').inputs
for m in list(D.materials):
    new,link,q=shader(m)
    q['Base Color'].default_value=tuple(c**2.45 for c in m.diffuse_color[:3])+(1,)
    q['Metallic'].default_value=.88 if m.name=='Titanium' else .2
    q['Roughness'].default_value=.29 if m.name in ['Graphite ceramic','Titanium'] else .41
    n=new('ShaderNodeTexNoise')
    n.inputs['Scale'].default_value=220
    bump=new('ShaderNodeBump')
    bump.inputs['Distance'].default_value=.0012
    bump.inputs['Strength'].default_value=.58
    link(n.outputs[0],bump.inputs['Height'])
    link(bump.outputs[0],q['Normal'])
b.ops.object.empty_add()
head=b.context.object
for o in list(s.objects):
    if o.type=='MESH' and not o.active_material.name.startswith('Crew '): o.parent=head
# Fit visor seals against the shell, cap the hardware and reinforce the chin locks.
for ob in list(s.objects):
    if ob.name.startswith('Clip'):
        bevel=ob.modifiers.new('Chamfer','SOLIDIFY')
        bevel.thickness=.003
    if ob.name.startswith('Seal'):
        for point in ob.data.vertices:
            point.co.y+=.065*max(0,(abs(point.co.x)-.112)/.051)**2
shell=D.objects['Hardshell']
tape=D.materials.new('Rescue stripe')
new,link,q=shader(tape)
q['Base Color'].default_value=(.54,.13,.025,1)
shell.data.materials.append(tape)
stripes=[(f,abs(f.index%100-49.5)) for f in shell.data.polygons if f.center.y<0]
D.objects.remove(D.objects['Face'],do_unlink=True)
m=D.materials.new('Canopy coating')
D.objects['Glass'].data.materials[0]=m
new,link,q=shader(m)
a=new('ShaderNodeBsdfTransparent')
a.inputs[0].default_value=(.84,.95,.98,1)
g=new('ShaderNodeBsdfAnisotropic')
g.inputs['Color'].default_value=(.012,.022,.026,1)
g.inputs['Roughness'].default_value=.034
add=new('ShaderNodeAddShader')
link(a.outputs[0],add.inputs[0])
link(g.outputs[0],add.inputs[1])
link(add.outputs[0],m.node_tree.nodes.get('Material Output').inputs[0])

# Sculpt a continuous surface from the brow to the cheek. Use separate profiles
# for the bridge, orbits, upper and lower lids, and convex corneas.
m=D.materials.new('Complexion')
new,link,q=shader(m)
tex=new('ShaderNodeTexImage')
tex.image=D.images.load(str(base/'flight_crew.png'))
link(tex.outputs[0],q['Base Color'])
q['Roughness'].default_value=.52
q['Specular IOR Level'].default_value=.14
bump=new('ShaderNodeBump')
bump.inputs['Distance'].default_value=.00048
link(tex.outputs[0],bump.inputs['Height'])
link(bump.outputs[0],q['Normal'])
nx,ny=180,120
u,v=np.meshgrid(np.linspace(0,1,nx+1),np.linspace(0,1,ny+1))
u,v=u.flatten(),v.flatten()
x=(u-.515)*.268
z=(v-.5)*.15+.013
dx=np.abs(x)-.067
dz=z-.020
def gauss(a,b,h=0):return np.exp(-(dx/a)**2-((dz-h)/b)**2)
y=-.175+3*x*x+120*x**4
y-=np.exp(-(x/.022)**2)*(.009+.023*np.clip((.04-z)/.08,0,1))
y+=.014*gauss(.041,.021)-.010*gauss(.026,.014)-.011*gauss(.052,.013,.023)-.012*gauss(.048,.024,-.031)
y-=.002*gauss(.03,.003,.009)+.0015*gauss(.031,.004,-.009)
y+=.056*np.clip((z-.052)/.038,0,1)**2
y+=.066*np.clip((-.022-z)/.039,0,1)**2
mesh=D.meshes.new('Orbital contours')
mesh.from_pydata(np.stack((x,y,z),axis=1).tolist(),[],[(i,i+1,i+nx+2,i+nx+1) for j in range(ny) for k in range(nx) for i in [j*(nx+1)+k]])
mesh.update()
mesh.materials.append(m)
face=D.objects.new('Pilot',mesh)
s.collection.objects.link(face)
face.parent=head
for f in mesh.polygons:f.use_smooth=True
uv=mesh.uv_layers.new()
idx=np.array([i.vertex_index for i in mesh.loops])
def gaze(second,blink,shift,down):
    t=(np.abs(u-.515)-.254)/.123
    weight=np.exp(-t**6)
    center=.543-.025*t*t
    eye=np.exp(-((v-center)/.067)**6)*np.exp(-(t/.71)**6)
    # Collapse exposed eye span at the lid seam and stretch the upper lid over it.
    height=.126*np.maximum(.05,1-.42*t*t)
    delta=v-.481
    rise=np.clip(delta*120,0,1)*np.clip(1-(delta-.008)*7.45,0,1)
    w=v+blink*weight*rise*height
    w+=eye*down*(1-blink)
    coords=np.stack((u-eye*shift*(1-blink),.5*(np.clip(w,.004,.996)+1-second)),axis=1)
    uv.data.foreach_set('uv',coords[idx].astype('f').ravel())
    mesh.update()

def light(pos,color,power,w,h):
    b.ops.object.light_add(type='AREA',location=pos)
    o=b.context.object
    o.rotation_euler=(Vector((0,-.15,0))-o.location).to_track_quat('-Z','Y').to_euler()
    o.data.shape='RECTANGLE'
    o.data.size=w
    o.data.size_y=h
    o.data.color=color
    o.data.energy=power
    o.visible_glossy=False
    return o.data
light((.46,-.65,.15),(1,.69,.44),13,.55,.31)
light((-.52,-.36,.13),(.2,.59,1),9,.12,.55)
light((.35,.15,.27),(1,.52,.2),36,.16,.12)
light((-.13,-.62,-.22),(.06,.83,.88),4,.3,.08)
flash=light((.23,-.52,-.16),(1,.19,.03),1,.14,.06)
def emit(name,color,strength):
    mat=D.materials.new(name)
    new,link,q=shader(mat)
    e=new('ShaderNodeEmission')
    e.inputs[0].default_value=(*color,1)
    e.inputs[1].default_value=strength
    link(e.outputs[0],mat.node_tree.nodes.get('Material Output').inputs[0])
    mat.cycles.emission_sampling='NONE'
    return mat
blue=emit('Avionics',(.09,.76,1),10)
orange=emit('Master caution',(1,.28,.04),3)
def block(pos,size,mat):
    b.ops.mesh.primitive_cube_add(size=1,location=pos)
    ob=b.context.object
    ob.dimensions=size
    ob.data.materials.append(mat)
    return ob
for side in (-1,1):
    block((side*.29,.28,0),(.18,.08,1),D.materials['Rubber'])
    for j in range(11):
        block((side*.24,.22,.17-j*.032),(.031,.01,.008),blue if j%4 else orange)
        block((side*(.22+.024*j),-.74,-.11),(.013,.003,.012+.04*(j%3)),blue if j%4 else orange)
    for j in range(4):
        block((side*.34,-.73,-.16-.015*j),(.19-.022*j,.003,.005),blue)
    block((side*.46,.3,.06),(.025,.08,.6),blue)
    for j in range(9):
        block((side*(.38-.04*(j%3)),.21,.12-.036*j),(.012,.018,.012),orange if j%3 else blue)
    block((side*.39,.24,.1),(.05,.08,.65),D.materials["Titanium"]).rotation_euler.y=side*.31
    block((side*.82,-.24,.31),(.025,.045,.28),blue)
    block((side*.44,-.75,.38),(.42,.12,.08),blue)
b.ops.object.text_add(location=(.077,-.195,-.013),rotation=(pi/2,0,.55))
alert=b.context.object
alert.parent=head
alert.data.body='NEW ORDERS'
alert.data.align_x='CENTER'
alert.data.align_y='CENTER'
alert.data.size=.011
alert.data.space_character=1.18
alert.data.materials.append(orange)
b.ops.object.camera_add()
cam=s.camera=b.context.object
cam.data.lens=72
cam.data.dof.use_dof=True
cam.data.dof.aperture_fstop=4.4
def ease(t):
    t=min(max(t,0),1)
    return t*t*(3-2*t)
for frame in (map(int,args[1:]) if len(args)>1 else range(1,193)):
    second=int(frame>96)
    if frame in (1,97) or len(args)>1:
        for polygon,offset in stripes:
            polygon.material_index=int(2<offset<4 if second else offset<1)
        shell.data.update()
    f=frame-96*second
    side=1-2*second
    t=f/96
    read=ease((f-16)/7)-ease((f-52)/8)
    look=ease((f-55)/13)-ease((f-83)/13)
    head.rotation_euler=(.055*read+.009*sin(f*.12),side*(.027*look+.013*sin(f*.08)),side*(.15*look+.043*read+.018*sin(f*.09)))
    head.location.z=.002*sin(f*.083)
    blink=exp(-((f-(42 if second else 54))/1.55)**2)
    gaze(second,blink,side*(.019*read+.035*(ease((f-53)/3)-ease((f-81)/4))),.022*read)
    alert.hide_render=second or f<12 or f>58
    flash.energy=0 if alert.hide_render else 1.2+.63*sin(.53*f)
    cam.location=(side*(.32-.17*t+.104*second),-1.08+.22*t-.055*second,.025+.016*sin(t*4))
    target=Vector((side*.028,-.151,-.011+.011*t))
    cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.dof.focus_distance=(Vector((side*.052,-.16,.02))-cam.location).length
    s.render.filepath=str(out/f'{frame:04}.jpg')
    b.ops.render.render(write_still=True)
