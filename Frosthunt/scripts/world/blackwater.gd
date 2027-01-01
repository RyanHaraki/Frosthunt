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
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)

func finish():
	if marker:
		marker.mesh=st.commit()
		marker.visibility_range_end=land.SIGHT+marker.get_aabb().size.length()*.5+5.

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

# The painted sites include irregular basalt, ice, overhangs and props
# extending beyond the authored boxes. Keep their mesh BVHs for sweeps.
var site_geometry=[]
var site_cells={}
func crosses_model(a:Vector3,b:Vector3)->bool:
	var k=key(a)
	if not site_cells.has(k) or a==b:return false
	for site in site_cells[k]:
		if not site[0].has_point(a):continue
		# Deck routing and step-up onto a pier use the authored solids.
		if on_deck(b):return false
		for y in [.28,.88,1.48]:
			var offset=UP*y-site[1]
			var hit=site[2].intersect_segment(a+offset,b+offset)
			if not hit.is_empty() and absf(hit.normal.y)<.72:return true
	return false

func blocked(a,b):
	if crosses_stairs(a,b):return true
	for site in site_geometry:
		if site[0].intersects_segment(a,b)!=null and not site[2].intersect_segment(a-site[1],b-site[1]).is_empty():return true
	var lo=key(a.min(b))
	var hi=key(a.max(b))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var k=Vector2i(x,z)
			if bins.has(k):
				for box in bins[k]:
					if box.intersects_segment(a,b)!=null:return true
	return false

# A height field alone cannot represent both the camp and its roof.
# Use the same diagonal as the two triangles in each Blender quad.
var cap=[]
var cap_origin=Vector3.ZERO
func cap_height(v:Vector2)->float:
	if cap.is_empty():return -INF
	var x=v.x-cap_origin.x
	var z=v.y-cap_origin.z
	if z < -17. or z > 10. or x<cap[0][0].x or x>cap[-1][0].x:return -INF
	var width=cap[1][0].x-cap[0][0].x
	var index=min(int((x-cap[0][0].x)/width),cap.size()-2)
	var left=cap[index]
	var right=cap[index+1]
	var u=(x-left[0].x)/width
	var top=-INF
	for j in left.size()-1:
		var a:Vector3=left[j].lerp(right[j],u)
		var b:Vector3=left[j].lerp(right[j+1],u)
		var c:Vector3=left[j+1].lerp(right[j+1],u)
		for edge in 2:
			if absf(b.z-a.z)>.00001 and z>=minf(a.z,b.z) and z<=maxf(a.z,b.z):
				top=maxf(top,lerpf(a.y,b.y,(z-a.z)/(b.z-a.z)))
			a=b
			b=c
	return top+cap_origin.y

func on_deck(p):
	var point=Vector2(p.x,p.z)
	if absf(cap_height(point)-p.y)<.01:return true
	for d in decks:
		if d[0].has_point(point) and absf(deck_height(d,point)-p.y)<.01:return true
	return false

func deck_height(d,v):
	var offset=v-d[0].position
	return d[1]+offset.y*d[2]+(offset.x*d[4] if d.size()>4 else 0.)

func resolve(p,hunter):
	var base=land.h(p.x,p.z)
	var foot=p.y if hunter else base
	var v=Vector2(p.x,p.z)
	var roof=cap_height(v)
	if roof>base and foot>=roof-.45:
		return Vector3(p.x,roof,p.z)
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
		var floor_y=deck_height(d,v)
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

const SITES=preload("res://models/blackwater/sites.gd").DATA
const MODELS=preload("res://models/blackwater/sites.glb")

func landmark_offsets():return LANDMARKS

