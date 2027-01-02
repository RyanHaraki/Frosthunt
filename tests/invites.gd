extends SceneTree

# Run two copies with the same temporary directory to exercise the real menus and RPCs.
func _initialize():
	run.call_deferred()

func fail(reason):
	push_error(reason)
	quit(1)

func run():
	var args=OS.get_cmdline_user_args()
	var seats=int(args[2]) if args.size()>2 else 2
	var hosting=args[0]=="create"
	var lan="lan" in args
	var path=args[1]+"/code"
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	game.commands.get_node("Multiplayer").pressed.emit()
	var deadline=Time.get_ticks_msec()+45000
	if hosting:
		game.network_menu.get_node("Host hunt").pressed.emit()
		game.lan_only.button_pressed=lan
		game.reserves.get_node("Blackwater Basin").pressed.emit()
		game.quarry.launch.pressed.emit()
		while not lan and game.invite_code.is_empty():
			if Time.get_ticks_msec()>deadline:return fail(game.invite_notice.text)
			await process_frame
		game.pause_menu.open()
		if not lan and not game.pause_menu.get_node("Invite").text.contains(game.invite_code):return fail("Missing invite")
		var file=FileAccess.open(path,FileAccess.WRITE)
		file.store_string("127.0.0.1" if lan else game.invite_code)
		file.close()
		print("Invite ready")
		game.pause_menu.resume()
	else:
		game.network_menu.get_node("Join hunt").pressed.emit()
		game.ip.text=FileAccess.get_file_as_string(path).to_lower()
		if "mismatch" in args:
			var key="application/config/version"
			var version=ProjectSettings.get_setting(key)
			ProjectSettings.set_setting(key,"old")
			game.connect_button.pressed.emit()
			while game.connect_button.disabled:
				if game.playing or Time.get_ticks_msec()>deadline:return fail("Mismatch did not cancel")
				await process_frame
			if game.join_status.text!=game.WRONG_VERSION or not game.ip.editable or not game.multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
				return fail("Bad rejection: "+game.join_status.text)
			print("Version mismatch rejected. Retrying.")
			ProjectSettings.set_setting(key,version)
		game.connect_button.pressed.emit()
	while not game.playing or game.players.size()<seats:
		if Time.get_ticks_msec()>deadline or (not hosting and not game.playing and not game.connect_button.disabled):
			return fail("Join failed: "+game.join_status.text)
		await process_frame
	if game.valley.reserve!=4:return fail("Reserve mismatch")
	print("Connected ", game.players.keys())
	if "caller" in args:
		var other=game.multiplayer.get_peers()[0]
		game.choose_item(game.weapons.size()+1)
		while not game.players[other].get("calling",false):
			if Time.get_ticks_msec()>deadline:return fail("Caller not replicated")
			await process_frame
		while not game.others.has(other) or game.others[other].call_pose<.99:
			if Time.get_ticks_msec()>deadline:return fail("Caller failed to rise")
			await process_frame
		var actor=game.others[other]
		if not actor.caller or not actor.caller.is_visible_in_tree():return fail("Missing remote caller model")
		# Both copies must see the model before either player lowers it.
		FileAccess.open(path+str(game.multiplayer.get_unique_id()),FileAccess.WRITE).close()
		while not FileAccess.file_exists(path+str(other)):
			if Time.get_ticks_msec()>deadline:return fail("Other player missed the caller")
			await process_frame
		game.stow_caller()
		while game.players.has(other) and game.players[other].get("calling",false):
			if Time.get_ticks_msec()>deadline:return fail("Caller still raised")
			await process_frame
		await create_timer(.35).timeout
		if actor.caller.visible:return fail("Caller still visible")
		print("Remote caller raised and stowed")
	if hosting:
		var guest=game.multiplayer.get_peers()[0]
		var first_stamp=game.players[guest].stamp
		while game.players.has(guest) and game.players[guest].stamp==first_stamp:
			if Time.get_ticks_msec()>deadline:return fail("Missing guest movement")
			await process_frame
		if not game.players.has(guest):return fail("Guest vanished")
		print("Received guest movement")
		await create_timer(2.).timeout
		game.leave()
	else:
		while is_instance_valid(game) and not game.closing:
			if Time.get_ticks_msec()>deadline:return fail("Host departure missed")
			await process_frame
		print("Host departure received")
	await create_timer(.4).timeout
	quit()
