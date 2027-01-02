extends Node3D
var range_lane=Rect2()
var CELL=3.90625
var extent=2000.
var population=24
var paired=12
var district
const BASIN=4
const ASHLANDS=5
const FRONTIER=6
var TILE=125.
var heights=PackedFloat32Array()
var tiles={}
var forest={}
var trunks={}
func nearby(p):
	var q=tile(p)
	if not trunks.has(q):
		var bins={}
		for t in trees(q):
			var key=Vector2i(floori(t.x/10.),floori(t.z/10.))
			if not bins.has(key):bins[key]=[]
			bins[key].append(t)
		trunks[q]=bins
	var bins=trunks[q]
	var list=[]
	for x in range(floori((p.x-.8)/10.),floori((p.x+.8)/10.)+1):
		for z in range(floori((p.z-.8)/10.),floori((p.z+.8)/10.)+1):
			var k=Vector2i(x,z)
			if bins.has(k):list.append_array(bins[k])
	return list
var water
# Stable IDs are shared by the menu, command line, replay and network.
const RESERVES={
	0:["Frostpine Valley","Cretaceous","Lake islands and highland trails","terrain"],
	BASIN:["Blackwater Basin","Meridian 01","Jungle ruins and drowned forest","maps/blackwater"],
	ASHLANDS:["The Ashlands","Late Cretaceous","Basalt coast and volcanic rim","maps/ashlands"],
	FRONTIER:["The Frozen Frontier","Pleistocene","Glacial passes and mammoth steppe","maps/frontier"]
}
# Half width in metres, raptor count, number hunting in pairs.
const SETTINGS={BASIN:[800.,12,0],ASHLANDS:[1500.,20,0],FRONTIER:[1000.,14,0]}
var reserve=-1
var climates:Image
var atlas:Texture2D
static func map_image(index):
	if index==0:return preload("res://textures/ui/atlas.png")
	var folder=RESERVES[index][3]
	return load("res://textures/"+folder+"/atlas.png")

func load_ground(index):
	if reserve==index:return
	reserve=index
	var settings=SETTINGS.get(index,[2000.,24,12])
	extent=settings[0]
	population=settings[1]
	paired=settings[2]
	CELL=extent/512.
	# 32 complete heightfield cells per volcanic tile. No fractional seams.
	TILE=32.*CELL if index==ASHLANDS else 125.
	# Tall grass also has a layer of smaller ferns at its base.
	var understory=grove.meshes[5].surface_get_material(0)
	var basin_fern=preload("res://textures/foliage/basin_fern.png")
	var basin_reeds=preload("res://textures/foliage/basin_reeds.png")
	reeds.set_shader_parameter("leaf",basin_reeds if index==BASIN else preload("res://textures/foliage/reed.png"))
	fronds.set_shader_parameter("leaf",basin_fern if index==BASIN else preload("res://textures/foliage/fan.png"))
	understory.set_shader_parameter("leaf",basin_fern if index==BASIN else preload("res://textures/foliage/fern.png"))
	for material in [reeds,fronds,understory]:
		material.set_shader_parameter("open_blades",index==BASIN)
	earth.set_shader_parameter("volcanic",index==ASHLANDS)
	earth.set_shader_parameter("frozen",index==FRONTIER)
	reeds.set_shader_parameter("frozen",index==FRONTIER)
	for layer in horizon.get_children():
		layer.mesh.surface_get_material(0).set_shader_parameter("frozen",index==FRONTIER)
	horizon.visible=index not in [ASHLANDS,FRONTIER]
	if e.sky:
		e.sky.sky_material.set_shader_parameter("winter",index==FRONTIER)
	if index==FRONTIER:
		var alpine=preload("res://textures/maps/frontier/alpine.png")
		e.sky.sky_material.set_shader_parameter("alpine",alpine)
		earth.set_shader_parameter("alpine",alpine)
	earth.set_shader_parameter("span",extent*2.)
	earth.set_shader_parameter("blackwater",index==BASIN)
	if water:water.set_shader_parameter("blackwater",index==BASIN)
	if district:
		district.queue_free()
		district=null
	if e.sky:
		e.sky.sky_material.set_shader_parameter("tint",{0:Vector3.ONE,BASIN:Vector3(.91,1.,.88),ASHLANDS:Vector3(1.25,.68,.43),FRONTIER:Vector3(1.09,.86,1.08)}[index])
	for node in tiles.values():node.queue_free()
	for cache in [tiles,forest,trunks,undergrowth,formations,stone_tiles,stone_cells,canopy,cover_bins,bamboo_sites,fern_sites]:cache.clear()
	last=Vector2i(-999,-999)
	var folder="res://textures/"+RESERVES[index][3]+"/"
	var zones=preload("res://textures/terrain/zones.png") if index==0 else load(folder+"zones.png")
	climates=zones.get_image()
	earth.set_shader_parameter("zones",zones)
	atlas=map_image(index)
	var altitude=preload("res://textures/terrain/altitude.png") if index==0 else load(folder+"altitude.png")
	var im=altitude.get_image()
	im.convert(Image.FORMAT_RGB8)
	var bytes=im.get_data()
	heights.resize(1025*1025)
	for i in heights.size():
		var y=(bytes[i*3]*256+bytes[i*3+1])*.005
		# Ease the summit into the skyline without changing the lower valleys.
		var excess=maxf(0.,y-140.)
		heights[i]=minf(y,140.)+excess/(1.+excess/130.)
	shore.resize(1025*1025)
	for i in shore.size():shore[i]=bytes[i*3+2]
	upload_relief()
	earth.set_shader_parameter("shore",ImageTexture.create_from_image(Image.create_from_data(1025,1025,false,Image.FORMAT_R8,shore)))
	build_grid()
	if index in [BASIN,ASHLANDS,FRONTIER]:
		match index:
			FRONTIER:district=preload("res://scripts/world/frontier.gd").new()
			ASHLANDS:district=preload("res://scripts/world/ashlands.gd").new()
			BASIN:district=preload("res://scripts/world/blackwater.gd").new()
		add_child(district)
		district.build(self)

var e=Environment.new()
var sun=DirectionalLight3D.new()
const SIGHT=192.
# More view distance must not extend predator detection.
const IDENTIFY=128.
var sight=SIGHT
var undergrowth={}
var formations={}
func columns(q):
	if formations.has(q):return formations[q]
	var rng=RandomNumberGenerator.new()
	rng.seed=8711+hash(q)
	var caps=[]
	for i in 26:
		var x=(q.x+rng.randf_range(.048,.952))*TILE
		var z=(q.y+rng.randf_range(.048,.952))*TILE
		var biome=zone(x,z)
		var red=biome.g>.54 and reserve!=FRONTIER
		if reserve==FRONTIER and i>3:continue
		if not red and biome.b<.26 and (i>4 or biome.r>.43):continue
		if h(x,z)<21 or biome.a>.08 or (abs(x)<45 and abs(z)<45):continue
		var size_=rng.randf_range(1.08,3.18)
		var tall=rng.randf_range(1.52,4.19) if red else rng.randf_range(.67,1.96)
		caps.append([Vector2(x,z),size_,size_*tall,red])
	# Isolated granite outcrops, with smaller stones at the foot of some faces.
	rng.seed=hash(q)^0x47a3
	for i in 5:
		var pt=(Vector2(q)+Vector2(rng.randf_range(.07,.93),rng.randf_range(.07,.93)))*TILE
		if pt.length_squared()<45.*45. or zone(pt.x,pt.y).g>.54:continue
		var radius=rng.randf_range(.86,2.48)
		var axis=Vector2.from_angle(rng.randf()*TAU)
		for j in (2 if rng.randf()<.46 else 1):
			var b=pt+axis*(j*radius*1.55)
			var pos=ground(b.x,b.y)
			if pos.y<21. or zone(b.x,b.y).a>.08 or gradient(pos).length_squared()>.65:continue
			var r=radius if j==0 else radius*.49
			var overlap=false
			for cap in caps:
				if b.distance_to(cap[0])<r+cap[1]+.16:
					overlap=true
					break
			if not overlap:caps.append([b,r,r*rng.randf_range(.73,1.42),false])
	if range_lane.has_area():caps=caps.filter(func(cap):return not range_lane.grow(4.).has_point(cap[0]))
	formations[q]=caps
	return caps
