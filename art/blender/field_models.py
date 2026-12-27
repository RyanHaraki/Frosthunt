"""Rebuild the six runtime GLBs with Blender 5.3 in background mode.
Use the existing arm rigs and pivots. All gun surfaces share one painted sheet.
Blender coordinates are metres, +Y forward, +Z up.
"""
from pathlib import Path
from math import sin,cos,tau
import bpy as b
import bmesh
from mathutils import Vector as V
root=Path(__file__).resolve().parents[2]
models=root/'Frosthunt/models'
verts,faces,coords=[],[],[]

def point(p):
    verts.append(V(p))
    return len(verts)-1

def face(indices,t,uv=((0,0),(1,0),(1,1),(0,1))):
    faces.append(indices)
    ox=(t%2)*256 if t<15 else 256+(t-15)*64
    oy=min(7,t//2)*64
    w=250 if t<15 else 58
    coords.append([((ox+3+x*w)/512,1-(oy+3+y*58)/512) for x,y in uv])

def body(name):
    o=b.data.objects[name]
    mesh=b.data.meshes.new(name+'Field')
    mesh.from_pydata([v-o.location for v in verts],[],faces)
    layer=mesh.uv_layers.new(name='Field')
    for poly,uv in zip(mesh.polygons,coords):
        for loop,pair in zip(poly.loop_indices,uv):
            layer.data[loop].uv=pair
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(finish)
    o.data=mesh
    verts.clear()
    faces.clear()
    coords.clear()

def lathe(rows,t=0,n=10,x=0,end=14,axis=None):
    # Each station is a depth, centre height, width radius and height radius.
    rings=[]
    uv=[(.5+.5*sin(i*tau/n),.5+.5*cos(i*tau/n)) for i in range(n)]
    for y,z,w,h in rows:
        ring=[]
        for i in range(n):
            u,v=w*sin(i*tau/n),-h*cos(i*tau/n)
            p=(x+u,y,z+v) if axis is None else axis(y,u,v)
            ring.append(point(p))
        rings.append(ring)
    for j in range(len(rows)-1):
        a,c=rings[j:j+2]
        start=rows[0][0]
        length=rows[-1][0]-start
        l,r=[(row[0]-start)/length for row in rows[j:j+2]]
        for i in range(n):
            k=(i+1)%n
            face((a[i],c[i],c[k],a[k]),t,[(l,i/n),(r,i/n),(r,(i+1)/n),(l,(i+1)/n)])
    face(rings[0],end,uv)
    face(rings[-1],end,uv)

def tube(y,Y,z,r,t=0,n=10,x=0,end=14):
    lathe([(y,z,r,r),(Y,z,r,r)],t,n,x,end)

def rod(a,c,r,t=0,n=6,end=14):
    a=V(a)
    along=V(c)-a
    u=along.orthogonal().normalized()*r
    v=u.cross(along).normalized()*r
    lathe([(0,0,1,1),(1,0,1,1)],t,n,end=end,axis=lambda y,i,j:a+y*along+u*i+v*j)

def slab(y,Y,z,w,h,side=14,top=12,cap=12,x=0,cut=0):
    # Only large silhouette bevels need a geometric edge.
    W,H=w/2,h/2
    if cut:
        profile=[(-W,H-cut),(-W+cut,H),(W-cut,H),(W,H-cut),(W,-H+cut),(W-cut,-H),(-W+cut,-H),(-W,-H+cut)]
        maps=[14,top,14,side,14,12,14,side]
    else:
        profile=[(-W,H),(W,H),(W,-H),(-W,-H)]
        maps=[top,side,12,side]
    rings=[[point((x+a,d,z+b_)) for a,b_ in profile] for d in (y,Y)]
    for i,t in enumerate(maps):
        k=(i+1)%len(profile)
        j,l=(k,i) if i==len(profile)-1 else (i,k)
        face((rings[0][j],rings[1][j],rings[1][l],rings[0][l]),t)
    for ring in rings:
        face(ring,cap,[(.5+a/w,.5-b_/h) for a,b_ in profile])

def guard():
    for a,c in [((0,.11,-.047),(0,.133,-.118)),((0,.133,-.118),(0,.234,-.118)),((0,.234,-.118),(0,.25,-.047)),((0,.16,-.05),(0,.184,-.097))]:
        rod(a,c,.006,0,5)

def rifle():
    # Walnut wrist and continuous fore-end cradle a round steel action.
    lathe([(-.45,-.06,.052,.096),(-.08,-.055,.056,.09),(.023,-.076,.039,.047),(.077,-.07,.039,.045),(.14,-.038,.052,.062),(.43,-.023,.054,.05),(.52,-.012,.052,.046),(.77,-.008,.044,.044),(.862,-.005,.039,.037)],1)
    slab(.119,.494,-.007,.088,.061,2,3,12,cut=.009)
    slab(.307,.434,-.074,.072,.059,9)
    guard()
    # Split bridge leaves the top of the magazine open during loading.
    tube(.095,.204,.026,.033,0,10,end=16)
    for side in [-1,1]:
        slab(.186,.431,.016,.019,.054,2,14,12,side*.031,.004)
    tube(.397,.513,.026,.038,0)
    tube(.507,1.225,.022,.021,0,8)
    tube(.822,.852,-.004,.042,0)
    tube(1.147,1.195,.022,.024,0,8)
    slab(.415,.482,.063,.077,.011)
    for side in [-1,1]:
        slab(.427,.458,.079,.026,.021,14,12,12,side*.024,.004)
    slab(1.147,1.198,.048,.026,.015)
    slab(1.16,1.188,.07,.009,.033,14,14,14)
    tube(1.159,1.169,.084,.0036,18,6,end=18)
    body('Rifle')
    lathe([(.039,.027,.024,.024),(.054,.027,.03,.03),(.091,.027,.03,.03),(.098,.027,.021,.021),(.405,.027,.021,.021)],4,10,end=16)
    rod((0,.184,.027),(.056,.181,.027),.013,0)
    rod((.055,.181,.027),(.095,.124,-.019),.01,4)
    lathe([(.098,-.019,.012,.012),(.117,-.019,.022,.022),(.135,-.019,.021,.021),(.15,-.019,.009,.009)],0,8,.096)
    body('Bolt')

def heavy():
    slab(-.27,.402,.002,.11,.126,8,3,14,cut=.013)
    slab(.393,.671,.007,.103,.094,7,13,14,cut=.007)
    body('Frame')
    slab(.198,.365,-.126,.091,.17,9,14,9,cut=.005)
    slab(.194,.369,-.209,.098,.017)
    body('Magazine')
    slab(-.004,.078,-.116,.075,.16,10,14,12,cut=.009)
    slab(-.038,.647,.069,.076,.021,14,13,12)
    tube(.642,1.36,.01,.026,0,8)
    for y,r in [(.65,.039),(1.31,.031)]:tube(y,y+.05,.01,r,0,8)
    slab(1.347,1.472,.01,.118,.074,7,12,12,cut=.009)
    for s in [-1,1]:
        tube(.575,1.065,-.042,.013,0,6,s*.066)
        slab(.574,.655,-.03,.037,.042,12,14,14,s*.058)
    # Scope bell, tube, mounting saddles, turrets and optical face.
    lathe([(-.012,.15,.069,.069),(.089,.15,.064,.064),(.17,.15,.035,.035),(.422,.15,.035,.035),(.544,.15,.067,.067),(.669,.15,.067,.067)],6,12,end=15)
    tube(.019,.074,.15,.068,5,12)
    tube(.559,.604,.15,.069,5,12)
    for y in [.186,.42]:
        slab(y-.025,y+.025,.106,.078,.058,12,14,12)
        tube(y-.022,y+.022,.15,.044,0)
    rod((0,.294,.176),(0,.294,.223),.033,5,10,16)
    rod((.026,.294,.15),(.076,.294,.15),.031,5,10,16)
    body('Receiver')
    slab(.172,.321,.013,.012,.032,14,14,12,.057)
    rod((.047,.203,.014),(.138,.203,.014),.016,5,8,16)
    body('Bolt')

def double():
    lathe([(-.38,-.062,.043,.087),(-.14,-.059,.05,.083),(.036,-.048,.036,.055),(.143,-.019,.035,.043),(.197,-.011,.052,.053),(.266,.004,.057,.049)],1)
    slab(.196,.401,.005,.117,.09,11,11,14,cut=.014)
    for s in [-1,1]:
        tube(.189,.344,.031,.023,0,8,.028*s,16)
        slab(.174,.234,.058,.013,.022,12,13,12,.025*s)
    slab(.146,.286,.051,.015,.014,14,10,12)
    guard()
    body('Lock')
    lathe([(.396,-.018,.045,.036),(.483,-.012,.054,.046),(.698,-.011,.051,.043),(.797,-.011,.04,.033),(.836,-.007,.019,.016)],1)
    for s in [-1,1]:
        lathe([(.345,.032,.031,.031),(.47,.032,.031,.031),(.51,.032,.027,.027),(1.184,.032,.026,.026)],0,10,.029*s,16)
    slab(.35,1.184,.054,.017,.019,14,13,14)
    tube(1.151,1.164,.068,.0046,18,6,end=18)
    body('Barrels')
    for s in [-1,1]:
        tube(.337,.404,.032,.021,18,8,.029*s,17)
        tube(.331,.345,.032,.023,17,8,.029*s,17)
        body('HullL' if s<0 else 'HullR')

for title,key,generate,scale in [('Rifle','carbine',rifle,.82),('Barrett','barrett',heavy,.84),('Double-Barrel','double',double,.80)]:
    b.ops.wm.open_mainfile(filepath=str(Path(__file__).parent/'Models-17'/(title+'.blend')))
    finish=b.data.materials.new('Field46')
    generate()
    objs=list(b.context.scene.objects)
    for o in objs:
        if o.name in ('Grip','Hand','LeftArm','RightArm'):
            mod=o.modifiers.new('Lean','DECIMATE')
            mod.ratio=.53 if o.name in ('Grip','Hand') else .23
        if finish not in o.data.materials.values():
            for m in o.data.materials:m.use_nodes=False
    def export(suffix):
        b.ops.export_scene.gltf(filepath=str(models/key/(key+suffix+'.glb')),export_apply=True,export_materials='EXPORT',export_yup=True,export_image_format='NONE')
    export('')
    for o in objs:
        if finish not in o.data.materials.values():
            b.data.objects.remove(o,do_unlink=True)
        else:
            o.location=o.location*scale+V((.108,.064,1.289))
            o.scale=V((scale,)*3)
    export('_held')
