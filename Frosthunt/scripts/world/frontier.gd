extends "res://scripts/world/blackwater.gd"

const LOCATIONS=preload("res://models/frontier/sites.gd").DATA
const MODELS_WINTER=preload("res://models/frontier/sites.glb")
var offsets={}
var fir

func landmark_offsets():return offsets

func build(world):
	land=world
	rng.seed=604
	var finishes={}
	for name_ in ["glacier","drift","pelt","canvas","ember","cliff"]:
		var material=ShaderMaterial.new()
		material.shader=preload("res://shaders/frontier.gdshader")
		material.set_shader_parameter("kind",finishes.size())
		material.set_shader_parameter("noise_tex",preload("res://textures/terrain/turbulence.png"))
		material.set_shader_parameter("rock",preload("res://textures/terrain/granite.png"))
		material.set_shader_parameter("powder",preload("res://textures/terrain/snow.png"))
		finishes[name_]=material
	install_sites(LOCATIONS,MODELS_WINTER,finishes)
	for item in LOCATIONS.values():
		offsets[item.title]=Vector2(0,23)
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
