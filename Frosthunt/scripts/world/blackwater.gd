extends Node3D
# Static geometry batches by site. A shared collision index serves movement,
# projectile segments and vision. Heights use the same datum as the water plane.
# Names match the actual scene nodes. Offsets are in map pixels.
const LANDMARKS={
	"The Ancients":Vector2(-13,23),
	"The Hollow":Vector2(0,-23),
	"The Nursery":Vector2(-14,23),
	"Research Station 01":Vector2(18,-24),
	"Observation Post 3":Vector2(18,-24),
	"The Wreck":Vector2(8,24),
	"Pumping Station":Vector2(0,24),
	"The Boneyard":Vector2(-17,24)
}
const UP=Vector3.UP
const EAST=Vector3.RIGHT
const SOUTH=Vector3.BACK
const RUST="a35129"
const PAINT="db913a"
const WALL="a69f85"
const DARK="393a32"
const WOOD="856648"
const BONE="d9c798"
var land
var bins={}
var decks=[]
var st
var marker
var rng=RandomNumberGenerator.new()
var origin=Vector3.ZERO
var material=StandardMaterial3D.new()
var cube=BoxMesh.new()
var ball=SphereMesh.new()
var pole=CylinderMesh.new()

func site(title,x,y,z):
	finish()
	origin=Vector3(x,y,z)
	marker=MeshInstance3D.new()
	marker.name=title
	add_child(marker)
	marker.position=origin
	marker.visibility_range_end=216.
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)

func finish():
	if marker:marker.mesh=st.commit()

var shapes={}
func shape(mesh,p,size_,tint,rot=Basis.IDENTITY):
	if not shapes.has(mesh):shapes[mesh]=mesh.get_mesh_arrays()
	var data=shapes[mesh]
	var color=Color(tint)
	var normal_basis=rot.scaled_local(Vector3.ONE/size_)
	for i in data[Mesh.ARRAY_INDEX]:
		var v=data[Mesh.ARRAY_VERTEX][i]*size_
		var n=(normal_basis*data[Mesh.ARRAY_NORMAL][i]).normalized()
		var tex=data[Mesh.ARRAY_TEX_UV][i]
		if mesh==cube:
			tex*=Vector2(size_.z if absf(data[Mesh.ARRAY_NORMAL][i].x)>.5 else size_.x,size_.z if absf(data[Mesh.ARRAY_NORMAL][i].y)>.5 else size_.y)*.45
		st.set_uv(tex)
		st.set_normal(n)
		var shade=.94+.11*n.y+.11*clampf(v.y,-1.,1.)
		st.set_color(Color(color.r*shade,color.g*shade,color.b*shade))
		st.add_vertex(p+rot*v)

func solid(at,size_):
	var box=AABB(origin+at-size_*.5,size_)
	var lo=key(box.position-Vector3.ONE)
	var hi=key(box.end+Vector3.ONE)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var b=Vector2i(x,z)
			if not bins.has(b):bins[b]=[]
			bins[b].append(box)

func key(p):
	return Vector2i(floori(p.x/12.),floori(p.z/12.))

func blocked(a,b):
	var lo=key(a.min(b))
	var hi=key(a.max(b))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var k=Vector2i(x,z)
			if bins.has(k):
				for box in bins[k]:
					if box.intersects_segment(a,b)!=null:return true
	return false

func resolve(p,hunter):
	var base=land.h(p.x,p.z)
	var foot=p.y if hunter else base
	var v=Vector2(p.x,p.z)
	for box in bins.get(key(p),[]):
		if foot>=box.end.y-(.24 if box.size.y<.3 else .03) or foot+1.76<=box.position.y:continue
		var offset=v-Vector2(box.get_center().x,box.get_center().z)
		var gap=Vector2(box.size.x,box.size.z)*.5+Vector2.ONE*.31-offset.abs()
		if gap.x<=0 or gap.y<=0:continue
		if gap.x<gap.y:v.x+=gap.x*(1 if offset.x>=0 else -1)
		else:v.y+=gap.y*(1 if offset.y>=0 else -1)
	var level=land.h(v.x,v.y)
	for d in decks:
		if not d[0].has_point(v):continue
		var floor_y=d[1]+(v.y-d[0].position.y)*d[2]
		if d.size()>4:floor_y+=(v.x-d[0].position.x)*d[4]
		if floor_y>level and (foot>=floor_y-.26 or not d[3]):level=floor_y
	return Vector3(v.x,level,v.y)