# Draw and collide with the same seeded instances, even on a headless host
# that never loads the remote hunter's render tiles.
class Stone:
	var kind:int
	var frame:Transform3D
	var inverse:Transform3D
	var bounds:AABB
	var edges:PackedVector3Array
	var faces:TriangleMesh

	func push(p:Vector3,pad:float)->Vector3:
		# Project the actual footprint onto its closest separating plane.
		if absf(p.x-bounds.get_center().x)>bounds.size.x*.5+pad or absf(p.z-bounds.get_center().z)>bounds.size.z*.5+pad:return p
		var local=inverse*p
		var scale_x=frame.basis.x.length()
		var depth=INF
		var outward=Vector3.ZERO
		for edge in edges:
			var gap=(edge.y-local.x*edge.x-local.z*edge.z)*scale_x+pad
			if gap<=0.:return p
			if gap<depth:
				depth=gap
				outward=Vector3(edge.x,0,edge.z)
		return p+(frame.basis*outward).normalized()*(depth+.0003)

	# Probe the mesh under the inside boot, including the rounded shoulder.
	func footing(p:Vector3)->float:
		var center=frame.origin
		center.y=p.y
		var at=p.move_toward(center,.21)
		var hit=faces.intersect_segment(inverse*Vector3(at.x,bounds.end.y+.01,at.z),
			inverse*Vector3(at.x,bounds.position.y-.01,at.z))
		if hit.is_empty():return -INF
		return (frame*hit.position).y

	# Clip a horizontal path against the same expanded hull as push().
	# If already inside the steering margin, permit motion away from it.
	func clearance(p:Vector3,dir:Vector3,reach:float,pad:float)->float:
		var local=inverse*p
		var velocity=inverse.basis*dir
		var margin=pad/frame.basis.x.length()
		var entry=-INF
		var exit=reach
		var nearest=INF
		var leaving=false
		for edge in edges:
			var gap=edge.y+margin-local.x*edge.x-local.z*edge.z
			var rate=velocity.x*edge.x+velocity.z*edge.z
			if gap<nearest:
				nearest=gap
				leaving=rate>=0.
			if rate<-.00001:entry=maxf(entry,gap/rate)
			elif rate>.00001:exit=minf(exit,gap/rate)
			elif gap<=0.:return reach
			if entry>=exit or exit<=0.:return reach
		if entry<0. and leaving:return reach
		return maxf(0.,entry)

	func blocks(a:Vector3,b:Vector3)->bool:
		if bounds.intersects_segment(a,b)==null:return false
		return not faces.intersect_segment(inverse*a,inverse*b).is_empty()

var stone_tiles={}
var stone_cells={}
var stone_shapes={}
func stone(kind,frame):
	if not stone_shapes.has(kind):
		var mesh=grove.meshes[kind]
		var footprint=PackedVector2Array()
		for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			footprint.append(Vector2(v.x,v.z))
		var hull=Geometry2D.convex_hull(footprint)
		var planes=PackedVector3Array()
		for i in hull.size()-1:
			var normal=(hull[i+1]-hull[i]).orthogonal().normalized()
			if normal.dot(hull[i])<0.:normal=-normal
			planes.append(Vector3(normal.x,normal.dot(hull[i]),normal.y))
		stone_shapes[kind]=[planes,mesh.generate_triangle_mesh()]
	var rock=Stone.new()
	rock.kind=kind
	rock.frame=frame
	rock.inverse=frame.affine_inverse()
	rock.bounds=frame*grove.meshes[kind].get_aabb()
	rock.edges=stone_shapes[kind][0]
	rock.faces=stone_shapes[kind][1]
	return rock

func stones(q):
	if stone_tiles.has(q):return stone_tiles[q]
	var rocks=[]
	for cap in columns(q):
		var p=cap[0]
		var kind=[9,11,11,12,12][int(abs(p.x*7))%5] if cap[3] else 10
		var frame=Transform3D(Basis(Vector3.UP,p.x).scaled(Vector3(cap[1],cap[2],cap[1])),ground(p.x,p.y))
		rocks.append(stone(kind,frame))
	# Low boulders formerly existed only in the grass renderer. Keep their
	# seed independent of foliage, tree species, view distance and mesh LOD.
	if reserve!=FRONTIER:
		var rng=RandomNumberGenerator.new()
		rng.seed=hash(q)^0x8b46
		for i in 84:
			var x=q.x*TILE+rng.randf_range(2.,TILE-2.)
			var z=q.y*TILE+rng.randf_range(2.,TILE-2.)
			var c=zone(x,z)
			if i>=29+19*c.g+34*c.b or c.a>.08 or h(x,z)<20.1:continue
			if range_lane.has_area() and range_lane.grow(3.).has_point(Vector2(x,z)):continue
			if absf(x)<10 and absf(z-13)<14:continue
			var patch=sin(x*.21+sin(z*.07)*2)+cos(z*.22)+sin(x*.12+z*.27)
			if patch<-.7:continue
			var size_=rng.randf_range(.62,1.29)*(1.+.16*patch)*(1.-.28*c.g+.14*c.b)
			rocks.append(stone(8,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size_),ground(x,z))))
	var cells={}
	for rock in rocks:
		var area=rock.bounds.grow(.86)
		var lo=stone_cell(area.position)
		var hi=stone_cell(area.end)
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var index=Vector2i(x,z)
				if not cells.has(index):cells[index]=[]
				cells[index].append(rock)
	stone_cells[q]=cells
	stone_tiles[q]=rocks
	return rocks

func rock_blocked(a:Vector3,b:Vector3)->bool:
	var cell=stone_cell(a)
	var local=cell==stone_cell(b)
	var lo=tile(a.min(b)-Vector3.ONE*2.)
	var hi=tile(a.max(b)+Vector3.ONE*2.)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var q=Vector2i(x,z)
			if not stone_tiles.has(q):stones(q)
			if local and not stone_cells[q].has(cell):continue
			var candidates=stone_cells[q][cell] if local else stone_tiles[q]
			for rock in candidates:
				if rock.blocks(a,b):return true
	return false

func stone_cell(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/8.),floori(p.z/8.))

