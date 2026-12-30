extends "res://scripts/world/blackwater.gd"

const LOCATIONS=preload("res://models/frontier/sites.gd").DATA
const MODELS_WINTER=preload("res://models/frontier/sites.glb")
var offsets={}
var straw
var fir

func landmark_offsets():return offsets

func build(world):
	land=world
	rng.seed=604
	var finishes={}
	for name_ in ["glacier","drift","pelt","canvas","ember","cliff","crust","window","masonry","enamel","rubber","optic","brass"]:
		var material=ShaderMaterial.new()
		material.shader=preload("res://shaders/frontier.gdshader")
		material.set_shader_parameter("kind",finishes.size())
		material.set_shader_parameter("noise_tex",preload("res://textures/terrain/turbulence.png"))
		material.set_shader_parameter("rime",preload("res://textures/maps/frontier/rime.png"))
		material.set_shader_parameter("rock",preload("res://textures/terrain/granite.png"))
		material.set_shader_parameter("powder",preload("res://textures/terrain/snow.png"))
		finishes[name_]=material
	var shell=finishes.crust
	shell.shader=preload("res://shaders/glacial_crust.gdshader")
	shell.set_shader_parameter("rime",preload("res://textures/maps/frontier/rime.png"))
	var glow=OmniLight3D.new()
	glow.position=Vector3(-539,91,-280)
	glow.light_color=Color("76dfff")
	glow.omni_range=12.
	glow.light_energy=3.2
	add_child(glow)
	var sites=LOCATIONS.duplicate(true)
	for item in sites.values():
		if item.has("size"):item.boxes=[]
	install_sites(sites,MODELS_WINTER,finishes)
	for item in LOCATIONS.values():
		if item.has("size"):
			var model=get_node(item.title)
			var skin=finishes.pelt.duplicate()
			for i in model.mesh.get_surface_count():
				if model.get_surface_override_material(i)==finishes.pelt:model.set_surface_override_material(i,skin)
			var shapes=[]
			for b in item.boxes:
				var span=Vector3(b[3],b[4],b[5])
				shapes.append(AABB(Vector3(b[0],b[1],b[2])-span*.5,span))
			herd.append({mesh=model,center=model.position,skin=skin,scale=item.size,shapes=shapes})
			continue
		offsets[item.title]=Vector2(0,23)
	advance_herd(0.)
	build_routes(["Lodge","Polaris"],LOCATIONS)
	# A low skirt of snow-laden boughs, thinning towards the leader.
	var needles=land.grove.branch(preload("res://textures/effects/spray0.png"))
	needles.set_shader_parameter("frost",true)
	var st=land.grove.surface(needles)
	for i in 48:
		var f=i/48.
		var axis=EAST.rotated(UP,i*2.4+rng.randf_range(-.24,.24))
		var reach=(3.48-2.76*f)*rng.randf_range(.78,1.17)
		land.grove.blade(st,UP*(3.4+11.16*f),axis,reach,reach*.96,.32,-reach*.42+f*.49,2,.94)
	st.index()
	fir=st.commit()
	var grass=land.grove.branch(preload("res://textures/maps/frontier/tussock.png"))
	grass.set_shader_parameter("wind",.18)
	grass.set_shader_parameter("grounded",true)
	grass.set_shader_parameter("relief",land.relief)
	grass.set_shader_parameter("cell_size",land.CELL)
	var strips=land.grove.strip_uvs(4)
	st=land.grove.surface(grass)
	for j in 3:
		var axis=EAST.rotated(UP,j*PI/3.)
		for uv in strips:
			st.set_uv(uv)
			st.set_color(Color.WHITE)
			st.set_normal(UP)
			st.add_vertex(axis*(uv.x-.5)*2.74+UP*(.69-.8*uv.y))
	st.index()
	straw=st.commit()
	build_fire()
	build_weather()
	var ridges=MeshInstance3D.new()
	ridges.name="DistantRidges"
	var plane=PlaneMesh.new()
	plane.size=Vector2.ONE*land.extent*2.
	plane.subdivide_width=255
	plane.subdivide_depth=255
	ridges.mesh=plane
	ridges.custom_aabb=AABB(Vector3(-land.extent,-300,-land.extent),Vector3(land.extent*2.,600.,land.extent*2.))
	ridges.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material=ShaderMaterial.new()
	material.shader=preload("res://shaders/frontier_ridges.gdshader")
	material.set_shader_parameter("relief",land.relief)
	material.set_shader_parameter("span",land.extent*2.)
	ridges.material_override=material
	add_child(ridges)

var flakes=MeshInstance3D.new()
var drift=ShaderMaterial.new()

