"""Blender -b -P art/flight/crewfilm.py -- output_folder [sample frame numbers]"""
from pathlib import Path
import bpy as b
from math import sin,cos,pi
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
shell=D.objects['Hardshell']
tape=D.materials.new('Rescue stripe')
new,link,q=shader(tape)
q['Base Color'].default_value=(.28,.23,.11,1)
shell.data.materials.append(tape)
stripes=[(f,abs(f.index%100-49.5)) for f in shell.data.polygons if f.center.y<0]
# The curved shield reflects the same sky that lights the cockpit.
m=D.materials.new('Smoke mirror')
D.objects['Glass'].data.materials[0]=m
new,link,q=shader(m)
q['Base Color'].default_value=(.009,.015,.029,1)
q['Metallic'].default_value=1
q['Roughness'].default_value=.069
s.world.use_nodes=True
tree=s.world.node_tree
node=tree.nodes.new
link=tree.links.new
direction=node('ShaderNodeTexCoord').outputs['Normal']
height=node('ShaderNodeSeparateXYZ')
link(direction,height.inputs[0])
ramp=node('ShaderNodeValToRGB')
sky=node('ShaderNodeMath')
sky.operation='MULTIPLY_ADD'
sky.inputs[1].default_value=-1
sky.inputs[2].default_value=.055
link(height.outputs['Z'],sky.inputs[0])
link(sky.outputs[0],ramp.inputs[0])
r=ramp.color_ramp
r.elements[0].color=(1.17,1.47,1.91,1)
r.elements[1].color=(.018,.058,.21,1)
r.elements.new(.09).color=(.047,.176,.54,1)
r.elements.new(.32).color=(.035,.14,.48,1)
cloud=node('ShaderNodeTexNoise')
cloud.inputs['Scale'].default_value=14
cloud.inputs['Detail'].default_value=7
stretch=node('ShaderNodeVectorMath')
stretch.operation='MULTIPLY'
stretch.inputs[1].default_value=(.85,.85,3.3)
link(direction,stretch.inputs[0])
link(stretch.outputs[0],cloud.inputs[0])
mix=node('ShaderNodeMixRGB')
mix.blend_type='MULTIPLY'
cloud_amount=node('ShaderNodeMapRange')
cloud_amount.inputs['From Min'].default_value=-.018
cloud_amount.inputs['From Max'].default_value=.038
cloud_amount.inputs['To Min'].default_value=1
cloud_amount.inputs['To Max'].default_value=.02
link(sky.outputs[0],cloud_amount.inputs[0])
link(cloud_amount.outputs[0],mix.inputs[0])
link(ramp.outputs[0],mix.inputs[1])
link(cloud.outputs[0],mix.inputs[2])
bg=tree.nodes.get('Background')
link(mix.outputs[0],bg.inputs[0])
bg.inputs[1].default_value=2.4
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
# The crew share one flight deck. Duplicate the rig before adding the cabin.
seat=.46
copilot=head.copy()
s.collection.objects.link(copilot)
for ob in list(s.objects):
    if ob.type!='MESH':continue
    other=ob.copy()
    s.collection.objects.link(other)
    if ob.parent==head:
        other.parent=copilot
    else:
        if ob.name.startswith("Sleeve"):
            # Tuck the inboard elbows alongside the console.
            inner=ob if ob.data.vertices[0].co.x>0 else other
            inner.scale.x=.87
        ob.location.x-=seat
        other.location.x+=seat
    if ob==shell:
        other.data=ob.data.copy()
        for face,offset in stripes:
            face.material_index=int(offset<1)
            other.data.polygons[face.index].material_index=int(2<offset<4)
head.location.x=-seat
copilot.location.x=seat
for side in (-1,1):
    light((side*.86,-.57,.17),(.48,.73,1),13,.48,.25)
    light((side*.59,.14,.32),(1,.65,.34),16,.24,.09)
    light((side*.41,-.5,-.29),(.05,.72,.85),3,.33,.12)
light((0,.33,.26),(.3,.65,1),5,.36,.1)
flash=light((-.35,-.52,-.16),(1,.19,.03),1,.14,.06)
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
black=D.materials['Rubber']
metal=D.materials['Titanium']
def rail(points,width,mat):
    data=D.curves.new('Cockpit rail','CURVE')
    data.dimensions='3D'
    data.bevel_depth=width
    data.bevel_resolution=3
    path=data.splines.new('POLY')
    path.points.add(len(points)-1)
    for v,pos in zip(path.points,points):v.co=(*pos,1)
    obj=D.objects.new('Rail',data)
    s.collection.objects.link(obj)
    data.materials.append(mat)
# Continuous opaque roof, aft pressure bulkhead and central access hatch.
trim=D.materials['Graphite ceramic']
panel=D.materials['Moulded polymer']
cyan=emit('Indicator',(.1,.8,.72),2)
strip=emit('Cabin wash',(.55,.8,1),3)
block((0,.74,-.32),(2.7,.09,1.62),panel)
block((0,-.18,.425),(2.7,2.22,.09),trim)
block((0,.66,-.25),(.57,.1,1.13),black)
block((0,.599,-.25),(.48,.034,1.045),trim)
block((0,.572,-.22),(.39,.028,.88),panel)
block((0,.55,.1),(.29,.021,.058),black)
for i in range(7):
    block((0,.535,.078+.007*i),(.26,.009,.002),trim)
