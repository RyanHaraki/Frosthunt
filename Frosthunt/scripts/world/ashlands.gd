extends "res://scripts/world/blackwater.gd"

const LOCATIONS=preload("res://models/ashlands/sites.gd").DATA
const ISLAND=preload("res://models/ashlands/sites.glb")
var offsets={}

func landmark_offsets():return offsets

func build(world):
	land=world
	rng.seed=744
	var basalt=ShaderMaterial.new()
	basalt.shader=preload("res://shaders/basalt.gdshader")
	basalt.set_shader_parameter("spring_atlas",preload("res://models/blackwater/surfaces.png"))
	basalt.set_shader_parameter("stone",preload("res://textures/terrain/granite.png"))
	basalt.set_shader_parameter("detail",preload("res://textures/terrain/mineral_pbr.png"))
	basalt.set_shader_parameter("noise_tex",preload("res://textures/terrain/turbulence.png"))
	install_sites(LOCATIONS,ISLAND,{"basalt":basalt})
	for id in LOCATIONS:
		var item=LOCATIONS[id]
		offsets[item.title]=Vector2(0,-24 if id in ["Bore","Landing","Rim"] else 24)
	waterfall=Vector3(740,20,529)
	cascade(true)
	headwaters()
	skirt(740,529,31,164,9.)
	skirt(-889,-180,21,260,3.)
	skirt(-889,-180,10,84,3.)
	skirt(740,557,32,173,14.)
	skirt(-340,1090,20,74,14.)
	build_routes(["Bore"],LOCATIONS)
	for d in decks:
		if not d[3]:pier.append(d)
	for p in [Vector3(649,20,-545),Vector3(670,20,-548),Vector3(632,20,-541),Vector3(622,52,50),Vector3(4,137,-124)]:
		vent(p)

func vent(at):
	var vapor=MeshInstance3D.new()
	var batch=SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 26:
		var phase=Vector2(i/26.,rng.randf())
		for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			batch.set_uv(corner)
			batch.set_uv2(phase)
			batch.add_vertex(Vector3.ZERO)
	vapor.mesh=batch.commit()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/steam.gdshader")
	mat.set_shader_parameter("atlas",preload("res://textures/terrain/mist.png"))
	vapor.material_override=mat
	vapor.position=at
	vapor.custom_aabb=AABB(Vector3(-7,-3,-7),Vector3(19,19,14))
	vapor.visibility_range_end=135.
	vapor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vapor)

# Centre, height and half width follow the channel cut in art/maps/ashlands.py.
func channel(up):
	var x=734.+7.*sin(up*.087)*smoothstep(0.,22.,up)
	var w=3.35+1.5*smoothstep(0.,23.,up)+7.5*exp(-pow((up-83.)/12.,2.))
	return Vector3(x,33.76+.034*up,w)

func water_level(p):
	var up=521.15-p.z
	if up<-.001 or up>96.001 or absf(p.x-734.)>23.:return 20.
	var row=channel(up)
	return row.y if absf(row.x-p.x)<row.z+1.6 else 20.

func headwaters():
	var stream=MeshInstance3D.new()
	stream.name="Spring creek"
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/spring.gdshader")
	mat.set_shader_parameter("turbulence",preload("res://textures/terrain/turbulence.png"))
	mesh.set_material(mat)
	for j in 96:
		for corner in [Vector2(-1,0),Vector2(1,0),Vector2(1,1),Vector2(-1,0),Vector2(1,1),Vector2(-1,1)]:
			var up=j+corner.y
			var row=channel(up)
			var offset=corner.x*(row.z+1.6)
			mesh.set_uv(Vector2(offset,up))
			mesh.set_normal(UP)
			mesh.add_vertex(Vector3(row.x+offset,row.y,521.15-up))
	mesh.index()
	stream.mesh=mesh.commit()
	stream.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.visibility_range_end=215.
	add_child(stream)
