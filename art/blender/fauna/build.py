"""Run in Blender 5. Axes in metres, Y up, -Z forward. Poses live in fauna.gd."""
import bpy, math, numpy as np
from pathlib import Path
from mathutils import Vector as V
from math import sin,cos,tau
src=Path(__file__).resolve().parent
out=src.parents[2]/'Frosthunt/models/fauna'
bpy.ops.wm.read_factory_settings(use_empty=True)
exec((src/'pigment.py').read_text())
def surface(name):
    mat=bpy.data.materials.new(name+' hide')
    mat.use_nodes=True
    tex=mat.node_tree.nodes.new('ShaderNodeTexImage')
    image=bpy.data.images.new(name+'Hide',512,512)
    rgb=pigment(name)
    image.pixels=np.dstack([rgb,np.ones((512,512))]).astype('f').ravel()
    image.pack()
    tex.image=image
    bs=mat.node_tree.nodes['Principled BSDF']
    bs.inputs['Roughness'].default_value=1.
    mat.node_tree.links.new(tex.outputs[0],bs.inputs[0])
    return mat
def xyz(p):return (p[0],-p[2],p[1])
def bone(name,p,parent='Body'):
    b=rig.data.edit_bones.new(name)
    b.head=xyz(p)
    b.tail=b.head+V((0,0,.07))
    if parent:b.parent=rig.data.edit_bones[parent]
    return name
def start(name):
    global rig,verts,faces,groups,cols,coords,mat
    coords={}
    mat=surface(name)
    verts,faces,groups,cols=[],[],{},[]
    rig=bpy.data.objects.new(name,bpy.data.armatures.new(name))
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    bone('Body',(0,0,0),None)
def vertex(p,b,c):
    groups.setdefault(b,[]).append(len(verts))
    verts.append(xyz(p))
    cols.append(tuple((int(c[i:i+2],16)/255)**1.35 for i in (0,2,4))+(1,))
    return len(verts)-1
def join(rings):
    for a,b in zip(rings,rings[1:]):
        for i in range(len(a)):faces.append([a[i-1],a[i],b[i],b[i-1]])
    faces.extend([rings[0][::-1],rings[-1]])
def loft(rows,n=12):
    # Mirror the longitudinal UV unwrap along the belly and spine.
    rings=[]
    for z,y,w,h,b in rows:
        row=[]
        for k in range(n):
            a=k*tau/n
            idx=vertex((w*cos(a),y+h*sin(a),z),b,'ffffff')
            coords[idx]=(.02+.96*(z-rows[0][0])/(rows[-1][0]-rows[0][0]),.68+.30*sin(a))
            row.append(idx)
        rings.append(row)
    join(rings)
def limb(b,p,q,r,t,c,n=6):
    d=(V(q)-V(p)).normalized()
    u=d.orthogonal().normalized()
    v=d.cross(u)
    join([[vertex(V(pt)+(u*cos(i*tau/n)+v*sin(i*tau/n))*radius,b,c) for i in range(n)] for pt,radius in [(p,r),(q,t)]])
def oval(b,p,size,c,n=8):
    join([[vertex(V(p)+V((size[0]*cos(a*tau/n)*cos(t),size[1]*sin(a*tau/n)*cos(t),size[2]*sin(t))),b,c) for a in range(n)] for t in [-1.46,-.72,0,.72,1.46]])
def membrane(b,pts,c):
    ids=[vertex(pt,b,c) for pt in pts]
    faces.append(ids)
def eye(b,p,r):
    # Recessed orbital rim, amber iris and narrow pupil.
    for s in [-1,1]:
        for dx,w,h,c in [(0,1.33,1.18,'31251b'),(.19,1.,.86,'b98a45'),(.36,.7,.54,'16120e'),(.56,.155,.15,'fff2cc')]:
            oval(b,(s*(p[0]+r*dx),p[1]+(.24*r if dx>.5 else 0),p[2]),(.27*r,h*r,w*r),c,7)
def sail(b,s,rows):
    # Chordwise rows follow the changing wing sweep and carry the vein UVs.
    last=None
    for x,y,front,rear in rows:
        row=[]
        for k in range(3):
            idx=vertex((s*x,y+.08*(rear-front)*(k==1),front+(rear-front)*k/2),b,'ffffff')
            coords[idx]=(.02+.96*x/rows[-1][0],.178+.083*k)
            row.append(idx)
        if last:
            for i in [0,1]:
                quad=[last[i],row[i],row[i+1],last[i+1]]
                faces.append(quad if s<0 else quad[::-1])
        last=row