func push_stones(p:Vector3,pad:float,crossing=null)->Vector3:
	# Outcrop bases can overhang their source tile at the smallest tile size.
	var lo=tile(p-Vector3.ONE*2.)
	var hi=tile(p+Vector3.ONE*2.)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var q=Vector2i(x,z)
			if not stone_tiles.has(q):stones(q)
			var cell=stone_cell(p)
			if stone_cells[q].has(cell):
				for rock in stone_cells[q][cell]:
					var pushed=rock.push(p,pad)
					if pushed==p:continue
					# Clear the crown first. Keep clearance through the padded
					# rim while descending the same rock's rounded shoulder.
					if crossing!=null and (crossing.feet>=rock.bounds.end.y or
							(crossing.on_rock and rock.push(crossing.origin,.31)!=crossing.origin)):
						if not crossing.rocks.has(rock):crossing.rocks.append(rock)
					else:p=pushed
	return p

func zone(x,z):
	return climates.get_pixel(clampi(roundi(x/CELL)+512,0,1024),clampi(roundi(z/CELL)+512,0,1024))
func visibility(_p):
	return SIGHT
func light_at(p):
	var c=zone(p.x,p.z)
	sight=visibility(p)
	e.fog_depth_end=sight
	e.fog_light_color=Color("a9b5b6").lerp(Color("6d9085"),c.r).lerp(Color("c6ae9a"),c.g).lerp(Color("c2d2e2"),c.b)
	if reserve>0:
		var tint=Color("9daa80") if reserve==BASIN else Color("f08d52")
		e.fog_light_color=e.fog_light_color.lerp(tint,.34)
	if reserve==ASHLANDS:
		e.fog_light_color=Color("bb8063").lerp(Color("919576"),c.r)
		e.sky.sky_material.set_shader_parameter("crater",CRATER-Vector2(p.x,p.z))
	if reserve==FRONTIER:
		e.fog_light_color=Color("b7c6dd").lerp(Color("e9c2ae"),c.g)
	water.set_shader_parameter("mist",e.fog_light_color)
	water.set_shader_parameter("reach",sight)
	e.ambient_light_energy=.64-.13*c.r+.03*c.b
	e.ambient_light_color=Color("c5d1e1").lerp(Color("aac9c1"),c.r).lerp(Color("e4c7bc"),c.g)
	sun.light_color=Color("ffead0").lerp(Color("ffead3"),c.g).lerp(Color("fff6ea"),c.b)
	sun.light_energy=.72-.12*c.r-.14*c.g-.12*c.b
	if reserve==FRONTIER:
		e.ambient_light_color=Color("bacdef")
		sun.light_color=Color("ffcfac")
		var storm=1.-smoothstep(26.,143.,Vector2(p.x+140,p.z+655).length())
		var dusk=1.-smoothstep(43.,235.,Vector2(p.x-555,p.z+660).length())
		var cave=1.-smoothstep(19.,32.,maxf(absf(p.z+280),1.55*absf(p.x+550)))
		e.sky.sky_material.set_shader_parameter("conditions",Vector2(storm,dusk))
		e.fog_light_color=e.fog_light_color.lerp(Color("77859d"),maxf(dusk,storm))
		sun.light_energy=.69-.46*maxf(storm,maxf(dusk,cave))
		e.ambient_light_energy=.54-.22*maxf(cave,dusk)
		if district:district.weather(p,storm,dusk)
var shore=PackedByteArray()
var grove=preload("res://scripts/world/grove.gd").new()
var horizon=Node3D.new()
var earth=ShaderMaterial.new()
func moisture(x,z):
	return shore[clampi(roundi(z/CELL)+512,0,1024)*1025+clampi(roundi(x/CELL)+512,0,1024)]/255.
var last=Vector2i(-999,-999)
func sample_at(x,z):
	return heights[clampi(z,0,1024)*1025+clampi(x,0,1024)]
func h(x,z):
	var u=x/CELL+512
	var v=z/CELL+512
	var i=floori(u)
	var j=floori(v)
	u-=i
	v-=j
	var b=sample_at(i+1,j)
	var c=sample_at(i,j+1)
	if u+v<1:return sample_at(i,j)*(1-u-v)+b*u+c*v
	return sample_at(i+1,j+1)*(u+v-1)+b*(1-v)+c*(1-u)
func water_level(p):
	if reserve in [BASIN,ASHLANDS] and district:return district.water_level(p)
	return 20.

func floor_at(p):return Vector3(p.x,h(p.x,p.z),p.z)
func ground(x,z):return Vector3(x,h(x,z),z)
func mat(tex):
	var m=StandardMaterial3D.new()
	m.albedo_texture=tex
	m.vertex_color_use_as_albedo=true
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
func scatter(parent,mesh,ts,limit):
	if ts.is_empty():return
	var o=MultiMeshInstance3D.new()
	parent.add_child(o)
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=ts.size()
	for i in ts.size():mm.set_instance_transform(i,ts[i])
	o.multimesh=mm
	o.visibility_range_end=limit
	o.visibility_range_end_margin=5. if limit>0 else 0.
	if (limit>0 and limit<SIGHT) or mesh==thicket or mesh==broadleaf or (district and mesh==district.bamboo):o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
var canopy={}
var cover_bins={}
var bamboo_sites={}
var thicket
var reeds=ShaderMaterial.new()
var fronds=ShaderMaterial.new()
var broadleaf
var fern_sites={}
var jungle_noise=FastNoiseLite.new()

# World coordinates keep the groves continuous across streaming boundaries.
func grove_weight(x,z):
	var c=zone(x,z)
	if c.r<.34 or c.a>.14 or c.b>.18 or c.g>.25:return 0.
	var lane=abs(sin(.021*x+.64*sin(.032*z))+.46*cos(.039*z))
	if lane<.17:return 0.
	var height=h(x,z)
	if height<21. or height>108.:return 0.
	var margins=smoothstep(.17,.38,lane)*smoothstep(21.,25.,height)*(1.-smoothstep(90.,108.,height))
	var patch=jungle_noise.get_noise_2d(x,z)
	return smoothstep(.34,.88,c.r)*margins*smoothstep(.015,.26,patch)

func fern_mesh():
	fronds.shader=preload("res://shaders/thicket.gdshader")
	var st=grove.surface(fronds)
	for i in 11:
		var axis=Vector3.FORWARD.rotated(Vector3.UP,i*2.4)
		var side=axis.cross(Vector3.UP)
		var f=i/10.
		var length=1.98-1.24*f
		var tip=.55+1.53*f
		for j in 2:
			for uv in grove.uvquad:
				var t=(j+1.-uv.y)*.5
				var width=1.35-.27*f
				var y=-.17+tip*t+(.92-.52*f)*4.*t*(1.-t)
				st.set_uv(Vector2(uv.x,1.-t))
				st.set_color(Color(.32,.44,.29).lerp(Color(1.04,1.08,.92),t))
				st.set_normal((Vector3.UP*.75+axis*(1.2*t-.8*f)).normalized())
				st.add_vertex(axis*(.12+t*length)+side*((uv.x-.5)*width)+Vector3.UP*y)
	st.index()
	return st.commit()

