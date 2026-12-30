extends MeshInstance3D
func _init():
	mesh=QuadMesh.new()
	mesh.size=Vector2(2,2)
	material_override=ShaderMaterial.new()
	material_override.shader=preload("res://shaders/mist.gdshader")
	material_override.render_priority=124 # Composite translucent cascades after depth-based ambient occlusion.
	material_override.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
	extra_cull_margin=1024
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func update(valley):
	var winter=valley.reserve==valley.FRONTIER
	material_override.set_shader_parameter("winter",winter)
	if winter:
		material_override.set_shader_parameter("relief",valley.relief)
		material_override.set_shader_parameter("span",valley.extent*2.)
	material_override.set_shader_parameter("reach",valley.sight)
	material_override.set_shader_parameter("mist",valley.e.fog_light_color)