func box(x,y,z,w,h,d,c,collide=false):
	var size_=Vector3(w,h,d)
	var p=Vector3(x,y,z)
	shape(cube,p,size_,c)
	if collide:solid(p,size_)

func beam(a,b,r,c):
	var delta=b-a
	var frame=Basis(Quaternion(UP,delta.normalized()))
	shape(pole,(b+a)*.5,Vector3(r,delta.length(),r),c,frame)

func deck(x,y,z,w,d,c,upper=false):
	box(x,y-.09,z,w,.18,d,c)
	decks.append([Rect2(origin.x+x-w*.5,origin.z+z-d*.5,w,d),origin.y+y,0.,upper])
	if upper:solid(Vector3(x,y-.09,z),Vector3(w,.18,d))

# The steps use a continuous walking plane to prevent camera jitter.
func stairs(x,y,z,w,height,length_):
	var count=ceili(height/.17)
	for i in count:
		box(x,y+height*(1.-(i+.5)/count)-.075,z+(i+.5)*length_/count,w,.15,length_/count+.01,WOOD)
	decks.append([Rect2(origin.x+x-w*.5,origin.z+z,w,length_),origin.y+y+height,-height/length_,true])
	for side in [-1,1]:
		var a=Vector3(x+side*w*.5,y+height,z)
		var b=Vector3(a.x,y,z+length_)
		beam(a,b,.11,DARK)
		beam(a+UP,b+UP,.045,RUST)
		for j in 5:
			var p=a.lerp(b,j*.25)
			beam(p,p+UP,.042,DARK)
			solid(p+UP*.5,Vector3(.12,1.,.12))
		solid((a+b)*.5+UP*.4,Vector3(.09,height+1.,length_-.1))

func label_plate(title,p,width):
	var text=Label3D.new()
	text.text=title
	text.font_size=64
	text.pixel_size=width/(title.length()*39.)
	text.outline_size=0
	text.modulate=Color("efdda0")
	text.position=p
	text.visibility_range_end=85.
	add_child(text)

func room(x,y,z,w,d):
	# Open entrance, continuous clerestory and two rows of rusted mullions.
	for side in [-1,1]:
		box(x+side*w*.5,y+1.6,z,.28,3.2,d,WALL,true)
		box(x+side*(w+2.6)*.25,y+.5,z+d*.5,(w-2.6)*.5,1.,.28,WALL,true)
		for k in 4:
			box(x+side*(1.37+k*(w*.5-1.37)/3.),y+1.8,z+d*.5,.15,1.6,.29,DARK,true)
	if marker.name=="Research Station 01" and y==0:
		box(-6.5,1.6,-3,7,3.2,.28,WALL,true)
		box(5.5,1.6,-3,9,3.2,.28,WALL,true)
	else:box(x,y+1.6,z-d*.5,w,3.2,.28,WALL,true)
	box(x,y+2.9,z+d*.5,w,.66,.29,WALL,true)
	box(x,y+2.82,z+d*.5+.15,w,.24,.03,PAINT)
	box(x,y+3.25,z,w+.7,.2,d+.8,DARK,true)
	for j in 3:
		box(x-w*.5+1.4+j*1.16,y+1.03,z-d*.5+.65,1.12,2.,.83,"50584a",true)
		for i in 5:box(x-w*.5+1.4+j*1.16,y+.36+.32*i,z-d*.5+1.08,.83,.06,.05,DARK)
	box(x+w*.25,y+.5,z,2.8,1.,1.1,DARK,true)
	box(x+w*.25,y+1.38,z,.95,.78,.65,"716f5d")
	box(x+w*.25,y+1.39,z+.34,.77,.6,.04,"273937")
	for j in 4:box(x+w*.25-.13,y+1.56-.08*j,z+.37,.32,.02,.02,"87ba85")