func setup():
	jungle_noise.seed=72359
	jungle_noise.frequency=.0055
	jungle_noise.fractal_octaves=3
	broadleaf=fern_mesh()
	reeds.shader=preload("res://shaders/thicket.gdshader")
	reeds.set_shader_parameter("root_depth",.38)
	var st=grove.surface(reeds)
	var strips=grove.strip_uvs(2)
	# Layered fans with staggered tips and a dark, buried base.
	for i in 7:
		var axis=Vector3.FORWARD.rotated(Vector3.UP,i*2.4)
		var side=axis.cross(Vector3.UP)
		var base=axis*sqrt(i*.35)
		var height=2.59-.095*i+.23*sin(i*5.)
		for uv in strips:
			var t=1.-uv.y
			st.set_normal((axis+Vector3.UP*.8).normalized())
			st.set_color(Color(.38,.39,.29).lerp(Color(.89,.98,.79),t))
			st.set_uv(uv)
			st.add_vertex(base+side*(uv.x-.5)*2.63+axis*t*.39+Vector3.UP*(t*height-.38))
	st.index()
	thicket=st.commit()
	earth.shader=preload("res://shaders/basin.gdshader")
	earth.set_shader_parameter("micro",preload("res://textures/terrain/scree_pbr.png"))
	load_ground(0)
	earth.set_shader_parameter("snow",preload("res://textures/terrain/snow.png"))
	earth.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
	earth.set_shader_parameter("earth",preload("res://textures/terrain/loam.png"))
	earth.set_shader_parameter("grass",preload("res://textures/terrain/turf.png"))
	earth.set_shader_parameter("sand",preload("res://textures/terrain/beach.png"))
	earth.set_shader_parameter("spring_atlas",preload("res://models/blackwater/surfaces.png"))
	earth.set_shader_parameter("stone",preload("res://textures/terrain/granite.png"))
	earth.set_shader_parameter("leaves",preload("res://textures/terrain/litter.png"))
	water=ShaderMaterial.new()
	water.shader=preload("res://shaders/lagoon.gdshader")
	water.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
	var plane=PlaneMesh.new()
	plane.size=Vector2(4150,4150)
	plane.material=water
	var pool=MeshInstance3D.new()
	pool.mesh=plane
	pool.position.y=20.
	pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	var env=WorldEnvironment.new()
	add_child(env)
	env.environment=e
	e.background_mode=Environment.BG_SKY
	e.sky=Sky.new()
	var sky=ShaderMaterial.new()
	sky.shader=preload("res://shaders/clouds.gdshader")
	sky.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
	e.sky.sky_material=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("c6d0df")
	e.ambient_light_energy=.51
	e.fog_enabled=true
	e.fog_mode=Environment.FOG_MODE_DEPTH
	e.fog_depth_begin=SIGHT*.375
	e.fog_depth_end=SIGHT
	e.fog_depth_curve=1.42
	e.fog_density=.22
	e.fog_sun_scatter=.08
	e.fog_light_color=Color("9ba997")
	e.fog_sky_affect=.12
	add_child(sun)
	sun.rotation_degrees=Vector3(-42,32,0)
	sun.light_color=Color("ffdfab")
	sun.light_energy=.84
	sun.shadow_enabled=true
	# One texel scale across the forest floor. The old split changed leaf
	# coverage as the camera crossed 5.9 m from a patch of ground.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=59
	sun.shadow_bias=.035
	sun.shadow_normal_bias=.68
	sun.shadow_blur=2.55
	sun.directional_shadow_fade_start=.79
	light_at(Vector3.ZERO)
	add_child(horizon)
	for layer in 2:
		var ridge=SurfaceTool.new()
		ridge.begin(Mesh.PRIMITIVE_TRIANGLES)
		var m=ShaderMaterial.new()
		m.shader=preload("res://shaders/range.gdshader")
		m.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
		m.set_shader_parameter("depth",float(layer))
		ridge.set_material(m)
		var radius=880.-layer*215
		
		for i in 512:
			var u=TAU*i/512
			var v=TAU*(i+1)/512
			var a=Vector3.FORWARD.rotated(Vector3.UP,u)*radius
			var b=Vector3.FORWARD.rotated(Vector3.UP,v)*radius
			var high=a+Vector3.UP*ridge_height(u,layer)
			var peak=b+Vector3.UP*ridge_height(v,layer)
			
			for f in [0.,.21,.52,1.]:
				var t=1. if f>.5 else (.52 if f>.2 else (.21 if f>.0 else 0.))
				if f==1.:continue
				var low=a-Vector3.UP*410
				var bottom=b-Vector3.UP*410
				for k in [0,1,2,1,2,3]:
					var frac=f if k<2 else t
					var pt=high.lerp(low,frac) if k%2==0 else peak.lerp(bottom,frac)
					
					ridge.add_vertex(pt)
		var o=MeshInstance3D.new()
		horizon.add_child(o)
		o.mesh=ridge.commit()
		o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	update_view(Vector3.ZERO)
func ridge_height(a,l):
	return 228.-l*101+42*sin(7*a+9*l)+17*cos(19*a)+11*sin(36*a+l)+5*sin(110*a)+4*cos(177*a)+7*sin(201*a)
func trees(q):
	if forest.has(q):return forest[q]
	var rng=RandomNumberGenerator.new()
	rng.seed=(q.x+65)*7597+(q.y+63)*52937
	var a=[]
	var n=16 if district else 14
	for i in n*n:
		var x=q.x*TILE+(i%n+rng.randf_range(.13,.87))*TILE/n
		var z=q.y*TILE+(floori(i/float(n))+rng.randf_range(.13,.87))*TILE/n
		if abs(x)<6 and abs(z-13)<10:continue
		var region=zone(x,z)
		if h(x,z)<20.37 or region.a>.36:continue
		var patch=sin(x*.055+z*.026)+.73*sin(z*.083-x*.046)
		# Open the lakeside and the long swales between wooded ridges.
		var lane=abs(sin(.021*x+.64*sin(.032*z))+.46*cos(.039*z))
		var edge=smoothstep(20.4,25.,h(x,z))
		var density=(.32+.31*region.r+.21*patch)*lerpf(.23,1.,smoothstep(.12,.44,lane))*lerpf(.52,1.,edge)*(1.-.9*region.g)*(1.-.71*region.b)
		if district:
			density=clampf(density*1.32+.1*region.r,.02,.97)
		if reserve==FRONTIER:density=region.r*.68*clampf(.76+patch*.36,.2,1.)
		if reserve==ASHLANDS:density*=1.-smoothstep(.31,.77,region.g)
		if rng.randf()>density:continue
		a.append(Vector4(x,h(x,z),z,rng.randf_range(.54,1.34)*(1.+.25*region.r)))
	# Seed the understory separately to preserve the original mature trees.
	var saplings=RandomNumberGenerator.new()
	saplings.seed=hash(q)^0x752d
	for i in 240:
		var x=(q.x+saplings.randf_range(.015,.985))*TILE
		var z=(q.y+saplings.randf_range(.015,.985))*TILE
		var weight=grove_weight(x,z)
		if saplings.randf()>=(weight if i<88 else smoothstep(.51,.96,weight)):continue
		var pos=ground(x,z)
		if gradient(pos).length_squared()>.6:continue
		var crowded=false
		for tree in a:
			if absf(x-tree.x)<1.85 and absf(z-tree.z)<1.85:
				crowded=true
				break
		if not crowded:a.append(Vector4(x,pos.y,z,saplings.randf_range(.34,.51) if i<88 or i%3!=0 else saplings.randf_range(.66,1.12)))
	for loc in [Vector3(-4,5,1.35),Vector3(6,8,1.27),Vector3(11,2,.74),Vector3(-16,-1,1.03),Vector3(-6,10,.86)]:
		if not district and tile(Vector3(loc.x,0,loc.y))==q:a.append(Vector4(loc.x,h(loc.x,loc.y),loc.y,loc.z))
	if range_lane.has_area():a=a.filter(func(t):return not range_lane.has_point(Vector2(t.x,t.z)))
	forest[q]=a
	return a
