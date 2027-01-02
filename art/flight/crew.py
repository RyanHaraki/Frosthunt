"""Run from the repository root with blender -b -P art/flight/crew.py."""
from pathlib import Path
from math import sin,cos,pi,exp
import bpy as b
from mathutils import Vector

base=Path(__file__).resolve().parent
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
for z,r,mat in [(0,.009,rubber),(.06,.002,rubber)]:
    tube('Rim',[cap(i/160,z) for i in range(161)],r,mat)
loft('Liner',[(-.21,.064,.086,0),(-.15,.125,.139,0),(.01,.154,.147,0),(.115,.132,.139,0),(.17,.02,.012,0)],rubber)
# A single smoked shield wraps around both temple pivots.
def fitting(name,center,axis,radius,length,mat,sides=36):
    b.ops.mesh.primitive_cylinder_add(vertices=sides,radius=radius,depth=length,location=center)
    ob=b.context.object
    ob.name=name
    ob.rotation_euler=Vector(axis).to_track_quat('Z','Y').to_euler()
    ob.data.materials.append(mat)
    md=ob.modifiers.new('Turned edge','BEVEL')
    md.width=min(radius*.12,length*.21)
    md.segments=3
    md.harden_normals=True

def fastener(center,axis,r):
    n=Vector(axis).normalized()
    fitting('Captive screw',center,n,r,r*.55,metal,20)
    fitting('Hex recess',Vector(center)+n*(r*.27),n,r*.47,r*.09,rubber,6)

def band(name,path,width,depth,mat):
    # Flatten the strap against the cheek and round its woven edges.
    path=list(map(Vector,path))
    def section(u,v):
        i=round(v*(len(path)-1))
        t=(path[min(i+1,len(path)-1)]-path[max(i-1,0)]).normalized()
        n=t.cross(Vector((0,0,1))).normalized()
        w=t.cross(n)
        def flat(c): return (1 if c>=0 else -1)*abs(c)**.34
        return path[i]+n*(depth*.5*flat(cos(2*pi*u)))+w*(width*.5*flat(sin(2*pi*u)))
    grid(name,16,len(path)-1,section,mat)

def glass(u,v):
    a=(u-.5)*2.83
    edge=sin(a)**4
    bottom=-.078+.038*edge+.078*exp(-(a/.39)**2)
    top=.146-.089*edge
    z=bottom+(top-bottom)*v
    return (.181*sin(a)*(1-2.7*z*z),-.222*cos(a)+1.83*z*z-.008,z)
grid('Glass',112,48,glass,rubber)
for h in (0,1):
    tube('Seal',[glass(i/112,h) for i in range(113)],.004,rubber)
    tube('Hinge',[glass(h,i/32) for i in range(33)],.009,metal)
for s in (-1,1):
    # Low-profile ear cups with a separate bayonet receiver.
    for x,r,d,m in [(.148,.077,.026,rubber),(.165,.069,.022,shell),(.177,.055,.009,mask)]:
        fitting('Ear cup',(s*x,.006,-.027),(s,0,0),r,d,m,48)
        b.context.object.scale.y=.81
    for y,z in [(.006,.016),(.036,-.049),(-.023,-.049)]:
        fastener((s*.182,y,z),(s,0,0),.0045)
    for offset in (-.003,.003):
        tube('Brow tape',[(x,y-.001,z+.001) for i in range(33) for x,y,z in [cap(.5+s*(.087+offset-.033*i/32),.02+.9*i/32)]],.002,metal)
    origin=Vector((s*.177,-.034,-.042))
    axis=Vector((-s*.32,-.91,-.27)).normalized()
    fitting('Bayonet receiver',origin+.022*axis,axis,.021,.085,shell,8)
    fitting('Ratchet stem',origin+.078*axis,axis,.013,.042,rubber)
    for i in range(5):
        fitting('Lock ring',origin+(.063+.006*i)*axis,axis,.016,.003,metal if i==0 else mask)
    anchor=origin+.096*axis
    fitting('Harness pivot',anchor,(s,.0,0),.022,.021,mask)
    fastener(anchor+Vector((s*.011,0,0)),(s,0,0),.007)
    for k in range(2):
        path=[anchor,(s*.127,-.15,-.069-.024*k),(s*.103,-.176,-.071-.034*k),
              (s*.081,-.205,-.076-.042*k),(s*.054,-.223,-.081-.042*k)]
        band('Mask harness',path,.018,.006,web)
        band('Slide adjuster',[path[1],Vector(path[1]).lerp(Vector(path[2]),.54)],.022,.009,metal)
        fastener((s*.061,-.222,-.081-.041*k),(s*.58,-.81,0),.005)
loft('Oxygen seal',[(-.177,.01,.012,-.154),(-.15,.085,.06,-.151),(-.08,.116,.066,-.145),(-.038,.085,.067,-.155),(-.011,.023,.039,-.18),(.011,.002,.008,-.2)],rubber)
loft('Oxygen mask',[(-.166,.02,.02,-.183),(-.15,.071,.064,-.177),(-.082,.102,.061,-.181),(-.047,.068,.048,-.19),(-.015,.023,.03,-.193),(.003,.005,.006,-.207)],mask)
# The exhalation valve vents through the annular gap below its cover.
front=(0,-1,0)
for name,y,r,d,m in [
    ('Valve seat',-.237,.037,.017,mask),
    ('Valve gasket',-.246,.032,.005,rubber),
    ('Retaining ring',-.249,.031,.003,metal),
    ('Vent recess',-.252,.029,.005,rubber),
    ('Diaphragm cover',-.255,.022,.008,mask),
    ('Valve hub',-.259,.009,.003,shell)]:
    fitting(name,(0,y,-.091),front,r,d,m,48)
for i in range(6):
    a=i*pi/3
    tube('Vent support',[(r*cos(a),-.254,-.091+r*sin(a)) for r in (.02,.029)],.0016,mask)
fastener((0,-.261,-.091),front,.004)
def hose(u,v):
    a=u*2*pi
    r=.028+.002*cos(2*pi*v*34)
    return .091*v*v+r*cos(a),-.206-.074*sin(2.2*v)+r*sin(a),-.131-.365*v
grid('Air line',24,170,hose,rubber)
loft('Coupling',[(-.191,.03,.034,-.228),(-.186,.037,.037,-.225),(-.152,.04,.037,-.213),(-.131,.03,.033,-.2)],shell)
suit={}
exec((base/"suit.py").read_text(),suit)
suit["build_suit"]()
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(base/'Crew.blend'))
