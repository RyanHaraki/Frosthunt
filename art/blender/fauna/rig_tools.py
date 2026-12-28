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