def finish():
    bpy.ops.object.mode_set(mode='OBJECT')
    m=bpy.data.meshes.new('Skin')
    m.from_pydata(verts,[],faces)
    m.materials.append(mat)
    color=m.color_attributes.new(name='Paint',type='FLOAT_COLOR',domain='POINT')
    for d,c in zip(color.data,cols):d.color=c
    m.color_attributes.active_color=color
    uv=m.uv_layers.new()
    for poly in m.polygons:
        poly.use_smooth=True
        # Use separate UV corners at the transition from haunch to shin.
        mapped=all(i in coords for i in poly.vertices)
        for index in poly.loop_indices:
            i=m.loops[index].vertex_index
            x,y,z=verts[i]
            uv.data[index].uv=coords[i] if mapped else (.48-y*.62+x*.31,.082+z*.14+x*.035)
    assert not m.validate(),rig.name
    ob=bpy.data.objects.new('Skin',m)
    bpy.context.collection.objects.link(ob)
    ob.parent=rig
    for b,ids in groups.items():ob.vertex_groups.new(name=b).add(ids,1.,'REPLACE')
    ob.modifiers.new('Bones','ARMATURE').object=rig
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(out/(rig.name+'.glb')),use_selection=True,export_animations=False,export_vertex_color='ACTIVE',export_yup=True)
    rig.location.x=len(bpy.data.armatures)*2
    print(rig.name,len(m.loop_triangles))
B='Body'
start('Runner')
N=bone('Neck',(0,.035,-.15))
H=bone('Head',(0,.206,-.324),N)
T=bone('Tail',(0,.02,.15))
U=bone('Tip',(0,.048,.52),T)
loft([(-.54,.194,.019,.012,H),(-.513,.201,.041,.025,H),(-.467,.213,.048,.031,H),
      (-.416,.226,.071,.061,H),(-.369,.229,.076,.069,H),(-.327,.21,.055,.054,H),
      (-.284,.155,.048,.065,N),(-.234,.087,.061,.084,N),(-.182,.026,.087,.111,N),
      (-.12,.005,.124,.14,B),(-.038,0,.153,.157,B),(.054,.015,.154,.165,B),
      (.14,.026,.129,.13,B),(.224,.038,.088,.083,T),(.32,.049,.064,.055,T),
      (.49,.063,.042,.035,T),(.64,.068,.025,.02,U),(.87,.052,.003,.004,U)])
eye(H,(.071,.24,-.412),.012)
for s in (-1,1):
    # Naris and a fine crease beneath the beak.
    oval(H,(s*.046,.212,-.476),(.003,.0038,.006),'241b13',5)
    limb(H,(s*.037,.191,-.515),(s*.049,.201,-.464),.0015,.002,'281c15',4)
    limb(H,(s*.049,.201,-.464),(s*.064,.196,-.42),.002,.001,'281c15',4)
    hip=(.09*s,.015,.05)
    knee=(.11*s,-.116,-.054)
    ankle=(.11*s,-.27,.058)
    L=bone('Hip'+str(s),hip)
    K=bone('Knee'+str(s),knee,L)
    F=bone('Foot'+str(s),ankle,K)
    # One continuous haunch, calf and hock, with distinct tendons.
    rings=[]
    for y,z,w,d,b,c in [(.115,.055,.027,.036,L,'866749'),(.055,.046,.072,.103,L,'ac8659'),
            (-.024,.018,.084,.099,L,'bd9466'),(-.087,-.028,.061,.071,L,'c5a171'),
            (-.127,-.051,.041,.039,K,'99734d'),(-.17,-.003,.042,.046,K,'b59566'),
            (-.241,.052,.023,.022,K,'8e7655'),(-.276,.058,.019,.022,F,'766043'),
            (-.305,.042,.015,.015,F,'917959'),(-.391,-.001,.012,.013,F,'816747'),
            (-.408,-.013,.019,.024,F,'68513a')]:
        rings.append([vertex((s*.106+w*cos(i*tau/8),y,z+d*sin(i*tau/8)),b,c) for i in range(8)])
    # Wrap the upper leg in flank pigment, preserving the bars over the hips.
    for level,row in enumerate(rings[:6]):
        for idx in row:
            x,y,z=verts[idx]
            coords[idx]=(.02+.96*(.54-y)/1.41,.38+.60*(.79-level*.088))
            cols[idx]=(1.,1.,1.,1.)
    join(rings)
    foot=(.106*s,-.405,-.006)
    for i in [-1,0,1]:
        toe=(.106*s+i*.037,-.413,-.107+.029*abs(i))
        limb(F,foot,toe,.014,.007,'917654')
        limb(F,toe,V(toe)+V((i*.01,-.005,-.022)),.007,.001,'42372a',4)
    limb(B,(s*.072,.02,-.156),(s*.101,-.084,-.13),.031,.018,'dfb886')
    limb(B,(s*.101,-.084,-.13),(s*.103,-.132,-.213),.019,.011,'e6cb9b')
    for j in [-1,0,1]:limb(B,(s*.103,-.132,-.213),(s*(.103+j*.009),-.161,-.241+j*.006),.006,.002,'766343',4)
finish()
start('Frog')
H=bone('Head',(0,0,-.04))
loft([(-.16,.006,.024,.012,H),(-.135,.01,.077,.035,H),(-.095,.013,.103,.058,H),
      (-.056,.003,.108,.063,H),(.005,-.006,.104,.074,B),(.069,-.003,.095,.062,B),
      (.12,-.022,.057,.048,B),(.149,-.038,.019,.019,B)])