func tile(p):return Vector2i(floori(p.x/TILE),floori(p.z/TILE))
# Render each tile from the same indexed grid. The shader samples the
# collision heightfield, including the modified shooting range corridor.
var relief:ImageTexture
var grid:ArrayMesh
func upload_relief():
	var image=Image.create_from_data(1025,1025,false,Image.FORMAT_RF,heights.to_byte_array())
	relief=ImageTexture.create_from_image(image)
	earth.set_shader_parameter("relief",relief)
	if water and reserve==BASIN:
		water.set_shader_parameter("relief",relief)
		water.set_shader_parameter("cell_size",CELL)
	reeds.set_shader_parameter("relief",relief)
	reeds.set_shader_parameter("cell_size",CELL)
	var grass=grove.short_grass.surface_get_material(0)
	grass.set_shader_parameter("grounded",true)
	grass.set_shader_parameter("cell_size",CELL)
	grass.set_shader_parameter("relief",relief)

func build_grid():
	var count=roundi(TILE/CELL)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(earth)
	for j in count+1:
		for i in count+1:
			st.add_vertex(Vector3(i*CELL,0.,j*CELL))
			if i<count and j<count:
				var a=j*(count+1)+i
				for k in [a,a+1,a+count+1,a+1,a+count+2,a+count+1]:st.add_index(k)
	grid=st.commit()

func make_tile(q):
	var node=Node3D.new()
	add_child(node)
	tiles[q]=node
	var land=MeshInstance3D.new()
	land.mesh=grid
	land.position=Vector3(q.x*TILE,0.,q.y*TILE)
	# Height displacement happens after culling. Include the full elevation span.
	land.custom_aabb=AABB(Vector3.ZERO,Vector3(TILE,270.,TILE))
	node.add_child(land)
	if reserve==BASIN:district.decorate(node,q)
	var sets=[]
	for i in grove.meshes.size():sets.append([])
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(q)
	for t in trees(q):
		var tr=Transform3D(Basis(Vector3.UP,t.x*6.).scaled(Vector3.ONE*t.w),Vector3(t.x,t.y,t.z))
		var c=zone(t.x,t.z)
		if reserve==FRONTIER:
			sets[0].append(tr)
			sets[3].append(tr)
			continue
		if reserve==ASHLANDS and c.g>.39:
			sets[0].append(tr)
			continue
		if district and t.w>=.54:
			if t.y<21.8:
				sets[0].append(tr)
				if sin(t.x*17.)>.29:sets[3].append(tr)
			elif sin(t.x*761.)>.48:
				sets[13+int(abs(t.z))%3].append(tr)
			else:
				sets[0].append(tr)
				sets[3].append(Transform3D(tr.basis.scaled(Vector3(1.45,1.,1.45)),tr.origin))
			continue
		if t.w<.54:
			sets[1].append(tr)
			sets[4].append(tr)
			continue
		var kind=0 if c.b>.21 or t.y>98 else (2 if t.x==round(t.x) or moisture(t.x,t.z)>.04 or rng.randf()<.16+c.r*.45 else rng.randi_range(0,1))
		var glade=sin(t.x*.021+sin(t.z*.044))+cos(t.z*.027)
		if c.b<.2 and c.g<.48 and t.y<99 and ((kind==1 and glade>.15 and sin(t.x*3.)>.15) or (t.x==-4 and t.z==5)):
			var species=0 if glade<-.14 else (1 if glade>.63 else 2)
			sets[13+species].append(tr)
			continue
		sets[1 if kind==2 else 0].append(tr)
		sets[2+kind].append(tr)
	var meadow=reserve==FRONTIER and zone((q.x+.5)*TILE,(q.y+.5)*TILE).g>.18
	for i in (4400 if meadow else 810):
		var x=(q.x+rng.randf())*TILE
		var z=(q.y+rng.randf())*TILE
		if range_lane.has_point(Vector2(x,z)):continue
		if abs(x)<4. and abs(z-14)<6:continue
		var wet=moisture(x,z)
		var c=zone(x,z)
		if h(x,z)<19.91 or (c.a>.39 and reserve!=FRONTIER):continue
		var patch=sin(x*.21+sin(z*.07)*2)+cos(z*.22)+sin(x*.12+z*.27)
		if patch<-.7 and rng.randf()<.95:continue
		var k=7
		var scale_=rng.randf_range(.62,1.29)*(1.+.16*patch)
		if reserve==FRONTIER:
			if c.g<.33 or absf(x-530.-sin(z*.24)*1.8)<1.1+patch*.34:continue
			scale_*=1.26
			k=7
		elif i<29+19*c.g+34*c.b:
			k=8
			scale_*=1.-.28*c.g+.14*c.b
		elif c.g>.52 or c.b>.35:
			if i>315:continue
			k=7 if c.b>.4 or i%6!=0 else 6
			scale_*=.69
		elif wet>.68:
			if i>412:continue
			scale_*=1.27
		elif i<198+143*c.r:
			k=6 if i%3==0 else 5
			scale_*=.74+.27*c.r
		else:scale_*=.85+.18*c.r
		var spin_plant=rng.randf()*TAU
		if k!=8:sets[k].append(Transform3D(Basis(Vector3.UP,spin_plant).scaled(Vector3.ONE*scale_),ground(x,z)))
	# A second seed keeps ground plants independent of the collision layout.
	var petal_rng=RandomNumberGenerator.new()
	petal_rng.seed=hash(q)+7813
	for patch in 17:
		var x=(q.x+petal_rng.randf())*TILE
		var z=(q.y+petal_rng.randf())*TILE
		var c=zone(x,z)
		if district or c.b>.2 or c.g>.56 or h(x,z)<20.19:continue
		var shade=16+patch%3
		for j in range(3+patch%5):
			var p=ground(x+sin(j*2.4)*sqrt(j),z+cos(j*2.4)*sqrt(j))
			if range_lane.has_point(Vector2(p.x,p.z)):continue
			if p.y<20.1:continue
			var scale_=petal_rng.randf_range(.6,1.24)
			sets[shade].append(Transform3D(Basis(Vector3.UP,j*2.41).scaled(Vector3.ONE*scale_),p))
	if not district and q==Vector2i.ZERO:
		for j in 7:
			var p=ground(2.15+sin(j*2.4)*1.1,13.+cos(j*2.4))
			sets[16+j%2].append(Transform3D(Basis(Vector3.UP,j*1.3),p))
	# One instanced draw for tall cover per tile. Keep short ornamental
	# plants on the existing near-only path.
	var tufts=[]
	var fans=[]
	for t in brush(q):
		var base=ground(t.x,t.y)
		var height=canopy[t]
		var spin=t.x*.71+t.y
		# Shear the foot of each clump along the slope. Tips grow upward.
		var g=gradient(base).limit_length(.82)
		var slope=Basis(Vector3(1,g.x,0),Vector3.UP,Vector3(0,g.y,1))
		if fern_sites.has(t):
			fans.append(Transform3D(slope*Basis(Vector3.UP,spin).scaled(Vector3(1.,height/1.85,1.)),base))
			continue
		tufts.append(Transform3D(slope*Basis(Vector3.UP,spin).scaled(Vector3(1.,height/1.96,1.)),base))
		if height>1.86 and reserve!=FRONTIER:
			sets[5].append(Transform3D(Basis(Vector3.UP,spin).scaled(Vector3.ONE*1.5),base))
	scatter(node,thicket,tufts,0.)
	scatter(node,broadleaf,fans,0.)
	if not district and q==Vector2i.ZERO:
		for loc in [Vector3(2.5,13.8,.93),Vector3(3.2,13.4,1.03),Vector3(3.9,12.6,1.28),Vector3(-.1,14.7,.44),Vector3(-.74,14.4,.81),Vector3(-1,13.5,1.22),Vector3(-2,11.3,1.)]:
			sets[5].append(Transform3D(Basis(Vector3.UP,loc.x).scaled(Vector3.ONE*loc.z),ground(loc.x,loc.y)))
	for rock in stones(q):
		sets[rock.kind].append(rock.frame)
	for i in sets.size():
		# Only small non-colliding detail has a near range. Preserve the whole
		# tree, rock formations and terrain until well behind the fog.
		if reserve==FRONTIER and i==7:
			var swaths={}
			for tr in sets[i]:
				# Thin ornamental tufts on bare rock. Keep the cover layout unchanged.
				var grade=gradient(tr.origin).length()
				if grade>.8:continue
				var width=1.-.56*smoothstep(.2,.8,grade)
				tr.basis=tr.basis.scaled(Vector3(width,1.,width))
				var cell=Vector2i(floori(tr.origin.x/25.),floori(tr.origin.z/25.))
				if not swaths.has(cell):swaths[cell]=[]
				swaths[cell].append(tr)
			for group in swaths.values():scatter(node,district.straw,group,70.)
		elif reserve==FRONTIER and i==3:
			scatter(node,district.fir,sets[i],0.)
		elif i in [13,14,15]:
			# The flowering trees have several surfaces. Bounds for a whole
			# 125 m tile keep many hidden trees in both camera and shadow draws.
			var quadrants=[[],[],[],[]]
			for tr in sets[i]:
				var x=int(tr.origin.x>=(q.x+.5)*TILE)
				var z=int(tr.origin.z>=(q.y+.5)*TILE)
				quadrants[x+z*2].append(tr)
			for group in quadrants:scatter(node,grove.meshes[i],group,SIGHT+64.)
		elif i in [5,6,7,16,17,18]:
			var cells={}
			for tr in sets[i]:
				var c=Vector2i(floori(tr.origin.x/42.),floori(tr.origin.z/42.))
				if not cells.has(c):cells[c]=[]
				cells[c].append(tr)
			for group in cells.values():scatter(node,grove.meshes[i],group,78. if i<16 else 49.)
		else:scatter(node,grove.meshes[i],sets[i],0.)
