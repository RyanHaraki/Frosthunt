"""Run from the repository root with blender -b -P art/flight/crew.py."""
from pathlib import Path
from math import sin,cos,pi,exp
import bpy as b
from mathutils import Vector

base=Path(__file__).resolve().parent
out=base.parents[1]/'Frosthunt/models/flight'
out.mkdir(exist_ok=True,parents=True)
b.ops.wm.read_factory_settings(use_empty=True)
D=b.data
def material(name,rgb):
    m=D.materials.new(name)
    m.diffuse_color=(*rgb,1)
    return m
shell=material('Graphite ceramic',(.275,.315,.337))
rubber=material('Rubber',(.059,.074,.08))
metal=material('Titanium',(.44,.49,.5))
mask=material('Moulded polymer',(.16,.185,.17))
web=material('Nylon',(.235,.224,.19))
def make(name,points,faces,mat):
    mesh=D.meshes.new(name)
    mesh.from_pydata(points,[],faces)
    mesh.update()
    ob=D.objects.new(name,mesh)
    b.context.collection.objects.link(ob)
    mesh.materials.append(mat)
    for poly in mesh.polygons: poly.use_smooth=True
    return ob

def grid(name,n,m,fn,mat):
    pts=[fn(i/n,j/m) for j in range(m+1) for i in range(n+1)]
    quads=[(a,a+1,a+n+2,a+n+1) for j in range(m) for i in range(n) for a in [j*(n+1)+i]]
    ob=make(name,pts,quads,mat)
    uv=ob.data.uv_layers.new()
    for loop in ob.data.loops:
        j,i=divmod(loop.vertex_index,n+1)
        uv.data[loop.index].uv=(i/n,j/m)
    return ob

def tube(name,points,r,mat):
    path=list(map(Vector,points))
    def point(u,v):
        i=round(v*(len(path)-1))
        t=(path[min(len(path)-1,i+1)]-path[max(0,i-1)]).normalized()
        a=t.cross(Vector((0,1,0)) if abs(t.y)<.95 else Vector((1,0,0))).normalized()
        return path[i]+r*(a*cos(u*2*pi)+t.cross(a)*sin(u*2*pi))
    grid(name,12,len(path)-1,point,mat)

def loft(name,rows,mat):
    def point(u,v):
        z,w,depth,y=rows[round(v*(len(rows)-1))]
        return w*sin(2*pi*u),y-depth*cos(2*pi*u),z
    ob=grid(name,64,len(rows)-1,point,mat)
    md=ob.modifiers.new('Form','SUBSURF')
    md.levels=1
    return ob

def cap(u,v):
    a=(u-.5)*2*pi
    low=-.68+1.03*exp(-abs(a/1.04)**6)
    lat=low+(pi/2-low)*v
    return (.167*sin(a)*cos(lat),.012-(.201+.016*exp(-10*v))*cos(a)*cos(lat),.202*sin(lat))
grid('Hardshell',100,28,cap,shell)
for z,r,mat in [(0,.009,rubber),(.06,.002,metal)]:
    tube('Rim',[cap(i/160,z) for i in range(161)],r,mat)
loft('Liner',[(-.21,.064,.086,0),(-.15,.125,.139,0),(.01,.154,.147,0),(.115,.132,.139,0),(.17,.02,.012,0)],rubber)
def glass(u,v):
    a=(u-.5)*2.42
    z=.012+(v-.5)*.133*(1-.45*abs(sin(a))**4)+.019*exp(-a*a*20)*(1-v)
    return (.164*sin(a),-.213*cos(a)+1.47*z*z,z)
grid('Glass',64,16,glass,rubber)
for h in (0,1):
    tube('Seal',[glass(i/80,h) for i in range(81)],.005,rubber)
def skin(u,v):
    x=(u-.5)*.29
    z=(v-.5)*(.132-.042*(abs(x)/.145)**3)+.009
    nose=.029*exp(-(x/.023)**2)*(.85-v)
    cheek=.01*exp(-((z+.014)/.023)**2)
    return x,-.174+3.9*x*x-nose-cheek,z