func station():
	site("Research Station 01",-570,60,-55)
	room(0,0,2,20,10)
	room(0,3.42,2,20,10)
	deck(0,3.42,2,20,10.6,WALL,true)
	deck(4.7,3.42,8.5,12.6,2.5,DARK,true)
	stairs(8,0,9.74,2.6,3.42,6.8)
	for i in [-1.4,5.8,10.5]:box(i,1.68,9.4,.25,3.36,.25,RUST,true)
	box(-4,2.07,7.22,6,.78,.16,DARK)
	label_plate("MERIDIAN  /  01",origin+Vector3(-4,2.07,7.312),5.45)
	# The annex sits below grade. The entrance follows a cut in the east bank.
	room(-1,-3.9,-17,15,9)
	box(-1,-.39,-17,21,.46,11,"555748",true)
	deck(-1,0,-17,21,11,"686848",true)

	# A service trench, open to the south. Its incline is cut in the height field.
	for i in [-1,1]:
		box(-1+2*i,-1.77,-7.8,.26,3.65,9.4,WALL,true)
	for j in 4:
		box(-12,1.6,-1+j*1.8,1.8,3.,1.72,"556455",true)
		box(-12,2.23,-1+j*1.8,1.83,.21,1.76,RUST)
	beam(Vector3(-7,6.6,0),Vector3(-7,13,0),.083,DARK)
	for i in 5:box(-7,10.+i*.6,0,2.2-i*.28,.07,.08,RUST)

func tower():
	site("Observation Post 3",42,24,80)
	for s in [-1,1]:
		for t in [-1,1]:
			box(s*3,3.,t*3,.32,6.,.32,DARK,true)
			beam(Vector3(3*s,0.,3*t),Vector3(-3*s,6.,3*t),.09,RUST)
		box(3.3*s,7.45,0,.22,3.,7,RUST,true)
		box(3.3*s,6.45,0,.35,.9,7,WALL,true)
		box(0,6.45,-3.34,6.6,.9,.26,WALL,true)
	deck(0,6,0,7,7,WOOD,true)
	stairs(0,0,3.49,2.7,6.,12.)
	box(0,9,0,8,.24,8,DARK,true)
	box(0,8.52,3.43,7,.66,.19,PAINT)
	label_plate("POST  03",origin+Vector3(0,8.52,3.55),3.)
	beam(Vector3(2,9,0),Vector3(2,14,0),.07,DARK)

func pump():
	site("Pumping Station",-20,20.65,510)
	room(-6,0,0,11,9)
	for i in 3:
		var p=Vector3(2+i*2.8,0,-3)
		beam(p,p+UP*5.,1.28,"63796b")
		for y in [.5,4.5]:beam(p+UP*y,p+UP*(y+.18),1.33,RUST)
		solid(p+UP*2.5,Vector3(2.5,5,2.5))
		beam(p+UP*5.,p+UP*6.,.24,DARK)
		beam(p+UP*6.,Vector3(-1,6,-3),.24,DARK)
	label_plate("PUMP  /  02",origin+Vector3(-6,2.82,4.72),4.)
	for j in 110:
		var x=9+j*.43
		box(x,-.06,6,.415,.12,3,WOOD)
		if j%8==0:
			for s in [-1,1]:box(x,-.3,6+s*1.35,.15,2.6,.15,DARK)
	decks.append([Rect2(-11,514.5,47.3,3),20.65,0.,false])
	for j in 22:
		var x=56.5+j*.58
		var y=-minf(1.2,j*.056)
		box(x,y-.06,6,.57,.12,3,WOOD)
	decks.append([Rect2(36.21,514.5,12.9,3),20.65,0.,false,-.096])
	var lane=[Vector2(77,532),Vector2(216,511),Vector2(340,557),Vector2(450,525),Vector2(620,575)]
	# Keep distant poles out of the station bounds. Each bend culls independently.
	for i in lane.size()-1:
		for j in 8:
			var point=lane[i].lerp(lane[i+1],j/8.)
			if j%4==0:site("Flood markers %d-%d"%[i,j],point.x,20.,point.y)
			var p=Vector3(point.x,20.,point.y)
			beam(p-origin-UP,p-origin+UP*1.25,.09,DARK)
			beam(p-origin+UP*1.25,p-origin+UP*1.6,.1,PAINT)

