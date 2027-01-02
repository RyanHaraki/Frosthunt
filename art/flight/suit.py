"""Blender flight crew kit, in helmet-local metres. Camera faces +Y."""


def build_suit():
    import bpy
    from math import sin, cos, tau, copysign, pi
    from mathutils import Vector

    def fabric(name, rgb):
        material = bpy.data.materials.new("Crew " + name)
        material.diffuse_color = (*rgb, 1.)
        return material

    sage = fabric("Nomex", (.235, .274, .215))
    binding = fabric("Bound seams", (.30, .32, .248))
    liner = fabric("Knit liner", (.114, .131, .122))
    vest = fabric("Survival vest", (.177, .205, .173))
    web = fabric("Webbing", (.106, .121, .129))
    piping = fabric("Webbing selvedge", (.207, .226, .22))
    steel = fabric("Parkerized steel", (.32, .345, .354))
    edge = fabric("Brushed latch", (.495, .50, .488))
    rubber = fabric("Rubber", (.058, .065, .071))
    red = fabric("Release", (.555, .156, .079))

    def mesh(name, rings, material, smooth=True):
        verts = [tuple(p) for ring in rings for p in ring]
        n = len(rings[0])
        faces = [(i+j, i+(j+1)%n, i+n+(j+1)%n, i+n+j)
                 for i in range(0, len(verts)-n, n) for j in range(n)]
        faces.extend([tuple(reversed(range(n))), tuple(range(len(verts)-n, len(verts)))])
        data = bpy.data.meshes.new(name)
        data.from_pydata(verts, [], faces)
        data.materials.append(material)
        for poly in data.polygons[:-2]:
            poly.use_smooth = smooth
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        data.update()
        return obj

    def garment(name, sections, material, power=.8, gathers=0., dip=0.):
        rings = []
        for x, y, z, w, d in sections:
            ring = []
            for j in range(48):
                a = tau*j/48
                s, c = sin(a), cos(a)
                crease = 1+gathers*(sin(8*a+45*z)+.6*sin(15*a+19*z)+.4*sin(6*a-92*z))
                ring.append((x+w*copysign(abs(s)**power,s)*crease,
                             y-d*copysign(abs(c)**power,c)*crease, z-dip*max(c,0)**6))
            rings.append(ring)
        mesh(name, rings, material)

    # Rectangular padded straps follow the shoulder instead of cutting through it.
    def strap(name, path, width, depth, material, rounded=.27):
        rings = []
        for i, p in enumerate(path):
            tangent = (Vector(path[min(len(path)-1,i+1)])-Vector(path[max(0,i-1)])).normalized()
            axis = Vector((1,0,0)) if abs(tangent.x)<.9 else Vector((0,0,1))
            out = tangent.cross(axis).normalized()
            side = out.cross(tangent)
            ring = []
            for j in range(12):
                a = tau*j/12
                u = copysign(abs(cos(a))**rounded,cos(a))
                v = copysign(abs(sin(a))**rounded,sin(a))
                ring.append(Vector(p)+side*(width*u*.5)+out*(depth*v*.5))
            rings.append(ring)
        mesh(name, rings, material)

    garment("Flight suit", [
        (0,0,-.76,.255,.161), (0,0,-.56,.277,.166), (0,0,-.47,.285,.172),
        (0,0,-.416,.304,.169), (0,0,-.368,.314,.171), (0,0,-.303,.339,.152),
        (0,0,-.261,.328,.146), (0,0,-.233,.313,.139), (0,0,-.214,.289,.129),
        (0,0,-.191,.219,.113), (0,0,-.168,.141,.099), (0,0,-.155,.11,.096)
    ], sage, .71,.017)
    garment("Neck seal",[(0,0,z,w,w*.91) for z,w in [
        (-.245,.141),(-.205,.148),(-.179,.136),(-.136,.121),(-.09,.102)
    ]], liner, .95,.019,.02)
    garment("Padded storm collar",[(0,0,z,w,w*.87) for z,w in [
        (-.236,.177),(-.204,.184),(-.183,.179),(-.155,.17),(-.144,.158),(-.148,.14)
    ]], vest,.88,.012,.074)
    for z,w in [(-.153,.169),(-.191,.184)]:
        garment("Collar welting",[(0,0,z+h,w+r,(w+r)*.87) for h,r in
                [(-.004,-.004),(0,.002),(.003,0)]], binding,.88,.012,.074)
    zipper = [(0,-.172,-.68),(0,-.18,-.463),(0,-.18,-.36),(0,-.16,-.292),(0,-.164,-.226)]
    strap("Storm flap",zipper,.045,.019,vest)
    strap("Zip tape",[(x,y-.011,z) for x,y,z in zipper],.012,.005,liner)
    for k in range(30):
        z = -.45+k*.007
        y = -.195+min(.019,max(0.,(z+.36)*.26))
        strap("Zip tooth",[(-.005,y,z),(.005,y,z)],.003,.003,steel)
    for sign in (-1,1):
        garment("Sleeve",[(sign*x,y,z,w,d) for x,y,z,w,d in [
            (.39,-.196,-.67,.098,.1),(.38,-.131,-.546,.103,.109),
            (.36,-.088,-.482,.104,.117),(.356,-.071,-.454,.108,.119),
            (.348,-.065,-.437,.096,.114),(.347,-.055,-.422,.107,.122),
            (.336,-.035,-.383,.106,.126),(.325,-.018,-.352,.104,.13),
            (.311,-.01,-.306,.096,.132),(.306,-.01,-.273,.085,.121),
            (.298,0,-.244,.075,.106),(.287,0,-.224,.057,.079),
            (.273,0,-.209,.034,.05),(.26,0,-.204,.013,.016)
        ]],sage,.88,.038)
        path = [(sign*x,y,z) for x,y,z in [
            (.127,-.19,-.66),(.147,-.19,-.49),(.159,-.188,-.425),
            (.17,-.181,-.353),(.184,-.17,-.305),(.194,-.157,-.26),
            (.204,-.127,-.216),(.211,-.092,-.186),(.213,-.045,-.17),
            (.213,.012,-.169),(.215,.081,-.185),(.22,.146,-.241),(.224,.167,-.411)
        ]]
        strap("Harness pad", path,.133,.043,vest)
        strap("Load web",[(x,y-.025,z+.012) for x,y,z in path],.078,.018,web)
        for k in [-1,1]:
            strap("Seatbelt edge",[(x+.033*k,y-.034,z+.016) for x,y,z in path],.003,.003,piping)
            strap("Pad edge",[(x+.061*k,y-.017,z+.005) for x,y,z in path],.005,.005,binding)
        x = sign*.181
        for k in [-1,1]:
            strap("Adjuster side",[(x+k*.045,-.217,-.338),(x+k*.045,-.193,-.251)],.012,.012,steel)
        for z,y in [(-.336,-.218),(-.301,-.209),(-.253,-.194)]:
            strap("Adjuster bar",[(x-.046,y,z),(x+.046,y,z)],.012,.014,steel)
            strap("Bar bevel",[(x-.042,y-.007,z+.003),(x+.042,y-.007,z+.003)],.002,.002,edge)
        strap("Harness tail",[(x,-.219,-.381),(x,-.224,-.307),(x,-.21,-.288)],.062,.01,web)
        strap("Keeper",[(x-.039,-.227,-.355),(x+.039,-.227,-.355)],.022,.008,liner)
        strap("Release loop",[(x,-.23,-.384),(x,-.23,-.366)],.036,.007,red)