# Cover follows wooded margins. Deep lanes, beaches and high rock stay open.
func brush(q):
	if undergrowth.has(q):return undergrowth[q]
	var rng=RandomNumberGenerator.new()
	rng.seed=719+hash(q)
	var patches=[]
	# Use the same cover bins for AI, sightings and all player views.
	for i in 450:
		var extra=i>=108
		if i==108:rng.seed=hash(q)^0x53ba71
		var x=(q.x+rng.randf())*TILE
		var z=(q.y+rng.randf())*TILE
		if extra:
			var weight=grove_weight(x,z)
			if rng.randf()>=(weight if i<268 else smoothstep(.45,.95,weight)):continue
		var c=zone(x,z)
		var lane=abs(sin(.021*x+.64*sin(.032*z))+.46*cos(.039*z))
		var fringe=1.-smoothstep(.04,.32,absf(lane-.43))
		var wet=moisture(x,z)
		var density=(.09+.49*c.r+.52*fringe+.22*wet)*(1.-.84*c.g)*(1.-.94*c.b)
		if reserve==FRONTIER:
			if c.g<.36:continue
			density=.8*c.g
		if not extra and (lane<.15 or rng.randf()>density):continue
		var count=rng.randi_range(2,4) if extra else 2+int(fringe*2.+c.r*1.5)
		var direction=Vector2.from_angle(rng.randf()*TAU)
		for j in count:
			var b=Vector2(x,z)+direction*(j-count*.5)*2.85+direction.orthogonal()*rng.randf_range(-1.2,1.2)
			if tile(Vector3(b.x,0,b.y))!=q:continue
			if abs(b.x)<8 and abs(b.y-15)<12:continue
			var y=h(b.x,b.y)
			if y<(19.91 if district else 20.68) or y>110. or gradient(Vector3(b.x,y,b.y)).length_squared()>.68 or zone(b.x,b.y).a>.18:continue
			if extra:
				if grove_weight(b.x,b.y)<(.28 if i>=268 else .08):continue
				var crowded=false
				for neighbor in cover_bins.get(Vector2i((b/8.).floor()),[]):
					if neighbor.distance_squared_to(b)<2.56 and tile(Vector3(neighbor.x,0,neighbor.y))==q:
						crowded=true
						break
				if crowded:continue
				if i<268 or i%3!=0:fern_sites[b]=true
			if range_lane.has_point(b):continue
			patches.append(b)
			register_cover(b,rng.randf_range(1.37,2.28) if extra else rng.randf_range(1.47,1.91)+.25*c.r+.14*fringe)
	if reserve==BASIN:
		for stand in district.layout(q).bamboo:
			var pt=Vector2(stand.origin.x,stand.origin.z)
			bamboo_sites[pt]=true
			register_cover(pt,2.57*stand.basis.y.length())
	undergrowth[q]=patches
	return patches

func register_cover(b,height):
	canopy[b]=height
	for bx in range(floori((b.x-3.)/8.),floori((b.x+3.)/8.)+1):
		for bz in range(floori((b.y-3.)/8.),floori((b.y+3.)/8.)+1):
			var key=Vector2i(bx,bz)
			if not cover_bins.has(key):cover_bins[key]=[]
			cover_bins[key].append(b)

func cover_near(pt):
	var lo=pt-Vector2(2,2)
	var hi=pt+Vector2(2,2)
	for x in range(floori(lo.x/TILE),floori(hi.x/TILE)+1):
		for z in range(floori(lo.y/TILE),floori(hi.y/TILE)+1):
			brush(Vector2i(x,z))
	return cover_bins.get(Vector2i((pt/8.).floor()),[])
func hidden(p):
	var pt=Vector2(p.x,p.z)
	for b in cover_near(pt):
		if pt.distance_squared_to(b)<2.6:return true
	return false
# Short rays can miss the enclosing leaves when a raptor passes beside
# a crouched hunter. Measure the cover around the eyes independently.
func enclosing_cover(eye):
	var pt=Vector2(eye.x,eye.z)
	var density=0.
	for bush in cover_near(pt):
		var gap=pt.distance_squared_to(bush)
		if gap>=COVER_RADIUS*COVER_RADIUS:continue
		var depth=h(bush.x,bush.y)+canopy[bush]-eye.y
		density+=(1.-smoothstep(.65,COVER_RADIUS,sqrt(gap)))*smoothstep(.18,.62,depth)
		if density>=1.:return 1.
	return density

func screened(a,b):
	return foliage_visibility(a,b)<=0.

