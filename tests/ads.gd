# Run with a graphical renderer from the repository root.
# godot --path Frosthunt --script "$PWD/tests/ads.gd" -- solo
extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	for i in 10:await physics_frame
	# At this distance v80 visibly rounded weapon vertices as the camera swayed.
	game.arrive(game.players[1],game.valley.walk(Vector3(1510,0,1110)))
	var errors=[]
	for slot in game.weapons.size():
		game.draw_gear(1,slot)
		game.raised=1.
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_RIGHT
		event.pressed=true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for i in 60:
			await physics_frame
			if game.aim==1.:break
		await RenderingServer.frame_post_draw
		if game.aim!=1. or game.weapon_camera.fov!=game.cam.fov:errors.append(["aim",slot])
		if game.weapon.scoped:
			if game.weapon_image.visible or not game.optic.visible:errors.append(["scope",slot])
		else:
			var frame=game.weapon_view.get_texture().get_image()
			if not game.weapon_image.visible or frame.get_used_rect().size.y<frame.get_height()*.35:
				errors.append(["missing weapon",slot])
			for i in 15:await physics_frame
			await RenderingServer.frame_post_draw
			if frame.get_data()!=game.weapon_view.get_texture().get_image().get_data():
				errors.append(["sight drift",slot])
		event.pressed=false
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	print("ADS errors ",errors)
	if errors.is_empty():game.quit_game()
	else:quit(1)
