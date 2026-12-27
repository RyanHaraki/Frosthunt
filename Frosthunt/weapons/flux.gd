extends MeshInstance3D
# One billboard and one shared shell material per equipped plasma weapon.
var surface=ShaderMaterial.new()
var shell
var remaining=0.
var duration=.13

func mount(model,at,diameter,fx):
	name="Flux"
	mesh=QuadMesh.new()
	mesh.size=Vector2.ONE*diameter
	position=at
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.shader=preload("res://weapons/flux.gdshader")
	mesh.material=surface
	for part in model.get_children():
		if not part is MeshInstance3D:continue
		var finish=part.get_surface_override_material(0)
		if finish and finish.get_shader_parameter("arc_cell"):
			if not shell:shell=finish.duplicate()
			part.set_surface_override_material(0,shell)
	# Keep a faint halo at each electrode even between shots.
	for side in [-1.,1.]:
		var halo=fx.glow(model,diameter*.18)
		halo.position=at+Vector3(0.,.04*side,.032-.014*side)*diameter
		halo.modulate=Color(.45,1.,.76,.72)
	hide()
	model.add_child(self)

func discharge(charged):
	duration=.23 if charged else .13
	remaining=duration
	surface.set_shader_parameter("surge",float(charged))

func advance(dt,level):
	var burst=remaining/duration
	remaining=maxf(0.,remaining-dt)
	visible=burst>0. or level>.01
	if shell:shell.set_shader_parameter("excitation",level+burst*1.6)
	if visible:
		surface.set_shader_parameter("fill",level)
		surface.set_shader_parameter("burst",burst)
