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
for y in (.33,-.95):
    rail([(.47*cos(i*pi/84),y,.60*sin(i*pi/84)-.29) for i in range(85)],.022,black)
    rail([(.47*cos(i*pi/84),y-.021,.60*sin(i*pi/84)-.29) for i in range(85)],.003,metal)
block((0,.245,-.18),(.38,.15,.545),black)
block((0,-.86,-.48),(1,.13,.47),black)
sun=emit('Sun glint',(1,.91,.76),460)
b.ops.mesh.primitive_uv_sphere_add(radius=.043,location=(-1.65,-3.1,1.9))
b.context.object.data.materials.append(sun)
for side in (-1,1):
    block((side*.21,.24,-.29),(.105,.15,.51),black).rotation_euler.y=-side*.25
    rail([(side*.17,.16,-.05),(side*.32,.09,-.11),(side*.441,-.29,-.33)],.018,black)
    block((side*.52,.1,-.452),(.26,1.72,.31),black)
    rail([(side*.46,.38,-.28),(side*.46,-.96,-.28)],.032,black)
    rail([(side*.448,.38,-.251),(side*.448,-.96,-.251)],.005,metal)
    rail([(side*.165,.22,-.115),(side*.41,.26,-.24),(side*.46,.3,-.28)],.039,black)
    for j in range(9):
        block((side*.439,.34-.117*j,-.266),(.014,.018,.012),metal)
    for j in range(10):
        block((side*(.075+.027*j),-.78,-.27),(.012,.005,.007),blue if j%4 else orange)
    for j in range(5):
        block((side*.18,-.78,-.31-.016*j),(.138-.014*j,.003,.004),blue)
b.ops.object.text_add(location=(.061,-.222,.012),rotation=(pi/2,0,.45))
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
cam.data.lens=44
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
    head.rotation_euler=(.103*read+.009*sin(f*.12),side*(.027*look+.013*sin(f*.08)),side*(.26*look+.043*read+.018*sin(f*.09)))
    head.location.z=.002*sin(f*.083)
    alert.hide_render=second or f<12 or f>58
    flash.energy=0 if alert.hide_render else 1.2+.63*sin(.53*f)
    cam.location=(side*(.1-.08*t+.18*second),-1.46+.15*t-.055*second,-.045+.012*sin(t*4))
    target=Vector((side*.028,-.151,-.048+.011*t))
    cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.dof.focus_distance=(Vector((side*.052,-.16,.02))-cam.location).length
    s.render.filepath=str(out/f'{frame:04}.jpg')
    b.ops.render.render(write_still=True)
