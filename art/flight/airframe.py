"""Blender authoring script for the flight sequence."""
from pathlib import Path
import bpy as b
from math import sin,cos,pi
base=Path(__file__).resolve().parent
b.ops.wm.read_factory_settings(use_empty=True)
b.context.preferences.filepaths.save_version=0

def loft(name,rows,smooth=False):
    n=len(rows[0])
    mesh=b.data.meshes.new(name)
    faces=[(a,a+n,c+n,c) for i in range(len(rows)-1) for j in range(n)
           for a,c in [(i*n+j,i*n+(j+1)%n)]]
    faces.extend([tuple(range(n)),tuple(reversed(range(n*(len(rows)-1),n*len(rows))))])
    mesh.from_pydata([(x,-z,y) for row in rows for x,y,z in row],[],faces)
    ob=b.data.objects.new(name,mesh)
    b.context.collection.objects.link(ob)
    for poly in mesh.polygons:poly.use_smooth=True
    if smooth:
        mod=ob.modifiers.new('Fairing','SUBSURF')
        mod.levels=2
    return ob

stations=[(0,-12,7,2),(2.45,-9.8,9.2,1.8),(5.4,-7.2,6.5,1.58),(9,-4,9.8,.99),(13,-.44,6.3,.68),(17,3.12,9.9,.47),(24,9.36,11.45,.21),(26.2,11.32,11.89,.065)]
foil=[(0,0),(.008,.076),(.025,.17),(.08,.38),(.16,.61),(.26,.82),(.36,.94),(.46,1),(.5,1),(.60,.9),(.72,.61),(.93,.14),(1,0),(.78,-.55),(.58,-1),(.28,-1),(.08,-.49),(.015,-.11)]
rows=[]
for x,a,z,h in [(-x,a,z,h) for x,a,z,h in stations[:0:-1]]+stations:
    row=[]
    for f,y in foil:
        depth=a+(z-a)*f
        if abs(x)<=2.45 and y<0:depth={.58:4.6,.28:-4.6,.78:5.7}.get(f,depth)
        row.append((x,h*y if y>0 else min(1.1,h*.66)*y,depth))
    rows.append(row)
loft('Wing',rows)
for side in (-1,1):
    rows=[]
    for z,r,h in [(-5.56,1,1.88),(-5.55,1,1.9),(-5.3,1.13,2.01),(-4.6,1.42,2.22),(-3.4,1.54,2.29),(-1,1.58,2.08),(2.7,1.48,1.67),(5.55,1.41,1.28),(5.6,1.41,1.28)]:
        rows.append([(4.65*side+r*x,.29+(h-.29)*y,z) for x,y in [(-1.7,0),(-1.32,.37),(-1,.65),(-.83,.84),(-.68,.94),(0,1.04),(.68,.94),(.83,.84),(1,.65),(1.32,.37),(1.7,0)]])
    loft('Nacelle',rows,True)
    loft('Canopy',[[(side*x,.97,z),(side*x,h-.24,-7.09),(side*x,h,-6.54),(side*x,1.68,-5.9)] for x,z,h in [(.045,-9.34,2.53),(.69,-8.98,2.46),(1.13,-8.34,2.23),(1.52,-7.17,1.82)]])
loft('Spine',[[(r*f,1+(h-1)*(1-f**4),z) for f in [-1,-.9,-.72,-.48,-.22,0,.22,.48,.72,.9,1]] for z,r,h in [(-9.4,.16,1.09),(-7.1,1.64,2.17),(-6.43,1.81,2.54),(-5.83,1.91,2.65),(-4.7,2.07,2.61),(-2.6,2.16,2.33),(-.3,2.32,1.98)]],True)
b.ops.wm.save_as_mainfile(filepath=str(base/'Airframe.blend'))
b.ops.export_scene.gltf(filepath=str(base.parents[1]/'Frosthunt/models/flight/airframe.glb'),export_apply=True,export_materials='NONE')

# Separate prop with its origin at the rack pivot.
b.ops.wm.read_factory_settings(use_empty=True)
radii=[(-1.94,.025),(-1.90,.159),(-1.78,.305),(-1.51,.46),(-1.27,.532),(-1.18,.55),(-.86,.55),(-.83,.538),(-.81,.55),(.73,.55),(.79,.522),(.87,.52),(1.3,.366),(1.66,.31),(1.7,.33),(1.76,.33),(1.77,.27),(1.72,.22)]
loft('Casing',[[(r*sin(i*pi/32),z,r*cos(i*pi/32)) for i in range(64)] for z,r in radii])
b.ops.wm.save_as_mainfile(filepath=str(base/'Payload.blend'))
b.ops.export_scene.gltf(filepath=str(base.parents[1]/'Frosthunt/models/flight/payload.glb'),export_apply=True,export_materials='NONE')
