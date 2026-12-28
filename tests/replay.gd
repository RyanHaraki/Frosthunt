
var replay_checked=false
func _process(_dt):
	if replay_checked or not playing:return
	var tree=get_tree()
	var online=not multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	if online and players.size()!=2:return
	replay_checked=true
	var me=players[multiplayer.get_unique_id()]
	if tree.has_meta("replayed"):
		if valley.reserve!=4 or me.hp!=100 or me.score!=0 or death_menu.visible or menu.visible or tree.paused:
			push_error("Replay did not reset the hunt")
			tree.quit(1)
			return
		print("replay passed ",multiplayer.get_unique_id())
		if multiplayer.is_server() and online:await tree.create_timer(1.).timeout
		tree.quit()
		return
	tree.set_meta("replayed",true)
	if multiplayer.is_server():
		players[1].score=3
		players[1].hp=0
		await tree.physics_frame
		await tree.physics_frame
		if online and again_button.visible:
			push_error("Host can interrupt a living guest")
			tree.quit(1)
			return
		for u in players.values():u.hp=0
		await tree.create_timer(.35).timeout
		if not again_button.is_visible_in_tree():
			push_error("No replay button")
			tree.quit(1)
			return
		for down in [true,false]:
			var event=InputEventMouseButton.new()
			event.position=again_button.get_global_rect().get_center()
			event.button_index=MOUSE_BUTTON_LEFT
			event.pressed=down
			get_viewport().push_input(event,true)