grid('Face',56,28,skin,mask)
for s in (-1,1):
    for r,x,m in [(.083,.149,rubber),(.069,.17,shell),(.053,.181,rubber),(.049,.185,shell),(.019,.19,metal)]:
        b.ops.mesh.primitive_cylinder_add(vertices=40,radius=r,depth=.019,location=(x*s,.003,-.026),rotation=(0,pi/2,0))
        ob=b.context.object
        ob.data.materials.append(m)
        md=ob.modifiers.new('Lip','BEVEL')
        md.width=.004
        md.segments=3
    for offset in (-.003,.003):
        tube('Brow tape',[(x,y-.001,z+.001) for i in range(33) for x,y,z in [cap(.5+s*(.087+offset-.033*i/32),.02+.9*i/32)]],.002,metal)
    for k in range(2):
        tube('Mask lock',[(s*.17,-.046,-.024-k*.039),(s*.141,-.121,-.062-k*.029),(s*.091,-.187,-.085-k*.029),(s*.054,-.217,-.091-k*.024)],.011,rubber)
        tube('Clip',[(s*.146,-.113,-.056-k*.03),(s*.127,-.143,-.07-k*.03)],.014,metal)
loft('Oxygen seal',[(-.177,.01,.012,-.154),(-.15,.085,.06,-.151),(-.08,.116,.066,-.145),(-.038,.085,.067,-.155),(-.011,.023,.039,-.18),(.011,.002,.008,-.2)],rubber)
loft('Oxygen mask',[(-.166,.02,.02,-.183),(-.15,.071,.064,-.177),(-.082,.102,.061,-.181),(-.047,.068,.048,-.19),(-.015,.023,.03,-.193),(.003,.005,.006,-.207)],mask)
for s in (-1,1):
    tube('Reinforcing rib',[(s*.014,-.221,-.024),(s*.031,-.233,-.06),(s*.061,-.227,-.088),(s*.048,-.226,-.129)],.004,rubber)
for k in range(9):
    x=.028-.00055*(k-4)**2
    tube('Intake',[(-x,-.241,-.068-.006*k),(0,-.245,-.068-.006*k),(x,-.241,-.068-.006*k)],.002,rubber)
def hose(u,v):
    a=u*2*pi
    r=.028+.002*cos(2*pi*v*34)
    return .091*v*v+r*cos(a),-.206-.074*sin(2.2*v)+r*sin(a),-.131-.365*v
grid('Air line',24,170,hose,rubber)
loft('Coupling',[(-.191,.03,.034,-.228),(-.186,.037,.037,-.225),(-.152,.04,.037,-.213),(-.131,.03,.033,-.2)],shell)
groups={o.name:('Glass' if o.name=='Glass' else 'Face' if o.name=='Face' else 'Helmet') for o in b.context.scene.objects}
suit={}
exec((base/"suit.py").read_text(),suit)
suit["build_suit"]()
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(base/'Crew.blend'))
b.ops.object.select_all(action='SELECT')
b.ops.object.convert(target='MESH')
for group in ['Helmet','Face','Glass','Suit']:
    b.ops.object.select_all(action='DESELECT')
    for obj in list(b.context.scene.objects):
        if obj.type!='MESH' or groups.get(obj.name,'Suit')!=group:continue
        b.context.view_layer.objects.active=obj
        obj.select_set(True)
    b.ops.object.join()
    ob=b.context.object
    ob.name=group
    groups[ob.name]=group
    b.ops.object.transform_apply(location=True,rotation=True,scale=True)
    me=ob.data
    attr=me.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='CORNER')
    for face in me.polygons:
        color=me.materials[face.material_index].diffuse_color
        for i in face.loop_indices:attr.data[i].color=(*color[:3],1)
    me.materials.clear()
    me.color_attributes.active_color=attr
b.ops.export_scene.gltf(filepath=str(out/'crew.glb'),export_vertex_color='ACTIVE',export_materials='NONE',export_yup=True)
