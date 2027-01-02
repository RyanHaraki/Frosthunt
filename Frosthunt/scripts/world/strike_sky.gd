extends Node3D

const SKY_LAYER=1<<17
var material=ShaderMaterial.new()

func setup():
	var sky=MeshInstance3D.new()
	sky.mesh=QuadMesh.new()
	sky.mesh.size=Vector2(2.,2.)
	sky.layers=SKY_LAYER
	sky.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.ignore_occlusion_culling=true
	sky.extra_cull_margin=16.
	material.shader=preload("res://shaders/strike_sky.gdshader")
	material.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
	sky.material_override=material
	add_child(sky)

func advance(t:float,cam:Camera3D):
	global_position=cam.global_position
	material.set_shader_parameter("flight",t)