# Integrate the length inside each clump. Tips transmit more light than
# the dense base. Clip both ends so standing inside cover also counts.
const COVER_RADIUS=1.45
# A full chord through a reed fan crosses several opaque layers. Keep
# isolated tips and the much thinner outer fringe partially transparent.
const REED_OPACITY=.46
const REED_DENSE_DEPTH=.44
func foliage_visibility(a,b):
	var tested={}
	var visibility=1.
	var ray=b-a
	var start=Vector2(a.x,a.z)
	var delta=Vector2(ray.x,ray.z)
	var length2=maxf(.001,delta.length_squared())
	var steps=maxi(1,ceili(sqrt(length2)/4.))
	var last_key=Vector2i(9999,9999)
	var length_m=sqrt(length2)
	var lo=tile(a.min(b)-Vector3(2,0,2))
	var hi=tile(a.max(b)+Vector3(2,0,2))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):brush(Vector2i(x,z))
	for i in steps+1:
		var sample=start+delta*(float(i)/steps)
		var key=Vector2i((sample/8.).floor())
		if last_key==key:continue
		last_key=key
		if not cover_bins.has(key):continue
		for bush in cover_bins[key]:
			var diff=bush-start
			var t=diff.dot(delta)/length2
			var chord2=COVER_RADIUS*COVER_RADIUS-(diff-delta*t).length_squared()
			if chord2<=0. or tested.has(bush):continue
			var half_span=sqrt(chord2)/length_m
			var entry=maxf(0.,t-half_span)
			var exit=minf(1.,t+half_span)
			if exit<=entry:continue
			# Neighbouring bins can contain the same clump.
			tested[bush]=true
			var mid=(entry+exit)*.5
			var depth=h(bush.x,bush.y)+canopy[bush]-(a.y+ray.y*mid)
			var opacity=0.
			if bamboo_sites.has(bush) or fern_sites.has(bush):
				if depth<=0.:continue
				opacity=(.39 if bamboo_sites.has(bush) else .22)*lerpf(.3,1.,smoothstep(0.,.55,depth))
			else:
				# Match the slope shear in the rendered grass. Sample both
				# halves so a high eye at one end cannot erase the low half.
				if depth < -1.5-absf(ray.y)*(exit-entry)*.5:continue
				var slope=gradient(Vector3(bush.x,0,bush.y)).limit_length(.82)
				depth+=slope.dot(delta*mid-diff)
				var change=(slope.dot(delta)-ray.y)*(exit-entry)*.25
				var density=.5*(smoothstep(0.,REED_DENSE_DEPTH,depth-change)+smoothstep(0.,REED_DENSE_DEPTH,depth+change))
				opacity=REED_OPACITY*density
			visibility-=(exit-entry)*length_m*opacity
			if visibility<=.12:return 0.
	return visibility
func update_view(p):
	light_at(p)
	horizon.position=p
	# Keep an outer margin for branches, and hysteresis across tile borders.
	var sector=Vector2i(floori(p.x/12.),floori(p.z/12.))
	if sector==last:return
	last=sector
	var centre=Vector2(p.x,p.z)
	var q=tile(p)
	for a in tiles.keys():
		var delta=(Vector2(a)*TILE+Vector2.ONE*TILE*.5-centre).abs()-Vector2.ONE*TILE*.5
		if delta.max(Vector2.ZERO).length()>SIGHT+48.:
			tiles[a].queue_free()
			tiles.erase(a)
	var radius=ceili((SIGHT+29.)/TILE)
	for i in range(-radius,radius+1):
		for j in range(-radius,radius+1):
			var a=q+Vector2i(i,j)
			var delta=(Vector2(a)*TILE+Vector2.ONE*TILE*.5-centre).abs()-Vector2.ONE*TILE*.5
			if not tiles.has(a) and delta.max(Vector2.ZERO).length()<SIGHT+29.:make_tile(a)
const HUNTER_CEILING=165.
const CRATER=Vector2(0,-390)
# Match the crest in art/maps/ashlands.py. The floor is below the normal ceiling.
func crater_radius(angle:float)->float:
	return 192.+7.*sin(3.*angle)+4.*sin(7.*angle)

func in_crater(point:Vector2)->bool:
	if reserve!=ASHLANDS:return false
	var offset=point-CRATER
	return offset.length_squared()<204.*204. and offset.length()<crater_radius(offset.angle())

const MAX_GRADE=1.28 # 52 degrees
# Same two triangles as h() and make_tile(). A diagonal approach cannot
# defeat a face limit by reducing just the rise along the walking direction.
func gradient(p:Vector3)->Vector2:
	var x=p.x/CELL+512.
	var z=p.z/CELL+512.
	var i=clampi(floori(x),0,1023)
	var j=clampi(floori(z),0,1023)
	var b=sample_at(i+1,j)
	var c=sample_at(i,j+1)
	if x-i+z-j<1.:
		var a=sample_at(i,j)
		return Vector2(b-a,c-a)/CELL
	var e=sample_at(i+1,j+1)
	return Vector2(e-c,e-b)/CELL
# A swimmer's root follows the surface. The riverbed remains available to
# wildlife, shots and collision tests. Use resolved feet so decks stay dry.
const SWIM_DRAFT=1.38
func hunter_swimming(p:Vector3)->bool:
	return reserve==BASIN and water_level(p)-p.y>=SWIM_DRAFT-.001

# Slow climbs and descents symmetrically. Leave contour travel and stairs alone.
func slope_pace(p:Vector3,direction:Vector3)->float:
	if hunter_swimming(p):return 1.
	var grade=absf(gradient(p).dot(Vector2(direction.x,direction.z)))
	if grade<=.5 or (district and district.on_deck(p)):return 1.
	return lerpf(1.,.34,smoothstep(.5,MAX_GRADE,grade))

# Height samples and tiles continue past the atlas. Reserve a full sprint
# beyond its edge for the return countdown, without extending fast travel.
func offshore(p:Vector3)->bool:
	return reserve==ASHLANDS and p.y<19. and p.x*p.x+p.z*p.z>1100.*1100. and h(p.x,p.z)<18.65

func outside_hunt(p:Vector3)->bool:
	return maxf(absf(p.x),absf(p.z))>extent or offshore(p)

func return_point(p:Vector3)->Vector3:
	var q=Vector3(clampf(p.x,-extent,extent),p.y,clampf(p.z,-extent,extent))
	if offshore(q):
		var step=Vector3(-q.x,0,-q.z).normalized()*2.
		for i in 600:
			q+=step
			q.y=h(q.x,q.z)
			if q.y>=18.65:break
	return q

func accessible(p:Vector3)->bool:
	if hunter_swimming(p):return true
	if reserve==ASHLANDS:
		var point=Vector2(p.x,p.z)
		if p.y<18.65 or in_crater(point):return false
		if p.y>HUNTER_CEILING and point.distance_squared_to(CRATER)>400.*400.:return false
	elif p.y>HUNTER_CEILING:return false
	return gradient(p).length_squared()<=MAX_GRADE*MAX_GRADE or (district!=null and district.on_deck(p))