block((0,.552,.24),(.16,.026,.025),black)
block((0,.536,.24),(.117,.006,.011),strip)
rail([(.11,.54,-.04),(.11,.495,-.04),(.11,.495,-.18),(.11,.54,-.18)],.011,metal)
for y in [-.68,-.14,.39]:
    block((0,y,.356),(2.12,.083,.057),black)
    block((0,y-.041,.35),(2.1,.009,.013),trim)
# Centre pedestal and instrument coaming span both crew positions.
block((0,-.53,-.565),(.18,.69,.48),black)
block((0,-.61,-.33),(.176,.49,.05),trim)
block((0,-.84,-.56),(2.18,.27,.41),black)
block((0,-.815,-.353),(2.18,.305,.034),panel)
for side in (-1,1):
    x=side*seat
    block((x,.238,-.235),(.36,.147,.74),black)
    block((x,.217,.145),(.37,.145,.044),trim)
    for d in (-1,1):
        block((x+d*.19,.216,-.104),(.052,.133,.499),panel)
        rail([(x+d*.15,.15,.058),(x+d*.245,.125,-.045),(x+d*.29,.07,-.28)],.016,metal)
    block((side*1.09,.05,-.44),(.11,2,.53),trim)
    block((side*1.09,.405,.04),(.11,.75,.67),black)
    block((side*1.05,-.35,.308),(.25,2,.17),panel).rotation_euler.y=side*.65
    for y in (.045,-.71):
        block((side*1.05,y,.04),(.09,.072,.56),black).rotation_euler.x=.27
    block((side*.87,.515,-.19),(.372,.35,1.08),black)
    for row in range(5):
        z=.235-.142*row
        block((side*.873,.32,z),(.31,.064,.13),trim)
        for j in range(6):
            block((side*(.77+.036*j),.284,z+.026),(.015,.01,.006),black if (j*7+row*3+side)%5<3 else cyan if j%3 else orange)
            block((side*(.77+.036*j),.285,z-.015),(.012,.023,.022),black)
    for j in range(4):
        a=side*(.265+.023*j)
        rail([(a,.56,-.41),(a,.56,.17),(a+side*.09,.56,.302),(a+side*.21,.34,.35)],.009,black)
    block((x,-.29,.345),(.39,.047,.017),black)
    block((x,-.29,.334),(.28,.021,.006),strip)
    for j in range(9):
        block((x+.029*(j-4),-.69,-.39),(.016,.008,.01),cyan if j%4 else orange)
        block((side*.066,-.61+.028*j,-.301),(.015,.015,.011),black)
        block((side*.066,-.61+.028*j,-.295),(.008,.005,.003),cyan if j in [3,5,6] else metal)
    for j in range(2):
        block((side*.024,-.54+.069*j,-.299),(.033,.055,.018),black)
        block((side*.024,-.54+.069*j,-.285),(.021,.014,.018),metal)
    for j in range(4):
        block((x,-.69,-.43-.021*j),(.18-.02*j,.008,.008),blue)
b.ops.object.text_add(location=(.061,-.222,.012),rotation=(pi/2,0,.45))
alert=b.context.object
alert.parent=head
alert.data.body='NEW ORDERS'
alert.data.align_x='CENTER'
alert.data.align_y='CENTER'
alert.data.size=.014
alert.data.space_character=1.18
alert.data.materials.append(orange)
b.ops.object.camera_add()
cam=s.camera=b.context.object
cam.data.lens=44
cam.data.dof.use_dof=True
cam.data.dof.aperture_fstop=4.4
def ease(t):
    t=min(max(t,0),1)
    return t*t*(3-2*t)
for frame in (map(int,args[1:]) if len(args)>1 else range(1,193)):
    second=int(frame>96)
    f=frame-96*second
    t=f/96
    read=ease((frame-15)/10)-ease((frame-51)/9)
    ask=ease((frame-54)/20)-ease((frame-119)/26)
    reply=ease((frame-77)/22)-ease((frame-135)/23)
    head.rotation_euler=(.114*read+.013*sin(frame*.12),.026*ask,.71*ask+.045*read+.016*sin(frame*.09))
    copilot.rotation_euler=(.016*sin(frame*.104)+.07*ease((frame-151)/14),-.025*reply,-.74*reply-.017*sin(frame*.08))
    head.location.z=.002*sin(frame*.083)
    copilot.location.z=.002*sin(frame*.11)
    alert.hide_render=frame<12 or frame>58
    flash.energy=0 if alert.hide_render else 1.2+.63*sin(.53*f)
    # Stay forward of the crew for both angles to preserve screen direction.
    if not second:
        cam.location=(-.19-.16*t,-1.55+.14*t,-.064+.012*sin(t*4))
        target=Vector((-.035-.112*t,-.08,-.055))
        cam.data.lens=29+2*t
    else:
        cam.location=(.69-.13*t,-1.33+.12*t,-.032+.01*sin(t*3))
        target=Vector((.36+.05*t,-.1,-.036))
        cam.data.lens=39+6*t
    cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.dof.focus_distance=(Vector((seat if second else -seat,-.16,.02))-cam.location).dot(cam.rotation_euler.to_matrix()@Vector((0,0,-1)))
    s.render.filepath=str(out/f'{frame:04}.jpg')
    b.ops.render.render(write_still=True)