func build(world):
	land=world
	rng.seed=182
	ball.radial_segments=9
	ball.rings=4
	ball.height=1.
	pole.height=1. # beam() scales this unit cylinder by the endpoint distance.
	pole.radial_segments=7
	pole.rings=0
	pole.top_radius=1.
	pole.bottom_radius=1.
	material.albedo_texture=preload("res://textures/terrain/grain.png")
	material.vertex_color_use_as_albedo=true
	material.roughness=1.
	material.albedo_color=Color(1.03,1.03,1.03)
	plants()
	station()
	tower()
	pump()
	wilderness()
	ruins()
	finish()


func wilderness():
	for z in [-380,80,300]:
		site("River Crossing",0,20.44,z)
		for i in 70:box(-14.+i*.4,-.06,0,.39,.12,3.3,WOOD)
		decks.append([Rect2(-14,z-1.65,28,3.3),20.44,0.,false])
		for s in [-1,1]:
			for i in 9:
				box(-14+i*3.5,-.45,s*1.55,.18,2.9,.18,DARK)
			beam(Vector3(-14,.86,s*1.55),Vector3(14,.86,s*1.55),.043,WOOD)
	# Both tips sit below the bank so a slow crouch can step onto the trunk.
	site("Windfall",520,20.34,226.5625)
	beam(Vector3(-15,-.73,0),Vector3(16,-.73,0),.78,"564632")
	decks.append([Rect2(505,225.99,31,1.14),20.34,0.,false])
	for i in 8:
		var v=Vector3(-11+i*3,-.42,0)
		beam(v,v+Vector3(1.3,.8,1.6 if i%2 else -1.6),.13,"695842")
	site("The Boneyard",620,20.87,575)
	for i in 13:
		var p=Vector3((i-6)*1.83,.13,sin(i*.57))
		shape(ball,p,Vector3(2.15,1.1,1.36),BONE)
		var radius=1.25+1.92*sin(PI*i/13.)
		for side in [-1,1]:
			var a=p
			for j in 9:
				var t=(j+1)*.29
				var b=p+Vector3(.94*sin(t),radius*sin(t)*1.28,side*radius*(1.-cos(t)))
				beam(a,b,.27-j*.016,BONE)
				a=b
		solid(p,Vector3(1.8,1.2,1.2))
	for i in 19:
		var a=Vector3(rng.randf_range(-19,19),.12,rng.randf_range(-10,10))
		beam(a,a+Vector3(rng.randf_range(1.,4.),.2,2),.16,BONE)
	site("The Nursery",620,49,-470)
	for off in [Vector3.ZERO,Vector3(-9,0,5),Vector3(11,0,-4),Vector3(-7,0,-9)]:
		for i in 32:
			var p=EAST.rotated(UP,i*2.4)
			beam(off+p*1.72+UP*.1,off+p.rotated(UP,.84)*1.8+UP*rng.randf_range(.1,.5),.136,WOOD)
		for i in 9:
			var p=EAST.rotated(UP,i*2.4)*sqrt(i)*.38
			shape(ball,off+p+UP*.29,Vector3(.41,.69,.42),"c2b886",Basis(EAST,p.z*.42))
	site("The Wreck",-632,28,498)
	var tilt=Basis(SOUTH,-.41)
	shape(ball,Vector3(0,1.,0),Vector3(4.,3.8,7.),"59604a",tilt)
	solid(UP,Vector3(3.4,3.,6))
	shape(ball,Vector3(.52,1.3,1.45),Vector3(3.46,2.71,4.7),"273537",tilt)
	for i in [-1,1]:
		beam(Vector3(.4,1.5,3.84),Vector3(i*1.5,1.86,1.62),.092,WOOD)
		beam(Vector3(i*2,0,2.76),Vector3(i*2,0,-3),.15,DARK)
	beam(Vector3(0,1,-2),Vector3(-2,1.77,-10),.57,"535745")
	beam(Vector3(-2,1.77,-10),Vector3(-2,4.1,-11),.33,RUST)
	beam(Vector3(0,1,0),Vector3(1.5,3.6,0),.24,DARK)
	for i in 4:
		var r=tilt*Basis(UP,i*PI/2.+.23)
		shape(cube,Vector3(1.5,3.6,0)+r*EAST*3.,Vector3(6.2,.084,.48),DARK,r)
		shape(cube,Vector3(1.5,3.6,0)+r*EAST*5.8,Vector3(.54,.09,.5),PAINT,r)
	for i in 13:
		shape(cube,Vector3(rng.randf_range(-10,10),.12,rng.randf_range(-6,7)),Vector3(1.6,.25,1.),RUST,Basis(UP,i)*tilt)
	site("The Ancients",-464,0,-508)
	var crowns=[]
	for i in 11:
		var v=EAST.rotated(UP,i*2.4)*(7+sqrt(i)*5.)
		v.y=land.h(v.x+origin.x,v.z+origin.z)
		var radius=rng.randf_range(1.45,2.35)
		beam(v-UP*2.,v+UP*21.,radius,"524033")
		solid(v+UP*9.,Vector3(radius*1.61,22,radius*1.61))
		for j in 8:
			var axis=EAST.rotated(UP,j*.785)
			beam(v+axis*(radius+3.)-UP*.56,v+axis*radius*.78+UP*4.,.64,"594631")
			beam(v+UP*16.,v+axis*6.+UP*21.,.58,"584431")
		crowns.append(Transform3D(Basis(UP,i).scaled(Vector3(2.7,1.,2.7)),origin+v+UP*11.))
	land.scatter(self,land.grove.meshes[3],crowns,0.)
	site("The Hollow",0,20,-606)
	for side in [-1,1]:
		for i in 6:
			var v=Vector3(side*(11.+i*4),1,-1+sin(i)*1.6)
			shape(ball,v,Vector3(9,18+i,10),"696960")
			solid(v,Vector3(6,14,7))
	# Accessible limestone recess to the east of the plunge pool.
	box(19,4,9,19,3,14,"68695a",true)
	for x in [11,27]:box(x,1,9,3,7,14,"55584a",true)
	box(19,1,3,16,7,2,"525147",true)
	var curtain=MeshInstance3D.new()
	curtain.mesh=QuadMesh.new()
	curtain.mesh.size=Vector2(14.,21.5)
	curtain.rotation.x=-.62
	curtain.position=origin+Vector3(0,8.,-6.5)
	curtain.material_override=ShaderMaterial.new()
	curtain.material_override.shader=preload("res://shaders/falls.gdshader")
	curtain.material_override.set_shader_parameter("noise_tex",preload("res://textures/terrain/turbulence.png"))
	add_child(curtain)
	for i in 25:
		shape(ball,Vector3(rng.randf_range(-7.,7.),0,rng.randf_range(-1.,1.)),Vector3(2.4,rng.randf_range(.45,1.45),2.3),"cbd6c8")