# Test the same collision and step rules used by a walking hunter.
# A single flat triangle can sit inside a steep or impassable cliff.
func can_land(p:Vector3)->bool:
	# Leave a margin below the walking limit for arrivals on exposed ridges.
	if outside_hunt(p) or hunter_swimming(p):return false
	if gradient(p).length_squared()>.49 and not (district and district.on_deck(p)):return false
	if not accessible(p):return false
	# The heightfield inside the mountain is only exposed in the three passages.
	var vault=(Vector2(p.x,p.z)-Vector2(-550,-280))
	if reserve==FRONTIER and absf(vault.x)<25. and absf(vault.y)<33.:
		if absf(vault.x)>8. and (vault.x<0. or absf(vault.y)>4.):return false
	if walk(p,true).distance_to(p)>.03:return false
	if district and district.blocked(p+Vector3.UP*.12,p+Vector3.UP*1.81):return false
	for dir in [Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK]:
		var edge=p+dir*.48
		var q=hunter_move(p,edge)
		if absf(q.y-p.y)>.45 or Vector2(q.x-edge.x,q.z-edge.z).length()>.06:return false
	# Require a way out and back. Preserve narrow bridge and trail crossings.
	for i in 4:
		var axis=Vector3.RIGHT.rotated(Vector3.UP,i*PI/4.)
		var clear=true
		for sign_ in [-1.,1.]:
			var end=p+axis*(sign_*4.)
			var q=hunter_move(p,end)
			if Vector2(q.x-end.x,q.z-end.z).length()>.12 or hunter_move(q,p).distance_to(p)>.12:
				clear=false
				break
		if clear:return true
	return false

func rock_step(p:Vector3,q:Vector3,jump,crossing)->Vector3:
	if crossing==null:return q
	var base=q.y
	var over=false
	for rock in crossing.rocks:
		if rock.push(q,.31)==q:continue
		over=true
		q.y=maxf(q.y,rock.footing(q))
	if not over and not jump.has("rock_base"):return q
	if district and q.y>base and district.blocked(q+Vector3.UP*.1,q+Vector3.UP*1.77):return p
	if over:jump.rock_base=base
	else:jump.erase("rock_base")
	# Preserve absolute foot height in flight and start a fall off a ledge.
	var gap=p.y+jump.get("lift",0.)-q.y
	if jump.has("rise"):jump.lift=maxf(0.,gap)
	elif gap>.18:
		jump.rise=0.
		jump.lift=gap
	return q

func hunter_move(origin:Vector3,destination:Vector3,jump=null)->Vector3:
	var delta=destination-origin
	delta.y=0.
	if delta.length_squared()<.00000001:return origin
	# Subdivide multiplayer updates. Slide along a blocked face, never up it.
	var n=ceili(delta.length()/.18)
	var inc=delta/n
	var p=origin
	for j in n:
		var crossing=null
		if jump!=null and (jump.has("rise") or jump.has("rock_base")):
			crossing={origin=p,feet=p.y+jump.get("lift",0.),on_rock=jump.has("rock_base"),rocks=[]}
		var floor_y=jump.get("rock_base",p.y) if jump!=null else p.y
		var q=walk(p+inc,true,.31,crossing)
		if Vector2(q.x-p.x,q.z-p.z).length_squared()>.24*.24:break
		if push_stones(q,.30,crossing)!=q:break
		if district and district.crosses_model(p,q):break
		if district and (crossing==null or (not crossing.on_rock and crossing.rocks.is_empty())) and absf(q.y-p.y)>.03 and district.pier_edge(p,q):
			if q.y<=p.y+.22 or (jump!=null and jump.get("lift",0.)>.38):
				if jump!=null and jump.has("rise"):
					jump.lift=maxf(0.,jump.lift+p.y-q.y)
					if jump.lift==0.:jump.rise=0.
				p=q
				continue
		if accessible(q) and absf(q.y-floor_y)<=MAX_GRADE*inc.length()+.0001:
			p=rock_step(p,q,jump,crossing)
			continue
		# Follow the curved lip when pressing diagonally against the edge.
		var axis=gradient(q).normalized().orthogonal()
		if in_crater(Vector2(q.x,q.z)):
			var a=(Vector2(p.x,p.z)-CRATER).angle()
			var before=Vector2.from_angle(a-.002)*crater_radius(a-.002)
			var after=Vector2.from_angle(a+.002)*crater_radius(a+.002)
			axis=(after-before).normalized()
		var tangent=Vector3(axis.x,0.,axis.y)
		var slide=tangent*inc.dot(tangent)
		if slide.length_squared()<.0000001:break
		q=walk(p+slide,true,.31,crossing)
		if Vector2(q.x-p.x,q.z-p.z).length_squared()>.24*.24:break
		if push_stones(q,.30,crossing)!=q:break
		if district and district.crosses_model(p,q):break
		if not accessible(q) or absf(q.y-floor_y)>MAX_GRADE*slide.length()+.0001:break
		p=rock_step(p,q,jump,crossing)
	return p
func walk(p,hunter=false,pad=.31,crossing=null,animal=false):
	var limit=extent+(128. if hunter else 0.)
	p.x=clamp(p.x,-limit,limit)
	p.z=clamp(p.z,-limit,limit)
	for t in nearby(p):
		if abs(t.x-p.x)>.74 or abs(t.z-p.z)>.74:continue
		var d=Vector3(p.x-t.x,0,p.z-t.z)
		if d.length()<.32+.26*t.w:
			if d.length()<.001:d=Vector3.RIGHT*.001
			p+=d.normalized()*(.32+.26*t.w-d.length())
	p=push_stones(p,pad,crossing)
	p.x=clampf(p.x,-limit,limit)
	p.z=clampf(p.z,-limit,limit)
	if district:
		p=district.resolve(p,hunter)
		if hunter and not animal and reserve==BASIN:p.y=maxf(p.y,water_level(p)-SWIM_DRAFT)
		# Keep the hunter at wading depth while the company calls them back.
		if hunter and not animal and offshore(p):p.y=18.66
		return p
	return floor_at(p)
func clear_line(a,b):
	if rock_blocked(a,b):return false
	if district and district.blocked(a,b):return false
	var ab=b-a
	for i in range(1,int(ab.length())):
		var p=a.lerp(b,i/ab.length())
		if p.y<h(p.x,p.z):return false
	var lo=tile(a.min(b))
	var hi=tile(a.max(b))
	for i in range(lo.x,hi.x+1):
		for j in range(lo.y,hi.y+1):
			for t in trees(Vector2i(i,j)):
				var u=((t.x-a.x)*ab.x+(t.z-a.z)*ab.z)/max(.0001,ab.x*ab.x+ab.z*ab.z)
				if u>0 and u<1 and Vector2(t.x-a.x-u*ab.x,t.z-a.z-u*ab.z).length()<.23*t.w and a.y+u*ab.y<t.y+11*t.w:return false
	return true

# Mist settles below a gently uneven ceiling. Match the shader at the
# ray midpoint so low river fog also shortens detection in both directions.
func haze(a,b):
	var p=a.lerp(b,.5)
	var ceiling=32.+6.*sin(p.x*.031+p.z*.017)+4.*sin(p.z*.053-p.x*.014)
	return 1.-smoothstep(ceiling-7.,ceiling+5.,p.y)
func spot_limit(a,b):
	return IDENTIFY-36.*haze(a,b)
var wakes=PackedVector4Array()
var last_count=-1
func bend_grass(pack,p):
	wakes.clear()
	for d in pack:
		if d.hp<=0 or d.speed<.12 or p.distance_squared_to(d.p)>78.*78.:continue
		var tail=Vector3.BACK.rotated(Vector3.UP,d.a)*.48
		wakes.append(Vector4(d.p.x+tail.x,d.p.z+tail.z,smoothstep(.12,3.8,d.speed),0.))
		if wakes.size()==6:break
	if last_count==0 and wakes.is_empty():return
	last_count=wakes.size()
	wakes.resize(6)
	reeds.set_shader_parameter("wake",wakes)
	fronds.set_shader_parameter("wake",wakes)