func build_weather():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	drift.shader=preload("res://shaders/spindrift.gdshader")
	st.set_material(drift)
	for i in 1950:
		var seed_pos=Vector3(rng.randf(),rng.randf(),rng.randf())
		for uv in [Vector2(-1,-1),Vector2(2,-1),Vector2(-1,2)]:
			st.set_uv(uv)
			st.add_vertex(seed_pos)
	flakes.mesh=st.commit()
	flakes.custom_aabb=AABB(Vector3.ONE*-17.,Vector3.ONE*34.)
	flakes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flakes)

func weather(p,storm,dusk):
	var winter=maxf(storm,maxf(.44*dusk,.24*(1.-smoothstep(64.,128.,p.distance_to(Vector3(460,80,-294))))))
	if absf(p.x-555.)<12. and absf(p.z+660.)<4.:winter=0.
	flakes.visible=winter>.01
	if not flakes.visible:return
	flakes.position=p
	drift.set_shader_parameter("intensity",winter)

# Keep the moving collision shapes in each animal's local frame.
var herd=[]
var herd_time=0.
func advance_herd(dt):
	herd_time+=dt
	for i in herd.size():
		var m=herd[i]
		var angle=herd_time*.087+i*.49+2.43
		m.mesh.rotation.y=angle
		m.mesh.position=m.center+Vector3(sin(angle),0,cos(angle))*4.8
		m.skin.set_shader_parameter("stride",herd_time*.4176*TAU/(1.39*m.scale)+i*1.7)

func blocked(a,b):
	if super.blocked(a,b):return true
	if minf(a.x,b.x)>564 or maxf(a.x,b.x)<496 or minf(a.z,b.z)>508 or maxf(a.z,b.z)<462:return false
	for m in herd:
		var local=m.mesh.transform.inverse()
		for shape_ in m.shapes:
			if shape_.intersects_segment(local*a,local*b)!=null:return true
	return false

func resolve(p,hunter):
	var q=super.resolve(p,hunter)
	if absf(q.x-530.)>34 or absf(q.z-485.)>23:return q
	for m in herd:
		if m.mesh.position.distance_squared_to(q)>49:continue
		var v=m.mesh.transform.inverse()*q
		for shape_ in m.shapes:
			var bounds=shape_.grow(.31)
			if not bounds.has_point(v):continue
			var gap=bounds.size*.5-(v-bounds.get_center()).abs()
			# Never push into the seam between the head and shoulders.
			var rear=v.x<bounds.get_center().x
			var outer=(rear and shape_==m.shapes.front()) or (not rear and shape_==m.shapes.back())
			if outer and gap.x<gap.z:v.x=bounds.position.x if rear else bounds.end.x
			else:v.z=bounds.position.z if v.z<bounds.get_center().z else bounds.end.z
		q=m.mesh.transform*v
	return q

var hearth_light:OmniLight3D
func build_fire():
	var hearth=get_node("Last Light Lodge").position+Vector3(4.23,.32,1.4)
	hearth_light=OmniLight3D.new()
	hearth_light.position=hearth+Vector3(-.46,.41,0)
	hearth_light.light_color=Color("ff852b")
	hearth_light.omni_range=5.
	hearth_light.distance_fade_enabled=true
	hearth_light.distance_fade_begin=21.
	add_child(hearth_light)
	for sparks in [false,true]:
		var particles=CPUParticles3D.new()
		particles.name="Sparks" if sparks else "Flames"
		particles.position=hearth
		particles.amount=14 if sparks else 72
		particles.lifetime=1.04 if sparks else .69
		particles.preprocess=particles.lifetime
		particles.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
		particles.emission_box_extents=Vector3(.115,.04,.62)
		particles.direction=UP
		particles.spread=14.
		particles.gravity=Vector3(0,.39,0)
		particles.initial_velocity_min=.67 if sparks else .36
		particles.initial_velocity_max=1.08 if sparks else .86
		particles.scale_amount_min=.52
		particles.scale_amount_max=1.22
		particles.color_ramp=Gradient.new()
		particles.color_ramp.colors=PackedColorArray([Color(1,1,1,0),Color.WHITE])
		var quad=QuadMesh.new()
		quad.size=Vector2(.022,.046) if sparks else Vector2(.32,.64)
		var flame=ShaderMaterial.new()
		flame.shader=preload("res://shaders/hearth.gdshader")
		flame.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
		flame.set_shader_parameter("spark",sparks)
		quad.material=flame
		particles.mesh=quad
		particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		particles.visibility_range_end=34.
		add_child(particles)

func _process(_delta):
	if not hearth_light:return
	var t=Time.get_ticks_msec()*.001
	hearth_light.light_energy=2.95+.42*sin(t*12.)+.23*sin(t*23.)+.16*sin(t*37.)