func install_sites(items=SITES,models=MODELS,extra={}):
	var source=models.instantiate()
	var finishes=extra.duplicate()
	for key_name in ["surfaces","details","records"]:
		var mat=StandardMaterial3D.new()
		mat.albedo_texture=preload("res://models/blackwater/surfaces.png") if key_name=="surfaces" else preload("res://models/blackwater/details.png") if key_name=="details" else preload("res://models/blackwater/records.png")
		mat.vertex_color_use_as_albedo=true
		mat.roughness=1.
		mat.emission_enabled=true
		mat.emission_texture=mat.albedo_texture
		mat.emission=Color.WHITE
		mat.emission_energy_multiplier=.21 if key_name=="details" else .095
		mat.metallic_specular=0.
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		finishes[key_name]=mat
	for id in items:
		var item=items[id]
		var p=item.origin
		origin=Vector3(p[0],p[1],p[2])
		if item.has("cap"):
			cap_origin=origin
			for column in item.cap:
				var strip=PackedVector3Array()
				for pt in column:strip.append(Vector3(pt[0],pt[1],pt[2]))
				cap.append(strip)
		var model=source.get_node(id)
		model.owner=null
		source.remove_child(model)
		model.name=item.title
		model.position=origin
		# The moving mammoth herd has its own dynamic colliders.
		if not item.has("size"):
			var bounds=model.mesh.get_aabb()
			bounds.position+=origin
			var site_data=[bounds.grow(2.),origin,model.mesh.generate_triangle_mesh()]
			site_geometry.append(site_data)
			var lo=key(site_data[0].position)
			var hi=key(site_data[0].end)
			for x in range(lo.x,hi.x+1):
				for z in range(lo.y,hi.y+1):
					var k=Vector2i(x,z)
					if not site_cells.has(k):site_cells[k]=[]
					site_cells[k].append(site_data)
		model.visibility_range_end=land.SIGHT+model.get_aabb().size.length()*.5+5.
		for i in model.mesh.get_surface_count():
			var mat=model.mesh.surface_get_material(i)
			model.set_surface_override_material(i,finishes[mat.resource_name])
		add_child(model)
		for b in item.boxes:
			solid(Vector3(b[0],b[1],b[2]),Vector3(b[3],b[4],b[5]))
		for d in item.decks:
			decks.append([Rect2(origin.x+d[0],origin.z+d[1],d[2],d[3]).grow(.001),origin.y+d[4],d[5],d[6],d[7] if d.size()>7 else 0.])
			if d[6] and d[5]!=0:stairs.append(decks[-1])
			if id=="Pump" and d[1]>=4.49:pier.append(decks[-1])
		for l in item.lights:
			var lamp=OmniLight3D.new()
			lamp.position=origin+Vector3(l[0],l[1],l[2])
			lamp.omni_range=l[3]
			lamp.light_energy=l[4]
			lamp.light_color=Color("ffdd99")
			lamp.distance_fade_enabled=true
			lamp.distance_fade_begin=24.
			lamp.distance_fade_length=12.
			add_child(lamp)
	source.free()

func flood_markers():
	var lane=[Vector2(77,532),Vector2(216,511),Vector2(340,557),Vector2(450,525),Vector2(620,575)]
	# Keep distant poles out of the station bounds. Each bend culls independently.
	for i in lane.size()-1:
		for j in 8:
			var point=lane[i].lerp(lane[i+1],j/8.)
			if j%4==0:site("Flood markers %d-%d"%[i,j],point.x,20.,point.y)
			var p=Vector3(point.x,20.,point.y)
			solid(p-origin+UP*.3,Vector3(.18,2.6,.18))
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
	install_sites()
	flood_markers()
	wilderness()
	ruins()
	finish()
	build_routes()


const UPPER_POOL=Vector3(-464,77.91,-525)
const POOL_SIZE=Vector2(12,14)
func water_level(p):
	var offset=Vector2(p.x-UPPER_POOL.x,p.z-UPPER_POOL.z).abs()
	return UPPER_POOL.y if offset.x<POOL_SIZE.x*.5 and offset.y<POOL_SIZE.y*.5 else 20.

