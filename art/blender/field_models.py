"""Rebuild the runtime GLBs with Blender 5.3 in background mode.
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
    # Solid standing breech with a steel shoulder over the walnut wrist.
    slab(.181,.344,.031,.118,.062,11,0,12,cut=.012)
    for s in [-1,1]:
        slab(.178,.228,.062,.013,.013,12,13,12,.025*s,cut=.003)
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

def irons(rear,front,height,deck,dot=18):
    # Top of the front post aligns to the aiming axis, clear of rear blades.
    slab(rear,rear+.036,height-.018,.063,.012,12,13)
    for s in (-1,1):
        slab(rear,rear+.03,height-.006,.019,.023,14,12,12,.02*s,.003)
    slab(front,front+.024,(deck+height)/2,.008,height-deck,14,14,14)
    tube(front-.002,front+.003,height-.004,.0028,dot,6,end=dot)

def fit_pistol_glove():
    # The source rifle glove curls around a narrower grip. Move its separate
    # finger and knuckle islands around the front strap of the pistol.
    glove=b.data.objects['Grip'].data
    bm=bmesh.new()
    bm.from_mesh(glove)
    pending=set(bm.verts)
    while pending:
        group=[pending.pop()]
        for vert in group:
            for edge in vert.link_edges:
                other=edge.other_vert(vert)
                if other in pending:
                    pending.remove(other)
                    group.append(other)
        if min(v.co.y for v in group)<-.012:
            continue
        index=max(v.co.z for v in group)>.02
        for vert in group:
            co=vert.co
            curl=max(0,min(1,(.097-co.x)/.063))
            if index:
                co.y+=.01+curl*.072
            else:
                co.y+=.007+curl*.042-.022*max(0,1-co.x/.024)
            co.x-=.023*curl
            co.z-=.009 if index else .042
    bm.to_mesh(glove)
    bm.free()

def pistol():
    fit_pistol_glove()
    # Slim full-length steel slide over a checkered grip.
    # Taper the backstrap into the palm. Keep the magazine inside the socket.
    slab(-.032,.079,-.099,.061,.165,10,12,10,cut=.009)
    slab(-.035,.278,-.013,.071,.03,2,14,14,cut=.006)
    for a,c in [((0,.074,-.024),(0,.09,-.091)),((0,.09,-.091),(0,.177,-.09)),((0,.177,-.09),(0,.202,-.028)),((0,.102,-.024),(0,.126,-.071))]:
        rod(a,c,.006,0,5)
    body('Frame')
    slab(-.023,.069,-.117,.044,.134,9,14,12,cut=.004)
    slab(-.035,.082,-.19,.063,.017,0,14,12,cut=.004)
    body('Magazine')
    tube(.092,.364,.031,.023,4,10,end=16)
    tube(.331,.362,.031,.025,0,10,end=16)
    tube(.353,.367,.031,.016,12,8,end=12)
    tube(.239,.326,.003,.013,4,8)
    body('Receiver')
    slab(-.036,.344,.03,.074,.055,2,14,12,cut=.01)
    # Side serrations do not cross the slide bevel or the sight base.
    for side in (-1,1):
        slab(-.029,.031,.03,.004,.032,9,13,16,.037*side)
    slab(.084,.18,.057,.042,.005,14,4,12)
    tube(-.044,-.031,.03,.014,4,8,end=16)
    irons(-.018,.304,.074,.055)
    body('Bolt')

def thompson():
    # Blued slab receiver, timber furniture and vertical steel box magazine.
    lathe([(-.435,-.08,.052,.092),(-.38,-.069,.051,.087),(-.146,-.043,.044,.067),(-.063,-.055,.038,.047),(.071,-.041,.033,.044)],1,8)
    slab(-.437,-.412,-.08,.095,.18,14,14,12,cut=.013)
    slab(-.009,.095,-.117,.069,.162,10,1,1,cut=.012)
    slab(-.126,.383,-.03,.083,.061,2,14,14,cut=.006)
    guard()
    body('Frame')
    slab(.236,.336,-.184,.069,.294,9,14,9,cut=.006)
    slab(.233,.34,-.332,.075,.018,14,14,12)
    body('Magazine')
    slab(-.136,.466,.026,.089,.075,8,3,12,cut=.008)
    tube(.431,.98,.02,.024,0,8,end=16)
    tube(.452,.681,.02,.031,5,10)
    tube(.913,.983,.02,.032,0,8,end=16)
    lathe([(.395,-.029,.03,.026),(.427,-.03,.049,.044),(.613,-.029,.051,.042),(.719,-.017,.04,.033),(.742,-.011,.033,.026)],1,10)
    slab(-.112,.03,.065,.064,.009,14,13)
    irons(.0,.922,.091,.042)
    for side in [-1,1]:
        slab(-.101,-.016,.082,.006,.034,14,14,12,side*.029)
    body('Receiver')
    slab(.114,.287,.021,.011,.037,4,4,14,.045)
    rod((.043,.178,.026),(.111,.178,.026),.012,4)
    rod((.082,.178,.026),(.124,.178,.026),.02,5,8,16)
    body('Bolt')

def plasma():
    # Compact field projector with one hollow induction collar. +Y is downrange.
    lathe([(-.051,-.062,.025,.08),(.015,-.07,.046,.107),
           (.084,-.056,.04,.093),(.111,-.032,.029,.048)],2,8,end=4)
    rod((0,.101,-.012),(0,.116,-.051),.009,3)
    body('Frame')
    lathe([(-.05,-.161,.031,.031),(.024,-.156,.052,.044),
           (.092,-.146,.04,.028)],3,8,end=4)
    body('Magazine')
    # Broad shell tapers into the collar's foot.
    lathe([(-.047,.018,.052,.036),(.021,.015,.081,.06),
           (.129,.008,.086,.063),(.247,-.004,.065,.049),
           (.355,-.002,.047,.036),(.399,.006,.032,.029)],0,10,end=2)
    # Each tuple defines axial position, radius and finish of the next band.
    profile=[(.308,.095,3),(.323,.111,1),(.376,.111,3),
             (.393,.095,2),(.393,.078,5),(.374,.072,2),
             (.334,.072,5),(.315,.074,2),(.308,.079,1)]
    n=12
    rings=[]
    for depth,radius,_ in profile:
        rings.append([point((radius*sin(tau*i/n),depth,.126-radius*cos(tau*i/n))) for i in range(n)])
    for j,(_,_,skin) in enumerate(profile):
        a,c=rings[j],rings[(j+1)%len(profile)]
        for i in range(n):
            k=(i+1)%n
            t=5 if j==8 and i in (0,5,8) else skin
            face((a[i],c[i],c[k],a[k]),t)
    body('Receiver')
    lathe([(-.049,.038,.024,.018),(.018,.054,.042,.027),
           (.142,.048,.037,.026),(.248,.025,.018,.014)],2,8,end=4)
    body('Bolt')

# Optionally supply weapon keys after -- to regenerate selected models.
import sys
selection=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
for title,key,generate,scale in [
        ('Rifle','carbine',rifle,.82),('Barrett','barrett',heavy,.84),('Double-Barrel','double',double,.80),
        ('Barrett','pistol',pistol,.65),('Barrett','thompson',thompson,.79),('Barrett','plasma',plasma,.77)]:
    if selection and key not in selection:continue
    (models/key).mkdir(exist_ok=True)
    b.ops.wm.open_mainfile(filepath=str(Path(__file__).parent/'Models-17'/(title+'.blend')))
    finish=b.data.materials.new('Manta56' if key=='plasma' else 'Field46')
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
        if finish not in o.data.materials.values() or o.name in ("HullL","HullR"):
            b.data.objects.remove(o,do_unlink=True)
        else:
            o.location=o.location*scale+V((.108,.064,1.289))
            o.scale=V((scale,)*3)
    export('_held')