# One deterministic batch per plant type per streamed tile.
func decorate(node,q):
	var rand=RandomNumberGenerator.new()
	rand.seed=hash(q)^81501
	var ferns=[]
	var stalks=[]
	var lilies=[]
	var limbs=[]
	var crowns=[]
	var bark=[]
	for t in land.trees(q):
		if t.y>21.8 or t.w<.54:continue
		for j in 4:
			var tilt=Basis(UP,rand.randf()*TAU)*Basis(EAST,rand.randf_range(.5,1.3))
			limbs.append(Transform3D(tilt.scaled_local(Vector3(.32,.27,.32)*t.w),Vector3(t.x,t.y+rand.randf_range(3.,8.)*t.w,t.z)))
	for i in 380:
		var v=(Vector2(q)+Vector2(rand.randf(),rand.randf()))*land.TILE
		var p=land.ground(v.x,v.y)
		var turn=Basis(UP,v.x*2.)
		var c=land.zone(v.x,v.y)
		if p.y<19.85:
			if i%6==0 and v.y>180:
				p.y=20.032
				lilies.append(Transform3D(turn,p))
			continue
		if c.a>.16:continue
		if p.y<21.85:
			stalks.append(Transform3D(turn.scaled(Vector3.ONE*rand.randf_range(.67,1.52)),p))
		elif i<76 and c.r>.57:
			var size_=Vector3(rand.randf_range(.45,.99),rand.randf_range(.17,.41),.75)
			bark.append(Transform3D(turn.scaled_local(Vector3(.44,size_.y,.44)),p))
			crowns.append(Transform3D(turn.scaled_local(size_),p))
		elif i<225:
			ferns.append(Transform3D(turn.scaled(Vector3.ONE*rand.randf_range(.75,1.59)),p))
	land.scatter(node,land.grove.meshes[5],ferns,69.)
	land.scatter(node,land.grove.meshes[1],bark,93.)
	land.scatter(node,land.grove.meshes[4],crowns,93.)
	land.scatter(node,land.grove.meshes[0],limbs,115.)
	land.scatter(node,reeds,stalks,78.)
	land.scatter(node,pads,lilies,58.)