func wilderness():
	for z in [-380,80,300]:
		site("River Crossing",0,20.47,z)
		for i in 70:box(-13.8+i*.4,-.06,0,.39,.12,3.3,WOOD)
		decks.append([Rect2(-14,z-1.65,28,3.3),20.47,0.,false])
		for s in [-1,1]:
			var slope=-s*.16
			var start=14. if s>0 else -15.
			decks.append([Rect2(start,z-1.65,1.,3.3),20.47 if s>0 else 20.31,0.,false,slope])
			shape(cube,Vector3(s*14.5,-.15,0),Vector3(1.02,.14,3.3),WOOD,Basis(SOUTH,atan(slope)))
			for i in 9:
				box(-14+i*3.5,-.45,s*1.55,.18,2.9,.18,DARK,true)
				if i<8:
					var x=-14+i*3.5
					shape(cube,Vector3(x+1.75,.44,s*1.55),Vector3(3.5,.14,.11),DARK,Basis(SOUTH,.218 if i%2 else -.218))
			box(0,-.19,s*1.47,28,.22,.25,DARK)
			solid(Vector3(0,.86,s*1.55),Vector3(28,.086,.086))
			beam(Vector3(-14,.86,s*1.55),Vector3(14,.86,s*1.55),.043,WOOD)
	# Both tips sit below the bank so a slow crouch can step onto the trunk.
	site("Windfall",520,20.34,226.5625)
	beam(Vector3(-15,-.73,0),Vector3(16,-.73,0),.78,"564632")
	decks.append([Rect2(505,225.99,31,1.14),20.34,0.,false])
	for i in 8:
		var v=Vector3(-11+i*3,-.42,0)
		beam(v,v+Vector3(1.3,.8,1.6 if i%2 else -1.6),.13,"695842")
	# Streamed canopy above the sculpted buttress roots.
	var crowns=[]
	for tree in [Vector2(-10,6),Vector2(11,6),Vector2(-8,-8),Vector2(9,-11),Vector2(17,-1),Vector2(-18,-4),Vector2(-16,15),Vector2(16,16),Vector2(-16,-17),Vector2(9,-19)]:
		crowns.append(Transform3D(Basis(UP,tree.x).scaled(Vector3(3.,1.4,3.)),Vector3(-464+tree.x,89,-508+tree.y)))
	land.scatter(self,land.grove.meshes[3],crowns,0.)
	var pool=MeshInstance3D.new()
	pool.mesh=PlaneMesh.new()
	pool.mesh.size=POOL_SIZE
	pool.material_override=land.water
	pool.position=UPPER_POOL
	pool.visibility_range_end=land.SIGHT+pool.get_aabb().size.length()*.5+5.
	add_child(pool)
	cascade()

var waterfall=Vector3(0,20,-606)

func cascade_mesh(surface,label,shader,priority):
	var node=MeshInstance3D.new()
	node.name=label
	surface.index()
	node.mesh=surface.commit()
	node.position=waterfall
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=land.SIGHT+node.get_aabb().size.length()*.5+5.
	node.material_override=ShaderMaterial.new()
	node.material_override.render_priority=124+priority
	node.material_override.shader=shader
	if shader==preload("res://shaders/spray.gdshader"):
		node.material_override.set_shader_parameter("atlas",preload("res://textures/terrain/mist.png"))
		node.extra_cull_margin=9.
	else:
		node.material_override.set_shader_parameter("noise_tex",preload("res://textures/terrain/turbulence.png"))
	add_child(node)

