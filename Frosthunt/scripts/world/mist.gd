extends MeshInstance3D
func _init():
	mesh=QuadMesh.new()
	mesh.size=Vector2(2,2)
	material_override=ShaderMaterial.new()
	material_override.shader=preload("res://shaders/mist.gdshader")
	material_override.render_priority=124 # Composite translucent cascades after depth-based ambient occlusion.
	extra_cull_margin=1024
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func update(valley):
	var winter=valley.reserve==valley.FRONTIER
	material_override.set_shader_parameter("winter",winter)
	if winter:
		material_override.set_shader_parameter("alpine",preload("res://textures/maps/frontier/alpine.png"))
		material_override.set_shader_parameter("conditions",valley.e.sky.sky_material.get_shader_parameter("conditions"))
	material_override.set_shader_parameter("reach",valley.sight)
	material_override.set_shader_parameter("mist",valley.e.fog_light_color)
