"""Export one indexed glTF skin, one texture and a translation-only bind skeleton."""
import json,struct,io
from math import cos,sin,pi
import numpy as np
from paint import keys
class Skin:
    def __init__(self):
        self.nodes=[dict(name='Hunter',children=[])]
        self.ids={}
        self.origins={}
        self.vertices=[]
        self.indices=[]
        self.cache={}
    def joint(self,name,parent,p):
        self.ids[name]=len(self.ids)
        self.origins[name]=np.array(p)
        offset=self.origins[name]-self.origins.get(parent,0)
        self.nodes[self.ids.get(parent,-1)+1].setdefault('children',[]).append(len(self.nodes))
        self.nodes.append(dict(name=name,translation=offset.tolist()))
    def face(self,points,key,uv=None,normals=None):
        if uv is None:uv=[(0,1),(0,0),(1,0),(1,1)]
        tile=keys.index(key)
        normal=np.cross(np.subtract(points[1][0],points[0][0]),np.subtract(points[2][0],points[0][0]))
        normal/=max(np.linalg.norm(normal),.000001)
        ids=[]
        for (p,bone),(u,v),n in zip(points,uv,normals if normals is not None else [normal]*len(points)):
            light=.86+.14*n[1]-.08*n[2]-.055*n[0]
            a,b,t=(bone,bone,0) if isinstance(bone,str) else bone
            tu=(tile%4+.015+.97*u)/4
            tv=(tile//4+.015+.97*v)/4
            vertex=(tuple(p),tuple(n),(tu,tv),(self.ids[a],self.ids[b],0,0),(1-t,t,0,0),(light,light,light))
            if vertex not in self.cache:
                self.cache[vertex]=len(self.vertices)
                self.vertices.append(vertex)
            ids.append(self.cache[vertex])
        for j in range(2,len(ids)):self.indices.extend([ids[0],ids[j-1],ids[j]])
    def tube(self,bone,key,rows,n=8,axis=1,cap=True):
        # Rows are height, x, z, radii and optional skin blend. Swap axes for horizontal parts.
        rings=[]
        for row in rows:
            h,x,z,w,d=row[:5]
            weight=row[5] if len(row)>5 else bone
            ring=[]
            for i in range(n):
                a=2*pi*(i/n-.5)
                p=[x+sin(a)*w,h,z-cos(a)*d]
                if axis!=1:p[axis],p[1]=p[1],-p[axis]
                ring.append((tuple(p),weight))
            rings.append(ring)
        bottom,top=rows[0][0],rows[-1][0]
        for j,(lo,hi) in enumerate(zip(rings,rings[1:])):
            v,t=[(top-row[0])/(top-bottom) for row in rows[j:j+2]]
            for i in range(n):
                k=(i+1)%n
                self.face([lo[i],hi[i],hi[k],lo[k]],key,[(i/n,v),(i/n,t),((i+1)/n,t),((i+1)/n,v)])
        if cap:
            for ring in (rings[0],rings[-1][::-1]):
                self.face(ring,key,[(.5+.48*sin(2*pi*i/n),.5+.48*cos(2*pi*i/n)) for i in range(n)])
    def box(self,bone,key,x,y,z,w,h,d,angle=0):
        pts=[]
        for a,b,c in [(-1,-1,-1),(-1,1,-1),(1,1,-1),(1,-1,-1),(-1,-1,1),(-1,1,1),(1,1,1),(1,-1,1)]:
            pts.append(((x+(a*w*cos(angle)-b*h*sin(angle))/2,y+(a*w*sin(angle)+b*h*cos(angle))/2,z+c*d/2),bone))
        for indices in [[0,1,2,3],[7,6,5,4],[4,5,1,0],[3,2,6,7],[1,5,6,2],[4,0,3,7]]:
            self.face([pts[i] for i in indices],key)
    def export(self,path,atlas):
        blob=bytearray()
        views=[]
        accessors=[]
        def append(raw):
            blob.extend(bytes(-len(blob)%4))
            views.append(dict(buffer=0,byteOffset=len(blob),byteLength=len(raw)))
            blob.extend(raw)
            return len(views)-1
        def field(data,kind,dtype='<f4'):
            a=np.array(data,dtype=dtype)
            acc=dict(bufferView=append(a.tobytes()),componentType={'<f4':5126,'<u2':5123,'u1':5121}[dtype],count=len(a),type=kind)
            if not accessors:acc.update(min=a.min(0).tolist(),max=a.max(0).tolist())
            accessors.append(acc)
            return len(accessors)-1
        pts,norms,uv,joints,weights,colors=zip(*self.vertices)
        attrs=dict(POSITION=field(pts,'VEC3'),NORMAL=field(norms,'VEC3'),TEXCOORD_0=field(uv,'VEC2'),JOINTS_0=field(joints,'VEC4','u1'),WEIGHTS_0=field(weights,'VEC4'),COLOR_0=field(colors,'VEC3'))
        part=dict(attributes=attrs,indices=field(self.indices,'SCALAR','<u2'),material=0)
        bind=[]
        for p in self.origins.values():
            mat=np.eye(4)
            mat[3,:3]=-p
            bind.append(mat)
        skin=dict(joints=list(range(1,len(bind)+1)),skeleton=1,inverseBindMatrices=field(bind,'MAT4'))
        self.nodes[0]['children'].append(len(self.nodes))
        self.nodes.append(dict(mesh=0,skin=0,name='Outfit'))
        img=io.BytesIO()
        atlas.save(img,format='PNG')
        image=dict(bufferView=append(img.getvalue()),mimeType='image/png')
        blob.extend(bytes(-len(blob)%4))
        doc=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[0])],nodes=self.nodes,meshes=[dict(primitives=[part])],skins=[skin],textures=[dict(source=0)],images=[image],materials=[dict(pbrMetallicRoughness=dict(baseColorTexture=dict(index=0),roughnessFactor=1,metallicFactor=0))],buffers=[dict(byteLength=len(blob))],bufferViews=views,accessors=accessors)
        raw=json.dumps(doc,separators=(',',':')).encode()
        raw+=b' '*(-len(raw)%4)
        path.write_bytes(struct.pack('<4s4I',b'glTF',2,28+len(raw)+len(blob),len(raw),0x4e4f534a)+raw+struct.pack('<II',len(blob),0x004e4942)+blob)
        print(path.stem,len(self.indices)//3,'triangles')
