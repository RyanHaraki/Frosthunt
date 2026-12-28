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
	material_override.set_shader_parameter("reach",valley.sight)
	material_override.set_shader_parameter("mist",valley.e.fog_light_color)
