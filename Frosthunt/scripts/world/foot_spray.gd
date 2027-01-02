extends Node3D

# Each contact stays where the foot landed. Reuse the two short bursts
# (airborne spray and surface froth) after the previous step has faded.
const LIMIT=12
const RANGE=32.
var pool=[]
var cursor=0

func emitter(foam):
	var fx=CPUParticles3D.new()
	fx.emitting=false
	fx.one_shot=true
	fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.explosiveness=.91
	fx.randomness=.18
	fx.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	fx.emission_box_extents=Vector3(.075,0,.09)
	fx.scale_amount_min=.38
	fx.scale_amount_max=1.1
	fx.color_ramp=Gradient.new()
	fx.color_ramp.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	fx.color_ramp.add_point(.27,Color.WHITE)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/foot_spray.gdshader")
	mat.set_shader_parameter("foam",foam)
	mat.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
	mat.render_priority=125
	if foam:
		fx.mesh=PlaneMesh.new()
		fx.mesh.size=Vector2(.34,.28)
		fx.gravity=Vector3.ZERO
		fx.direction=Vector3.RIGHT
		fx.spread=180.
		fx.lifetime=.46
	else:
		fx.mesh=QuadMesh.new()
		fx.mesh.size=Vector2(.028,.049)
		fx.gravity=Vector3.DOWN*10.
		fx.spread=66.
		fx.lifetime=.54
	fx.mesh.material=mat
	add_child(fx)
	return fx

func burst(surface:Vector3,motion:Vector3,power:float):
	if pool.size()<LIMIT and cursor==pool.size():
		pool.append([emitter(false),emitter(true)])
	var pair=pool[cursor]
	cursor=(cursor+1)%LIMIT
	var forward=motion.slide(Vector3.UP).normalized()
	for i in 2:
		var fx=pair[i]
		var foam=i==1
		var speed=(.85 if foam else 2.3)*power
		fx.amount=roundi((9 if foam else 26)*power)
		fx.initial_velocity_min=speed*.46
		fx.initial_velocity_max=speed
		fx.direction=Vector3.RIGHT if foam else (Vector3.UP+forward*.68).normalized()
		fx.global_position=surface+Vector3.UP*.014
		fx.mesh.material.set_shader_parameter("surface_y",surface.y)
		fx.mesh.material.set_shader_parameter("force",power)
		fx.restart()
		fx.emitting=true

# Anchor each ripple to its stroke so a turn leaves a curved trail.
var ripples=[]
func ripple(point:Vector3,width:float,bow=false):
	var count=0
	for wave in ripples:
		if wave.get_meta("bow")!=bow:continue
		count+=1
		if not wave.visible:
			start_wave(wave,point,width)
			return
	if count>=(16 if bow else LIMIT*2):return
	var wave=MeshInstance3D.new()
	wave.mesh=PlaneMesh.new()
	wave.set_meta("bow",bow)
	if bow:
		wave.mesh.subdivide_width=32
		wave.mesh.subdivide_depth=32
		wave.extra_cull_margin=.3
	wave.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/wake.gdshader")
	mat.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
	mat.set_shader_parameter("bow",bow)
	mat.render_priority=124
	wave.material_override=mat
	add_child(wave)
	ripples.append(wave)
	start_wave(wave,point,width)

func start_wave(wave,point,width):
	wave.global_position=point+Vector3.UP*.013
	wave.scale=Vector3(width,1.,width)
	wave.show()
	var tween=wave.create_tween()
	var mat=wave.material_override
	mat.set_shader_parameter("age",0.)
	tween.tween_method(func(t):mat.set_shader_parameter("age",t),0.,1.,1.54)
	tween.tween_callback(wave.hide)