eye(H,(.083,.05,-.092),.016)
for s in [-1,1]:
    J=bone('Leg'+str(s),(s*.069,0,.07))
    oval(H,(s*.064,.043,-.088),(.026,.028,.041),'766b3b')
    base=len(verts)
    oval(J,(s*.097,-.021,.069),(.049,.048,.095),'f4edcf')
    for i in range(base,len(verts)):
        x,y,z=verts[i]
        coords[i]=(.68-y*1.6,.68+z*3.5)
    limb(J,(s*.131,-.029,.012),(s*.113,-.078,.167),.028,.013,'c7b477')
    limb(J,(s*.113,-.078,.167),(s*.157,-.086,.084),.014,.01,'9d8350')
    limb(B,(s*.075,-.006,-.058),(s*.144,-.041,-.022),.027,.018,'95814c')
    limb(B,(s*.144,-.041,-.022),(s*.132,-.088,-.095),.018,.01,'a89564')
    for j in [-1,0,1]:
        limb(B,(s*.132,-.088,-.095),(s*(.132+j*.027),-.097,-.14+.01*j),.007,.002,'b09860')
        limb(J,(s*.157,-.086,.084),(s*(.161+j*.023),-.097,.025+.014*j),.007,.003,'8a7349')
finish()
start('Fish')
T=bone('Tail',(0,0,.045))
U=bone('Tip',(0,0,.23),T)
loft([(-.345,0,.013,.009,B),(-.235,.008,.037,.034,B),(-.184,.012,.057,.065,B),
      (-.11,0,.068,.085,B),(.045,.005,.063,.076,T),(.14,.008,.046,.053,T),
      (.23,.009,.024,.026,U),(.27,.006,.009,.04,U),(.34,.026,.003,.074,U)])
eye(B,(.055,.023,-.19),.011)
membrane(T,[(0,.052,.078),(0,.112,.155),(0,.097,.192),(0,.038,.21)],'987b4b')
membrane(T,[(0,-.043,.116),(0,-.081,.197),(0,-.016,.22)],'a08552')
for s in [-1,1]:
    membrane(B,[(s*.05,-.02,-.13),(s*.13,-.065,-.015),(s*.054,-.03,-.04)],'b19b65')
finish()
start('Glider')
H=bone('Head',(0,.044,-.16))
loft([(-.51,.032,.003,.003,H),(-.375,.052,.023,.019,H),(-.287,.072,.036,.038,H),
      (-.233,.083,.052,.059,H),(-.182,.079,.054,.061,H),(-.145,.05,.042,.052,H),
      (-.09,.009,.068,.078,B),(.015,0,.084,.093,B),(.127,-.01,.054,.052,B),(.204,-.012,.014,.015,B)])
eye(H,(.052,.094,-.218),.011)
limb(H,(0,.111,-.204),(0,.172,-.067),.032,.004,'904929')
for s in [-1,1]:
    W=bone('Wing'+str(s),(s*.048,0,0))
    rows=[(.03,0,-.043,.177),(.14,.026,-.049,.147),(.25,.037,-.087,.1),
          (.347,.052,-.129,.075),(.461,.058,-.088,.069),(.62,.045,-.009,.075),
          (.744,.038,.068,.096),(.81,.046,.12,.124)]
    sail(W,s,rows)
    for a,b in zip(rows,rows[1:]):
        limb(W,(s*a[0],a[1],a[2]),(s*b[0],b[1],b[2]),.027-.03*a[0],.027-.03*b[0],'765037')
    limb(B,(s*.044,0,.075),(s*.099,-.04,.232),.018,.007,'72583d')
finish()
start('Skimmer')
loft([(-.091,.003,.008,.008,B),(-.069,.005,.032,.022,B),(-.045,0,.018,.018,B),
      (-.024,0,.026,.031,B),(.015,.002,.027,.03,B),(.05,.003,.012,.014,B),(.24,.002,.006,.007,B)],8)
for s in [-1,1]:
    oval(B,(s*.018,.009,-.071),(.021,.021,.019),'496457')
    W=bone('Wing'+str(s),(s*.014,0,0))
    for z in [-.036,.014]:
        sail(W,s,[(.008,.002,z,z+.008),(.082,.017,z-.008,z+.037),(.154,.022,z-.006,z+.046),(.199,.024,z+.006,z+.035),(.217,.02,z+.023,z+.026)])
    for i in range(3):limb(B,(s*.01,-.01,-.03+i*.022),(s*.035,-.048,-.05+i*.037),.003,.001,'372f24',4)
for j in range(8):
    z=.057+j*.023
    limb(B,(0,.002,z),(0,.002,z+.006),.014-j*.00084,.013-j*.00084,'241e15',7)
finish()
bpy.ops.wm.save_as_mainfile(filepath=str(src/'Wildlife.blend'),compress=True)
