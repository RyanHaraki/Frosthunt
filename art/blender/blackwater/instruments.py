"""Shared desk equipment in local Godot axes. Face artwork lives in records.png."""
def housing(p,u,f,w,section,finish,skins=None,side=None):
    # Extrude a side profile horizontally. Sections start under the rear edge.
    edges=[p+Y*y+f*z for y,z in section]
    for i,a in enumerate(edges):
        b=edges[(i+1)%len(edges)]
        panel((a+b)*.5,u*w,b-a,(skins or {}).get(i,finish))
    for sign in signs:
        pts=[v+u*(w*.5*sign) for v in edges]
        us=[-z*sign for y,z in section]
        vs=[-y for y,z in section]
        uv=[((x-min(us))/(max(us)-min(us)),(y-min(vs))/(max(vs)-min(vs))) for x,y in zip(us,vs)]
        face(pts[::-sign],side or finish,uv[::-sign])

def keyboard(x,y,z):
    p=V((x,y,z))
    housing(p,X,Z,.68,[(0,-.097),(0,.097),(.022,.097),(.056,-.097)],IRON,{2:33})
    path([p+V((-.21,.026,-.09)),p+V((-.22,.01,-.135)),p+V((-.19,.01,-.23))],.007,IRON,4)

def radio(x,y,z,angle=0):
    u=X*cos(angle)-Z*sin(angle)
    f=X*sin(angle)+Z*cos(angle)
    p=V((x,y,z))
    housing(p,u,f,.62,[(0,-.16),(0,.17),(.027,.195),(.385,.195),(.415,.165),(.415,-.16),(.38,-.186),(.04,-.186)],IRON,{2:34,6:36},36)
    for k in [101,270,460]:
        a=p+u*((k/600-.5)*.62)+Y*.101+f*.19
        rod(a,a+f*.044,.033,IRON,9,.03)
        panel(a+f*.045+Y*.014,u*.008,Y*.024,TIN)
    for s in signs:
        a=p+u*s*.144+Y*.412
        rod(a,a+Y*.081,.016,TIN,5)
    rod(p-u*.164+Y*.491,p+u*.164+Y*.491,.024,IRON,7)
    a=p-u*.25-f*.114+Y*.41
    rod(a,a+Y*.064,.025,IRON)
    rod(a+Y*.06,a+Y*.62-u*.054,.011,TIN,6,.005)

def console(x,y,z,angle=0,scale=1):
    u=X*cos(angle)-Z*sin(angle)
    f=X*sin(angle)+Z*cos(angle)
    p=V((x,y,z))
    section=[(0,-.31),(0,.31),(.068,.31),(.588,-.02),(.588,-.28),(.546,-.31)]
    housing(p,u,f,1.42*scale,[(a*scale,b*scale) for a,b in section],IRON,{2:38 if key=='Bore' else 37,5:36},36)
    up=Y*.52-f*.33
    n=u.cross(up).normalized()
    center=p+(Y*.328+f*.145)*scale
    # The openings follow the scale and centres painted into the dial sheet.
    for x0,y0,r in [(130,130,106),(318,124,76)]:
        c=center+((x0/600-.5)*1.42*u+(.5-y0/260)*up)*scale
        radius=r*scale*1.42/600
        rings=[[c+(u*cos(i*tau/16)+up.normalized()*sin(i*tau/16))*radius*size+n*h*scale for i in range(16)]
               for size,h in [(1,-.004),(.97,.018),(.89,.018),(.87,-.004)]]
        skin(rings,IRON,16)
    pivot=center+(u*.44-up*(.04 if key=='Bore' else .26))*scale
    tip=pivot+(n*.167+up*.088)*scale
    rod(pivot,tip,.018*scale,TIN)
    rod(tip-u*.085*scale,tip+u*.085*scale,.036*scale,RUST,8)
    for s in signs:
        a=p+u*s*.45*scale
        path([a+Y*.26*scale-f*.3*scale,a+Y*.24*scale-f*.373*scale,a-f*.39*scale],.023*scale,IRON,5)

def cockpit():
    # Sloped instrument binnacle, deep glare hood, tapered seat backs.
    housing(V((2.92,.03,0)),Z,-X,2.27,[(0,-.28),(0,.11),(.74,.11),(.84,.31),(1.59,.12),(1.59,-.28)],IRON,{3:39},36)
    housing(V((2.92,1.62,0)),Z,-X,2.34,[(0,-.28),(0,.26),(.04,.26),(.093,.1),(.093,-.28)],IRON)
    for s in signs:
        z=s*.69
        box(2.11,.285,z,.39,.52,.46,IRON)
        housing(V((2.11,.535,z)),Z,-X,.57,[(0,-.25),(0,.22),(.07,.27),(.155,.22),(.168,-.25)],TARP)
        housing(V((1.9,.59,z)),Z,-X,.56,[(0,-.051),(0,.077),(.653,.133),(.748,.097),(.748,-.029)],TARP)
        box(1.855,1.39,z,.17,.21,.37,IRON)
        for side in signs:
            rod((1.825,.69,z+.19*side),(1.753,1.27,z+.19*side),.021,IRON,5)
        path([(2.41,.118,z),(2.41,.804,z),(2.31,.937,z)],.026,TIN)
        rod((2.31,.937,z),(2.288,1.064,z),.043,IRON,7)