# UV.y measures flight time. Each stream fans out and accelerates after the lip.
func spill(mesh,impacts,x,width,drift,speed,upper):
	var last=[]
	for i in range(-4,25):
		var t=i/24.
		var air=maxf(0.,t)
		var row=[]
		for j in 19:
			var u=j/18.
			var source=x+(u-.5)*width
			var side=source+drift*air+(u-.5)*width*.38*air*air
			var ripple=.13*sin(source*4.)+.09*cos(source*1.7)
			var y=13.76 if upper else 9.32-.11*(source+4)+.15*cos(source)
			var z=-7.86 if upper else -2.48+.41*sin(source*.74)
			z+=ripple+minf(t,0.)*29.+(speed+.46*cos(source*2.1))*air
			y+=ripple*.56-minf(t,0.)*3.1-air*1.28-air*air*(3.68 if upper else y-1.02)
			row.append([Vector3(side,y,z),Vector2(u,t),Vector2(source,width)])
			if j>0 and last:
				for v in [last[j-1],row[j-1],row[j],last[j-1],row[j],last[j]]:
					mesh.set_uv(v[1])
					mesh.set_uv2(v[2])
					mesh.add_vertex(v[0])
		last=row
	# Follow the actual folded lip of each landing, including the side streams.
	if not upper:
		var previous=null
		for v in last:
			var point=Vector3(v[0].x,.19,v[0].z)
			if previous==null or previous.distance_to(point)>.42:
				impacts.append(point)
				previous=point

func cascade(terrain_banks=false):
	var impacts=[]
	var ribbons=SurfaceTool.new()
	ribbons.begin(Mesh.PRIMITIVE_TRIANGLES)
	spill(ribbons,impacts,-6.,5.,.95,3.6,true)
	spill(ribbons,impacts,-4.4,4.65,1.1,6.1,false)
	spill(ribbons,impacts,-8.2,2.65,.2,4.8,false)
	spill(ribbons,impacts,-10.2,.91,-.52,3.3,false)
	spill(ribbons,impacts,-1.32,1.98,1.26,5.1,false)
	spill(ribbons,impacts,.69,.77,1.52,3.6,false)
	cascade_mesh(ribbons,"Hollow cascade",preload("res://shaders/falls.gdshader"),1)
	var spray=SurfaceTool.new()
	spray.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Separate lifetimes and motion, one static batch. UV2 stores the layer
	# and phase. Vertex colour supplies independent random values per quad.
	var random=RandomNumberGenerator.new()
	random.seed=606
	var counts=[384,64] # droplet bursts and soft puffs
	# Cut transparent corners off the large sprites to reduce overdraw.
	var quad=[Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(1,0)]
	var octagon=[]
	for i in range(1,7):
		for j in [0,i,i+1]:
			octagon.append(Vector2(.5,.5)+Vector2.from_angle((j+.5)*TAU/8.)*.48)
	# Keep a continuous layer of whitewater below the transient spray.
	for point in impacts:
		spray.set_uv2(Vector2(2.,random.randf()))
		spray.set_color(Color(random.randf(),random.randf(),random.randf(),1.))
		for uv in octagon:
			spray.set_uv(uv)
			spray.add_vertex(point)
	random.seed=606
	for layer in counts.size():
		for i in counts[layer]:
			var burst=floori(i/12.)
			var upper=(burst if layer==0 else i)%8==0
			var dx=random.randf_range(-5.1,5.1)
			if layer==0:dx=4.83*sin(burst*2.4)+dx*.06
			var at=Vector3(-4.+dx,.04,4.03-.052*dx*dx)
			if upper:at=Vector3(-5.+dx*.36,9.2,-3.8)
			at.z+=random.randf_range(-.52,.52)
			# Droplets launch in small groups. Shuffle the other layers.
			var phase=random.randf()
			if layer==0:
				phase=fmod(burst*.618+random.randf()*.09,1.)
			spray.set_uv2(Vector2(layer,phase))
			var seeds=Color(random.randf(),random.randf(),random.randf(),random.randf())
			if layer==0:seeds.r=fmod(burst*.378,1.)
			spray.set_color(seeds)
			for uv in (quad if layer==0 else octagon):
				spray.set_uv(uv)
				spray.add_vertex(at)
	cascade_mesh(spray,"Hollow spray",preload("res://shaders/spray.gdshader"),2)
	random.seed=607 # Keep the bank foliage independent of particle counts.
	var leaves=[]
	if terrain_banks:
		for patch in [Vector2(-25,-6),Vector2(-19,-9),Vector2(-13,-7),Vector2(-16,2),Vector2(2,-7),Vector2(8,-4),Vector2(18,1),Vector2(25,-5)]:
			for i in 21:
				var offset=patch+Vector2.from_angle(i*2.4)*random.randf_range(.3,5.)
				var root=land.ground(waterfall.x+offset.x,waterfall.z+offset.y)
				if root.y<20.1 or absf(offset.x+5.)<6.:continue
				leaves.append(Transform3D(Basis(UP,i*2.2).scaled(Vector3.ONE*random.randf_range(.74,2.12)),root))
	for i in (0 if terrain_banks else 72):
		var x=-14.+20.*i/72.
		var p=Vector3(x,13.08+maxf(0.,absf(x+6.)-2.)*.35,-8.55)
		if absf(x+6.)<2.8:continue
		if i%2 and (x<-10.6 or x>1.4):
			p=Vector3(x,8.84-.11*(x+4.),-3.12)
		leaves.append(Transform3D(Basis(UP,i*2.4).scaled(Vector3.ONE*(1.4+.6*sin(i))),waterfall+p))
	for i in 80:
		var x=random.randf_range(6.2,8.1) if i%2 else random.randf_range(-16.,-11.)
		var p=land.ground(waterfall.x+x,waterfall.z+random.randf_range(1.,17.))
		if p.y>(20.04 if terrain_banks else 19.88):
			leaves.append(Transform3D(Basis(UP,i*1.8).scaled(Vector3.ONE*random.randf_range(.7,2.7)),p))
	land.scatter(self,land.grove.meshes[5],leaves,115.)