var reeds
var pads
func plants():
	var base=land.grove.surface(land.grove.petals())
	var leaves=land.grove.surface(land.grove.branch(preload("res://textures/foliage/fan.png")))
	for i in 5:
		var p=EAST.rotated(UP,i*2.4)*sqrt(i)*.38
		var high=1.3+rng.randf()*1.3
		for j in 5:
			var a=p+UP*(high*j/5.-.25)
			var b=a+UP*high/5.
			for k in 5:
				var v=EAST.rotated(UP,k*TAU/5.)
				var w=v.rotated(UP,TAU/5.)
				for pt in [a+v*.066,b+v*.058,a+w*.066,b+w*.058,a+w*.066,b+v*.058]:
					base.set_color(Color("8b9145") if pt.y>a.y else Color("393e1c"))
					base.set_normal(v)
					base.add_vertex(pt)
				if j in [2,4]:land.grove.blade(leaves,b,v,.51,.29,.11,-.12,1,.72)
	reeds=base.commit()
	leaves.commit(reeds)
	base=land.grove.surface(land.grove.petals())
	for i in 34:
		var p=EAST.rotated(UP,i*2.4)*sqrt(i)*.27
		var r=rng.randf_range(.066,.21)
		for j in 6:
			for pt in [p,p+EAST.rotated(UP,j*TAU/6.)*r,p+EAST.rotated(UP,(j+1)*TAU/6.)*r]:
				base.set_color(Color("879039") if i%2 else Color("546629"))
				base.set_normal(UP)
				base.add_vertex(pt)
	pads=base.commit()

# Vines hang in clumps along the roof line; angled fronds catch the sun.
func overgrowth(at,width,count):
	var vines=[]
	for i in count:
		var p=at+EAST*rng.randf_range(-width,width)
		var depth=rng.randf_range(.8,3.8)
		var q=p
		for j in 7:
			var v=p-UP*(j+1)*depth/7.+EAST*sin(j*.7+i)*.23
			beam(q,v,.022,"485029")
			var size_=.18+rng.randf()*.24
			vines.append(Transform3D(Basis(UP,i+.8*j).scaled(Vector3.ONE*size_),origin+v))
			q=v
	land.scatter(self,land.grove.meshes[6],vines,88.)

