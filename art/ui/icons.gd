extends SceneTree
# Run Godot --path Frosthunt --script ../art/ui/icons.gd with a graphics device.
func _initialize():
	bake.call_deferred()

func glasses():
	var pair=Node3D.new()
	for side in [-1,1]:
		for ring in [[.19,.065,.065,.10,"302d22"],[.14,.073,.073,.018,"ad8843"],[.06,.095,.095,.14,"424435"],[.00,.099,.099,.054,"232521"],[-.09,.090,.116,.15,"666545"],[-.17,.12,.12,.045,"292724"],[-.19,.119,.119,.012,"ae8a4b"],[-.20,.115,.115,.02,"232626"],[.24,.052,.052,.008,"50727a"]]:
			var part=MeshInstance3D.new()
			var cylinder=CylinderMesh.new()
			cylinder.top_radius=ring[1]
			cylinder.bottom_radius=ring[2]
			cylinder.height=ring[3]
			cylinder.radial_segments=16
			part.mesh=cylinder
			part.rotation.x=PI*.5
			part.position=Vector3(side*.125,0,ring[0])
			part.material_override=StandardMaterial3D.new()
			part.material_override.albedo_color=Color(ring[4])
			pair.add_child(part)
	var bridge=MeshInstance3D.new()
	bridge.mesh=BoxMesh.new()
	bridge.scale=Vector3(.12,.034,.05)
	pair.add_child(bridge)
	return pair

func bake():
	var vp=SubViewport.new()
	vp.size=Vector2i(1024,1024)
	vp.transparent_bg=true
	vp.own_world_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(camera)
	var light=DirectionalLight3D.new()
	vp.add_child(light)
	light.rotation_degrees=Vector3(-46,-38,0)
	light.light_energy=.65
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.65
	camera.environment=env
	var folder="res://textures/ui/gear/"
	DirAccess.make_dir_recursive_absolute(folder)
	for id in ["carbine","barrett","double","pistol","thompson","plasma","binoculars"]:
		var item=glasses() if id=="binoculars" else load("res://weapons/"+id+".tres").world_model.instantiate()
		vp.add_child(item)
		if id!="binoculars":preload("res://weapons/handling.gd").new().apply_finish(item)
		var bounds=AABB()
		for mesh in item.find_children("*","MeshInstance3D",true,false):
			var box=mesh.global_transform*mesh.get_aabb()
			bounds=box if not bounds.has_volume() else bounds.merge(box)
		var center=bounds.get_center()
		camera.size=bounds.size.length()*1.07
		camera.look_at_from_position(center+Vector3(-3,1.45,2.55),center)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img=vp.get_texture().get_image()
		img=img.get_region(img.get_used_rect())
		img.adjust_bcs(1.28,1.03,1.1)
		img.fix_alpha_edges()
		var scale=minf(360./img.get_width(),170./img.get_height())
		img.resize(roundi(img.get_width()*scale),roundi(img.get_height()*scale),Image.INTERPOLATE_LANCZOS)
		print(id," ",img.get_size())
		img.save_png(folder+id+".png")
		item.free()
	quit()