# One deterministic batch per plant type per streamed tile.
var layouts={}
func layout(q):
	if layouts.has(q):return layouts[q]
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
	layouts[q]={ferns=ferns,bark=bark,crowns=crowns,limbs=limbs,bamboo=stalks,lilies=lilies}
	return layouts[q]

func decorate(node,q):
	var batch=layout(q)
	land.scatter(node,land.grove.meshes[5],batch.ferns,69.)
	land.scatter(node,land.grove.meshes[1],batch.bark,93.)
	land.scatter(node,land.grove.meshes[4],batch.crowns,93.)
	land.scatter(node,land.grove.meshes[0],batch.limbs,115.)
	land.scatter(node,bamboo,batch.bamboo,land.SIGHT+land.TILE*.72)
	land.scatter(node,pads,batch.lilies,58.)

var bamboo
var pads
func plants():
	bamboo=preload("res://scripts/world/bamboo.gd").mesh(land.grove)
	# Preserve the existing pad and wilderness seeds.
	for i in 5:rng.randf()
	var base=land.grove.surface(land.grove.petals())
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
		var scale_factor=rng.randf_range(.71,1.76)
		if land.reserve==land.ASHLANDS and p.y<20.:continue
		leaves.append(Transform3D(Basis(UP,i*2.2).scaled(Vector3.ONE*scale_factor),p))
	land.scatter(self,land.grove.meshes[5],leaves,104.)

func rainforest(points):
	# Keep the roots, trees and canopy of each clearing in local batches.
	var timber=[]
	for a in points:
		var p=land.ground(a.x,a.y)
		var scale_=rng.randf_range(1.69,2.48)
		var frame=Transform3D(Basis(UP,a.x).scaled(Vector3.ONE*scale_),p)
		timber.append(frame)
		var width=scale_*.89
		solid(p-origin+UP*7,Vector3(width,15,width))
	land.scatter(self,land.grove.meshes[0],timber,0.)
	land.scatter(self,land.grove.meshes[3],timber,0.)