func skirt(x,z,radius,amount,margin):
	var leaves=[]
	for i in amount:
		var off=Vector2.from_angle(i*2.4)*rng.randf_range(radius*.69,radius)
		if absf(off.x)<margin:continue
		var p=land.ground(x+off.x,z+off.y)
		leaves.append(Transform3D(Basis(UP,i*2.2).scaled(Vector3.ONE*rng.randf_range(.71,1.76)),p))
	land.scatter(self,land.grove.meshes[5],leaves,104.)

func rainforest(title,points):
	# Keep the roots, trees and canopy of each clearing in local batches.
	site(title,points[0].x,0,points[0].y)
	var timber=[]
	for a in points:
		var p=land.ground(a.x,a.y)
		var scale_=rng.randf_range(1.69,2.48)
		var frame=Transform3D(Basis(UP,a.x).scaled(Vector3.ONE*scale_),p)
		timber.append(frame)
		solid(p-origin+UP*7,Vector3(1.28,15,1.28))
		for j in 7:
			var axis=EAST.rotated(UP,j*.9)
			beam(p-origin+UP*3.,p-origin+axis*2.-UP*.35,.33,"503e2c")
	land.scatter(self,land.grove.meshes[0],timber,0.)
	land.scatter(self,land.grove.meshes[3],timber,0.)

func ruins():
	rainforest("Station roots",[Vector2(-585,-40),Vector2(-560,-34),Vector2(-576,-32),Vector2(-555,-61),Vector2(-586,-57)])
	rainforest("Wreck roots",[Vector2(-645,504),Vector2(-621,510)])
	rainforest("Nursery roots",[Vector2(636,-455),Vector2(606,-457)])
	site("Vines",-570,60,-55)
	overgrowth(Vector3(0,6.78,7.55),10.,23)
	overgrowth(Vector3(-5,3.48,7.5),4.6,11)
	skirt(-570,-55,23,260,3.)
	skirt(-632,498,13,124,3.)
	skirt(620,-470,22,225,4.)
	skirt(620,575,22,125,8.)
	for i in 75:
		var x=rng.randf_range(-10.,10.)
		var y=6.5 if i%2 else 3.12
		var depth=rng.randf_range(.12,.46)
		box(x,y-depth*.5,7.155,.04+rng.randf()*.21,depth,.012,"505035")
	for i in 3:
		box(-7.+i*1.5,.54,10.+i,1.35,1.06,1.14,WOOD,true)
		for s in [-1,1]:
			box(-7.+i*1.5+s*.48,.54,10.+i,.09,1.13,1.2,DARK)
	for j in 14:
		var p=Vector3(-18.+rng.randf()*8.,0,16.+rng.randf()*9.)
		shape(cube,p+UP*.08,Vector3(1.9,.14,.9),DARK,Basis(UP,j*.6))
	site("Ravine",0,20,-606)
	var rocks=[]
	for i in 50:
		var x=rng.randf_range(-38,42)
		var z=rng.randf_range(-7,2)
		if absf(x)<9:continue
		var height=rng.randf_range(10,23)
		rocks.append(Transform3D(Basis(UP,i).scaled(Vector3(6,height,5)),origin+Vector3(x,-1,z)))
	for j in 10:
		shape(ball,Vector3(10+j*2.,5.2,14.+sin(j)),Vector3(5.,4.+sin(j),7.),"56594c",Basis(UP,j))
		for side in [-1,1]:
			shape(ball,Vector3(19+side*8.,1.,6+j),Vector3(4.,9.,5.),"52574a",Basis(UP,j))
	for i in [-1,1]:
		for j in 3:
			rocks.append(Transform3D(Basis(UP,j).scaled(Vector3(3,6,3)),origin+Vector3(19+8*i,0,8+j*3)))
	land.scatter(self,land.grove.meshes[10],rocks,0.)
	overgrowth(Vector3(19,5.6,16.25),9.,17)
