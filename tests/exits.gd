
var exit_checked=false
func _process(_dt):
	if exit_checked:return
	exit_checked=true
	var tree=get_tree()
	var cycle=tree.get_meta("exit_cycle",0)
	if not menu.is_visible_in_tree() or not commands.is_visible_in_tree() or playing or tree.paused or get_viewport().get_camera_3d()!=cam or valley.heights.is_empty():
		push_error("Lobby failed after exit %d"%cycle)
		tree.quit(1)
		return
	if cycle>=3:
		print("exit cycles passed")
		tree.quit()
		return
	tree.set_meta("exit_cycle",cycle+1)
	start(0,4)
	await tree.physics_frame
	await tree.physics_frame
	if cycle==0:
		pause_menu.open()
		pause_menu.get_node("Main menu").pressed.emit()
	else:
		players[1].hp=0
		await tree.physics_frame
		await tree.physics_frame
		if not death_menu.is_visible_in_tree() or pause_menu.visible or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			push_error("Death panel missing")
			tree.quit(1)
			return
		if cycle==1:
			var button=death_menu.get_node("Main menu")
			for down in [true,false]:
				var event=InputEventMouseButton.new()
				event.position=button.get_global_rect().get_center()
				event.button_index=MOUSE_BUTTON_LEFT
				event.pressed=down
				get_viewport().push_input(event,true)
		else:
			var q=InputEventKey.new()
			q.keycode=KEY_Q
			q.pressed=true
			get_viewport().push_input(q,true)
			if closing or not death_menu.visible:
				push_error("Q left the hunt")
				tree.quit(1)
				return
			death_menu.get_node("Main menu").pressed.emit()
	if not closing:
		push_error("Exit input failed")
		tree.quit(1)