func ruins():
	rainforest([Vector2(-586,-43),Vector2(-555,-34),Vector2(-582,-32),Vector2(-555,-61),Vector2(-586,-57)])
	rainforest([Vector2(-645,504),Vector2(-621,510)])
	rainforest([Vector2(639,-453),Vector2(606,-457)])
	site("Vines",-570,60,-55)
	overgrowth(Vector3(0,6.78,7.55),10.,23)
	overgrowth(Vector3(-5,3.48,7.5),4.6,11)
	skirt(-570,-55,23,260,3.)
	skirt(-632,498,13,124,3.)
	skirt(620,-470,22,225,4.)
	skirt(620,-470,14,110,5.)
	skirt(-464,-508,10,140,4.)
	skirt(-464,-508,21,230,4.)
	site("Canopy",-464,78,-508)
	overgrowth(Vector3(0,4.58,10.),3.,15)
	overgrowth(Vector3(0,4.58,-10.),3.,12)
	skirt(620,575,22,125,8.)
	site("Cliff vines",0,20,-606)
	overgrowth(Vector3(19,6,15.2),8.,14)

# Intersect the actual sloping tread plane, including its thickness.
func crosses_stairs(a,b):
	for d in stairs:
		if not d[0].intersects(Rect2(Vector2(a.x,a.z),Vector2(b.x-a.x,b.z-a.z)).abs().grow(.001)):continue
		var y0=a.y-deck_height(d,Vector2(a.x,a.z))
		var y1=b.y-deck_height(d,Vector2(b.x,b.z))
		if minf(y0,y1)>.08 or maxf(y0,y1)<-.18:continue
		var local=Vector3(a.x,y0,a.z)
		var end=Vector3(b.x,y1,b.z)
		var rect=d[0]
		var slab=AABB(Vector3(rect.position.x,-.18,rect.position.y),Vector3(rect.size.x,.26,rect.size.y))
		if slab.intersects_segment(local,end)!=null:return true
	return false

# The pump pier stands above shallow water. Only allow a pull-up onto
# its open edges. Walls, railings and the sump remain solid.
func pier_edge(a,b):
	if absf(b.y-a.y)>1.48:return false
	for d in pier:
		var r=d[0]
		if r.has_point(Vector2(a.x,a.z))!=r.has_point(Vector2(b.x,b.z)):
			return on_deck(a if a.y>b.y else b)
	return false

var pier=[]
var stairs=[]
var routes=[]
func build_routes(names=["Post","Station"],items=SITES):
	# Two separate levels can occupy one cell. Join them only where
	# successive steps agree in height, including both stair landings.
	for id in names:
		var base=get_node(items[id].title).position
		var graph=AStar3D.new()
		var grid={}
		for z in range(-10,28):
			for x in range(-19,20):
				var p=base+Vector3(x*.75,0,z*.75)
				var cell=Vector2i(x,z)
				var levels=[land.h(p.x,p.z)]
				for d in decks:
					if not d[3] or not d[0].has_point(Vector2(p.x,p.z)):continue
					var y=deck_height(d,Vector2(p.x,p.z))
					if y>levels[0]+.26:levels.append(y)
				grid[cell]=[]
				for y in levels:
					p.y=y
					var q=land.walk(p,true)
					if q.distance_to(p)>.26:continue
					var index=graph.get_point_count()
					graph.add_point(index,q)
					grid[cell].append(index)
					for offset in [Vector2i.LEFT,Vector2i.UP,Vector2i(-1,-1),Vector2i(1,-1)]:
						for prev in grid.get(cell+offset,[]):
							var other=graph.get_point_position(prev)
							if absf(other.y-q.y)>.48:continue
							if blocked(q+UP*.45,other+UP*.45):continue
							if land.walk(q.lerp(other,.5),true).distance_to(q.lerp(other,.5))>.085:continue
							graph.connect_points(index,prev)
		routes.append([base,graph])

func near_structure(a,b):
	for pair in routes:
		if a.distance_squared_to(pair[0])<=21.*21. and b.distance_squared_to(pair[0])<=26.*26.:return true
	return false

func pursuit_path(a,b):
	for pair in routes:
		var base=pair[0]
		if a.distance_squared_to(base)>21.*21. or b.distance_squared_to(base)>26.*26.:continue
		var g=pair[1]
		var start=g.get_closest_point(a)
		var end=g.get_closest_point(b)
		if g.get_point_position(start).distance_to(a)>1.25:continue
		return g.get_point_path(start,end)
	return PackedVector3Array()
