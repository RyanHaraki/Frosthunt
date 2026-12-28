"""Run in Blender 5. Axes in metres, Y up, -Z forward. Poses live in fauna.gd."""
import bpy, math, numpy as np
from pathlib import Path
from mathutils import Vector as V
from math import sin,cos,tau
src=Path(__file__).resolve().parent
out=src.parents[2]/'Frosthunt/models/fauna'
bpy.ops.wm.read_factory_settings(use_empty=True)
# Mottled pigment, with a lighter undersurface painted into the vertices.
mat=bpy.data.materials.new("Hide")
mat.use_nodes=True
tex=mat.node_tree.nodes.new('ShaderNodeTexImage')
image=bpy.data.images.new("Freckles",128,128)
rng=np.random.default_rng(94)
grain=np.zeros((128,128))
for n,amount in [(8,.09),(32,.085),(128,.07)]:
    g=rng.normal(size=(n,n)).repeat(128//n,0).repeat(128//n,1)
    for _ in range(128//n):g=(g*2+sum(np.roll(g,s,a) for s in [-1,1] for a in [0,1]))/6
    grain+=g*amount
rgb=np.clip(.85+grain,.38,1)
image.pixels=np.stack([rgb,rgb,rgb,np.ones_like(rgb)],axis=2).astype('f').ravel()
image.pack()
tex.image=image
bs=mat.node_tree.nodes['Principled BSDF']
bs.inputs['Roughness'].default_value=1.
mat.node_tree.links.new(tex.outputs[0],bs.inputs[0])
def xyz(p):return (p[0],-p[2],p[1])
def bone(name,p,parent='Body'):
    b=rig.data.edit_bones.new(name)
    b.head=xyz(p)
    b.tail=b.head+V((0,0,.07))
    if parent:b.parent=rig.data.edit_bones[parent]
    return name
def start(name):
    global rig,verts,faces,groups,cols
    verts,faces,groups,cols=[],[],{},[]
    rig=bpy.data.objects.new(name,bpy.data.armatures.new(name))
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    bone('Body',(0,0,0),None)
def vertex(p,b,c):
    groups.setdefault(b,[]).append(len(verts))
    verts.append(xyz(p))
    cols.append(tuple((int(c[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,))
    return len(verts)-1
def join(rings):
    for a,b in zip(rings,rings[1:]):
        for i in range(len(a)):faces.append([a[i-1],a[i],b[i],b[i-1]])
    faces.extend([rings[0][::-1],rings[-1]])
def loft(rows,colors,n=10):
    rings=[]
    for i,(z,y,w,h,b) in enumerate(rows):
        row=[]
        for k in range(n):
            a=k*tau/n
            c=colors[0 if sin(a)>.4 else 1 if sin(a)>-.38 else 2]
            if len(colors)>3 and i%2 and sin(a)>.05:c=colors[3]
            row.append(vertex((w*cos(a),y+h*sin(a),z),b,c))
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
def eye(b,p,r,c='fac24a'):
    for s in [-1,1]:
        for f,delta,tint in [(1,0,c),(.63,.52,'130f09'),(.18,1.07,'fff4d4')]:
            oval(b,(s*(p[0]+r*delta),p[1]+(.3*r if f<.2 else 0),p[2]),(r*f,)*3,tint,6)
def finish():
    bpy.ops.object.mode_set(mode='OBJECT')
    m=bpy.data.meshes.new('Skin')
    m.from_pydata(verts,[],faces)
    m.materials.append(mat)
    color=m.color_attributes.new(name='Paint',type='FLOAT_COLOR',domain='POINT')
    for d,c in zip(color.data,cols):d.color=c
    m.color_attributes.active_color=color
    uv=m.uv_layers.new()
    for loop in m.loops:
        x,y,z=verts[loop.vertex_index]
        uv.data[loop.index].uv=(y+x*.66,z+x*.45)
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
loft([(-.51,.195,.026,.019,H),(-.46,.21,.052,.042,H),(-.387,.236,.076,.073,H),(-.33,.226,.062,.06,H),(-.285,.162,.042,.053,N),(-.21,.063,.078,.094,N),(-.145,.007,.108,.125,B),(-.025,0,.15,.152,B),(.089,.012,.133,.135,B),(.17,.018,.097,.088,T),(.28,.03,.069,.057,T),(.41,.046,.048,.038,T),(.52,.048,.038,.031,U),(.68,.045,.021,.017,U),(.83,.038,.004,.005,U)],['693921','cc8042','f1cf94','422c21'],12)
eye(H,(.062,.252,-.406),.016)
oval(H,(0,.193,-.494),(.044,.024,.039),'493526')
for s in (-1,1):
    for j in range(5):oval(B,(s*(.134-.004*(j-2)**2),.038,-.09+j*.039),(.009,.013,.011),'ffd28a',5)
    hip=(.09*s,.015,.05)
    knee=(.11*s,-.116,-.054)
    ankle=(.11*s,-.27,.058)
    L=bone('Hip'+str(s),hip)
    K=bone('Knee'+str(s),knee,L)
    F=bone('Foot'+str(s),ankle,K)
    oval(L,(.103*s,-.043,0),(.069,.12,.085),'a45c2c')
    limb(L,hip,knee,.067,.045,'ae642d')
    limb(K,knee,ankle,.044,.022,'9e592f')
    foot=(.11*s,-.405,-.006)
    limb(F,ankle,foot,.023,.015,'674431')
    for i in [-1,0,1]:limb(F,foot,(s*.11+i*.04,-.416,-.125+.04*abs(i)),.014,.004,'453329')
    limb(B,(s*.072,.02,-.156),(s*.105,-.086,-.12),.026,.016,'bd7639')
    limb(B,(s*.105,-.086,-.12),(s*.11,-.123,-.22),.016,.008,'e2a058')
finish()
start('Frog')
H=bone('Head',(0,0,-.04))
oval(B,(0,0,.035),(.105,.077,.13),'728743')
oval(B,(0,-.032,0),(.096,.049,.115),'e5cd89')
oval(H,(0,.018,-.071),(.111,.067,.094),'90aa42')
oval(H,(0,-.009,-.088),(.105,.028,.084),'e9d07a')
eye(H,(.075,.073,-.102),.027)
for s in [-1,1]:
    J=bone('Leg'+str(s),(s*.069,0,.07))
    oval(J,(s*.092,-.014,.064),(.052,.056,.094),'52682b')
    limb(J,(s*.118,-.03,.005),(s*.123,-.073,.177),.032,.016,'9b9b47')
    limb(B,(s*.06,.01,-.05),(s*.137,-.092,-.084),.028,.014,'8f8c3c')
    for j in [-1,0,1]:
        limb(B,(s*.137,-.092,-.084),(s*(.137+j*.026),-.097,-.132),.008,.004,'cc9a46')
    for i in range(4):oval(B,(s*.043,.071-i*.005,i*.031),(.015,.006,.014),'3d4a28',5)
finish()
start('Fish')
T=bone('Tail',(0,0,.045))
U=bone('Tip',(0,0,.23),T)
loft([(-.345,0,.014,.011,B),(-.235,.008,.037,.034,B),(-.184,.012,.057,.065,B),(-.11,0,.068,.085,B),(.045,.005,.063,.076,T),(.14,.008,.046,.053,T),(.23,.009,.024,.026,U),(.34,.026,.009,.074,U)],['285556','72b6ac','ead9aa','23473b'])
eye(B,(.049,.029,-.196),.014)
membrane(T,[(0,.052,.11),(0,.112,.183),(0,.038,.21)],'ac773a')
for s in [-1,1]:
    membrane(B,[(s*.05,-.02,-.13),(s*.13,-.065,-.015),(s*.054,-.03,-.04)],'d3a552')
finish()
for winged in ['Glider','Skimmer']:
    start(winged)
    big=winged=='Glider'
    if big:
        H=bone('Head',(0,.044,-.16))
        loft([(-.49,.03,.005,.005,H),(-.263,.068,.045,.052,H),(-.203,.083,.061,.073,H),(-.145,.048,.042,.054,H),(-.09,0,.072,.087,B),(.015,0,.09,.09,B),(.19,-.012,.028,.033,B)],['633628','ba7643','f2cf98','9c4831'])
        eye(H,(.054,.094,-.226),.012)
        limb(H,(0,.123,-.185),(0,.183,-.075),.034,.005,'c85230')
    else:
        oval(B,(0,0,0),(.027,.032,.065),'1da59a')
        oval(B,(0,0,-.061),(.035,.023,.027),'164846')
        eye(B,(.023,.008,-.068),.018,'91e7c6')
        for j in range(8):limb(B,(0,0,.044+j*.024),(0,0,.068+j*.024),.013-j*.0008,.011-j*.0008,'43d2ca' if j%2 else '164045')
    for s in [-1,1]:
        W=bone('Wing'+str(s),(s*(.048 if big else .014),0,0))
        if big:
            joint=(s*.345,.04,-.116)
            tip=(s*.78,.015,.085)
            limb(W,(s*.044,0,0),joint,.034,.021,'81412c')
            limb(W,joint,tip,.022,.004,'532819')
            membrane(W,[(s*.034,0,-.024),joint,(s*.32,.018,.077),(s*.066,-.015,.164)],'c88154')
            membrane(W,[joint,tip,(s*.32,.018,.077)],'9d593a')
            limb(B,(s*.044,0,.075),(s*.099,-.04,.232),.018,.007,'693627')
        else:
            for z in [-.04,.035]:
                tip=(s*.205,.009,z+.028)
                limb(W,(0,0,z),tip,.003,.001,'385758',4)
                membrane(W,[(0,0,z),(s*.16,.009,z-.015),tip,(s*.127,.01,z+.05)],'b4d8cc')
            for i in range(3):limb(B,(s*.01,-.01,-.03+i*.022),(s*.035,-.048,-.05+i*.037),.003,.001,'1b3532',4)
    finish()
bpy.ops.wm.save_as_mainfile(filepath=str(src/'Wildlife.blend'),compress=True)
