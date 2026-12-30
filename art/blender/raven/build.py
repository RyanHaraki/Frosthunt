"""Blender 5. Raven in level flight. See Raven pose.gd for the flight cycle."""
from pathlib import Path
import sys
src = Path(__file__).resolve().parent
sys.path.insert(0, str(src.parent / 'fauna'))
import rig_tools as r
from rig_tools import bone, vertex, limb, oval, loft, join, B, V, bpy, np, sin, cos, tau
r.out = r.out.parent / 'raven'

def plumage(_):
    # Dark blue hackles, layered scapulars, cool edges on individual flight feathers.
    y,x = np.mgrid[:512,:512]/511.
    rng = np.random.default_rng(29)
    grain = rng.standard_normal(x.shape)
    def rgb(t):
        return t[...,None]*np.array([.78,.91,1.09])
    def cover(u,v):
        shaft = np.sin(tau*v)
        scale = (u-.38*np.abs(shaft)+.08*np.sin(8*v)+.03*grain)%1
        barb = np.sin(tau*(u*4+1.5*np.abs(shaft)))
        return rgb(36+13*scale+3*barb+14*(scale>.88)+4*grain-7*shaft**2)
    body = cover(x*11,y*12+np.sin(9*x+y*3)*.35)
    body *= (.58+.51*(y-.38)/.6+.23*np.sin(x*9)**2)[...,None]
    wing = cover(y*22,x*10+np.cos(y*21)*.32)
    v = (y-.099)/.067
    rachis = np.abs(v)
    barbs = np.cos(tau*(x*31-rachis*3))
    plume = rgb(32+9*np.sin(x*4)+4*grain+6*barbs+18*(rachis<.037)-14*rachis+7*(v>0))
    atlas=np.where((y>.36)[...,None],body,np.where((y>.18)[...,None],wing,plume))
    atlas[y<.025]=255
    return np.clip(atlas,5,255)/255

r.pigment=plumage
r.start('Raven')
H=bone('Head',(0,.031,-.125))
T=bone('Tail',(0,.008,.14))
loft([(-.26,.048,.023,.02,H),(-.233,.057,.041,.043,H),(-.205,.061,.05,.054,H),
      (-.176,.056,.052,.054,H),(-.14,.031,.049,.061,H),(-.105,.013,.066,.067,B),
      (-.058,.002,.083,.083,B),(.007,0,.089,.084,B),(.079,.004,.079,.064,B),
      (.138,.005,.059,.041,B),(.202,.011,.034,.014,T)],12)
# Curved upper mandible. A narrow black seam separates the cutting edges.
for t in [1,-1]:
    rings=[]
    for z,y,w,h in [(-.332,.023,.001,.001),(-.321,.036,.006,.009),(-.294,.043,.014,.019),
                    (-.261,.044,.021,.028),(-.226,.047,.027,.025)]:
        if t<0 and z<-.33:continue
        row=[]
        for i in range(8):
            a=tau*i/8
            row.append(vertex((w*cos(a),y+t*h*(1+sin(a))*(.48 if t>0 else .29),z+.002*(t<0)),
                               H,'080910' if sin(a)<-.7 else ('434953' if t>0 else '252734')))
        rings.append(row if t>0 else row[::-1])
    join(rings)
for s in [-1,1]:
    for d,h,z,radius,c in [(.045,.066,-.222,.011,'373d4b'),(.049,.066,-.222,.008,'07070a'),
                            (.056,.069,-.225,.002,'f9fcff')]:
        oval(H,(s*d,h,z),(.8*radius,radius,radius),c,6)
    leg=bone('Leg'+str(s),(s*.032,-.037,.03))
    limb(leg,(s*.032,-.036,.03),(s*.039,-.065,.093),.02,.009,'151722',5)
    limb(leg,(s*.039,-.065,.093),(s*.041,-.05,.15),.007,.005,'393945',5)
    for i in [-1,1]:
        limb(leg,(s*.041,-.05,.15),(s*.041+.008*i,-.061,.177),.004,.001,'23252c',4)

def feather(b,start,end,width,across,shade):
    # A lenticular cross-section catches the light on both sides.
    rings=[]
    for t,size in [(0,.5),(.55,1.),(.88,.77),(1.,.11)]:
        row=[]
        for j in range(4):
            a=tau*j/4
            p=V(start).lerp(V(end),t)+V(across)*(size*width*cos(a))+V((0,.005*size*sin(a),0))
            idx=vertex(p,b,shade)
            r.coords[idx]=(.03+.94*t,.099+.063*cos(a))
            row.append(idx)
        rings.append(row)
    join(rings)

for i in range(-4,5):
    feather(T,(i*.009,.013,.127),(i*.022,.018-.003*abs(i),.361-.017*abs(i)),.022,(1,0,0),'eeeeee')
for s in [-1,1]:
    w=bone('Wing'+str(s),(s*.05,.028,-.022))
    hand=bone('Wrist'+str(s),(s*.342,.063,-.094),w)
    rings=[]
    for x,y,a,b,h in [(.021,.021,-.068,.056,.017),(.115,.046,-.089,.141,.031),
                      (.213,.054,-.058,.16,.022),(.277,.056,-.086,.137,.021),
                      (.342,.063,-.108,.109,.018),(.416,.059,-.102,.066,.014),
                      (.49,.056,-.077,.028,.008),(.55,.054,-.054,-.019,.004)]:
        row=[]
        for j in range(10):
            angle=tau*j/10
            t=(1+cos(angle))*.5
            idx=vertex((s*x,y+sin(angle)*h-.025*t*t,a+(b-a)*t),w if x<=.342 else hand,'ffffff')
            r.coords[idx]=(x*1.6,.194+.15*t)
            row.append(idx)
        rings.append(row[::-1] if s>0 else row)
    join(rings)
    # Fingered outer primaries fan out past the broad inner wing.
    for j,(x,z) in enumerate([(.642,-.109),(.678,-.065),(.681,-.016),(.666,.034),(.628,.081),
                               (.583,.122),(.529,.153),(.466,.167),(.409,.177)]):
        feather(hand,(s*.357,.062-j*.002,-.073+j*.014),
                (s*x,.064-.005*j,z),.031,(0,0,-s),'ffffff' if j%2 else 'dddded')
    for j in range(8):
        x=.088+j*.034
        feather(w,(s*x,.04,.018),(s*(x+.053),.018,.17+.026*sin(j*.41)),.029,(1,0,0),'e8ebee')

for i in range(len(r.verts)):
    r.coords.setdefault(i,(.5,.012))
r.finish()
r.rig.location.x=0
bpy.ops.wm.save_as_mainfile(filepath=str(src/'Raven.blend'),compress=True)
