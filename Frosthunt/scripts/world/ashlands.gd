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
	basalt.set_shader_parameter("stone",preload("res://textures/terrain/granite.png"))
	basalt.set_shader_parameter("detail",preload("res://textures/terrain/mineral_pbr.png"))
	basalt.set_shader_parameter("noise_tex",preload("res://textures/terrain/turbulence.png"))
	install_sites(LOCATIONS,ISLAND,{"basalt":basalt})
	for id in LOCATIONS:
		var item=LOCATIONS[id]
		offsets[item.title]=Vector2(0,-24 if id in ["Bore","Landing","Rim"] else 24)
	waterfall=Vector3(740,20,529)
	cascade()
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
