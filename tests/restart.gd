extends SceneTree

# This driver stays alive across scene reloads. The files synchronize test
# clicks only. All hunt state goes through the real multiplayer connection.
var room
var hosting
var phase="startup"

func _initialize():
	run.call_deferred()

func mark(key,value="ok"):
	var file=FileAccess.open(room+key,FileAccess.WRITE)
	file.store_string(value)
	file.close()

func wait_for(key):
	phase="waiting for "+key
	while not FileAccess.file_exists(room+key) or FileAccess.get_file_as_string(room+key).is_empty():
		await process_frame

func fail(message):
	push_error(("Host" if hosting else "Guest")+" "+phase+": "+message)
	quit(1)

func click_again():
	phase="clicking Hunt again"
	var button=current_scene.again_button
	if not button.is_visible_in_tree() or button.disabled:
		return fail("Hunt again is unavailable")
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=button.get_global_rect().get_center()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		root.push_input(event,true)

func alive():
	return current_scene!=null and current_scene.playing and not current_scene.closing and current_scene.players.has(1) and current_scene.players[1].hp>0

func run():
	var args=OS.get_cmdline_user_args()
	hosting=args[0]=="create"
	var lan=args[2]=="lan"
	var mode=args[3] if args.size()>3 else "basin"
	var mask={"basin":5,"mixed":3,"herd":2}[mode]
	var reserve=4 if mode=="basin" else 0
	var code=""
	room=args[1]+"/"
	var timeout=Timer.new()
	root.add_child(timeout)
	timeout.timeout.connect(func():fail("timed out"))
	timeout.start(60.)
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	game.commands.get_node("Multiplayer").pressed.emit()
	if hosting:
		game.lan_only.button_pressed=lan
		game.network_menu.get_node("Host hunt").pressed.emit()
		game.reserves.get_node(game.valley.RESERVES[reserve][0]).pressed.emit()
		if mode=="herd":game.quarry.rows.get_node("Utahraptor").button_pressed=false
		game.quarry.launch.pressed.emit()
		if not lan:
			while game.invite_code.is_empty():await process_frame
			code=game.invite_code
		mark("address","127.0.0.1" if lan else code)
	else:
		await wait_for("address")
		game.network_menu.get_node("Join hunt").pressed.emit()
		game.ip.text=FileAccess.get_file_as_string(room+"address")
		game.connect_button.pressed.emit()

	for round_id in 3:
		if mode=="basin":mask=4 if round_id==1 else 5
		if mode=="mixed":mask=2 if round_id==1 else 3
		phase="starting hunt "+str(round_id)
		while not alive() or current_scene.players.size()!=2:await process_frame
		game=current_scene
		if game.valley.reserve!=reserve or game.death_menu.visible or game.menu.visible or paused:
			return fail("Wrong reserve or stale menu")
		if game.selected_species!=mask or game.pack.size()!=game.Species.population(reserve,mask):
			return fail("Wrong animal selection")
		if mode=="basin":
			if game.pack[-1].species!=&"spinosaurus" or game.roster.size()!=(2 if mask==5 else 1):return fail("Wrong Basin roster")
		else:
			if game.pack[-1].species!=&"parasaurolophus" or game.roster.size()!=(2 if mask==3 else 1):
				return fail("Wrong caller or population")
			# Confirm that the second snapshot page updates on mixed hunts.
			if not hosting:
				while game.pack[-1].activity==0 and game.pack[-1].speed==0.:await process_frame
				game.debug_panel.flags[4]=true
				game.request_routes.rpc_id(1,true)
				while game.debug_panel.route(game.pack[-1])==null:await process_frame
				for animal in game.pack:
					var route=game.debug_panel.route(animal)
					if not route[3].is_empty() and route[3][0]!=route[1]:return fail("Guest route missed active waypoint")
				game.request_routes.rpc_id(1,false)
				game.debug_panel.flags[4]=false
				game.device.selected=game.roster.size()-1
				game.sound_caller(game.players[game.multiplayer.get_unique_id()])
			else:
				var peer=game.multiplayer.get_peers()[0]
				while game.players.has(peer) and not game.players[peer].has("call_kind"):await process_frame
				if not game.players.has(peer):return fail("Guest disconnected before calling")
				if game.players[peer].call_kind!=game.roster.size()-1:return fail("Wrong guest call")
		if hosting and game.invite_code!=code:return fail("Invite changed")
		if not game.players.has(game.multiplayer.get_unique_id()):return fail("Wrong peer ID")
		for u in game.players.values():
			if u.score!=0 or u.hp!=100:return fail("Stale hunter state")
		var ready="guest-ready-"+str(round_id)
		if hosting:
			await wait_for(ready)
			phase="receiving guest movement in hunt "+str(round_id)
			var guest=game.multiplayer.get_peers()[0]
			var stamp=game.players[guest].stamp
			while game.players.has(guest) and game.players[guest].stamp==stamp:
				await process_frame
			if not game.players.has(guest):return fail("Guest vanished")
		else:
			mark(ready)
		if lan and mode=="basin" and round_id==0:
			phase="escaping an underwater bite"
			if hosting:
				var d=game.pack[-1]
				var u=game.players[game.multiplayer.get_peers()[0]]
				d.p=game.valley.ground(18.,190.)
				d.a=-PI*.5
				game.AnimalWater.sample(game.valley,d)
				u.p=game.valley.walk(Vector3(23.,20.,190.),true)
				d.goal=u.p
				d.hunt.commitment=Vector3.RIGHT
				d.hunt.enter(d,d.hunt.BITE,.72)
				d.hunt.struck=false
				d.hunt.strike(game,d)
				if not u.has("drag"):return fail("Guest not caught")
				while u.has("drag"):await process_frame
				if u.hp<=0:return fail("Guest failed to escape on host")
				await wait_for("escaped")
			else:
				var guest=game.multiplayer.get_unique_id()
				while not game.players[guest].has("drag"):await process_frame
				while game.players[guest].get("drag",2.)<1.4:await process_frame
				if game.cam.position.y>19.5:return fail("Guest camera above water during drag")
				var key=InputEventKey.new()
				key.keycode=KEY_SPACE
				key.pressed=true
				for count in game.Drag.STROKES:
					game._input(key)
					await create_timer(.3).timeout
					if count+1<game.Drag.STROKES and game.players[guest].get("strokes",0)!=count+1:
						return fail("Guest stroke mismatch")
				if game.players[guest].hp<=0 or game.restrained(game.players[guest]):return fail("Guest escape failed")
				if game.cam.position.y<20.:return fail("Guest camera below water after escape")
				mark("escaped")
		if mode in ["mixed","basin"] and round_id==0:
			phase="synchronizing the fallen animal"
			if hosting:game.die(game.pack[-1],1,"Blood loss")
			while game.remains.is_empty():await process_frame
			var body=game.remains[0]
			if hosting:
				while body.rag.is_physics_processing():await process_frame
				mark("rest",var_to_str(body.model.head.transform))
				await wait_for("rest-ok")
			else:
				# Force local divergence. Only the host rest event can repair it.
				body.rag.freeze_pose()
				body.model.head.position=Vector3.ONE*80.
				await wait_for("rest")
				var target=str_to_var(FileAccess.get_file_as_string(room+"rest"))
				while body.model.head.position.length()>70.:await process_frame
				if body.model.head.position.distance_to(target.origin)>.002:return fail("pose mismatch")
				mark("rest-ok")
		if round_id==2:break

		phase="ending hunt "+str(round_id)
		if hosting:
			game.players[1].hp=0
			await create_timer(.15).timeout
			if game.again_button.is_visible_in_tree():return fail("A guest is still alive")
			for u in game.players.values():
				u.hp=0
				u.score=3
		while not game.death_menu.visible or game.players.values().any(func(u):return u.hp>0):
			await process_frame
		await process_frame
		if hosting and mode in ["mixed","basin"]:
			var row=game.quarry.rows.get_node("Utahraptor")
			row.button_pressed=round_id==1
			await process_frame
			var bit=4 if mode=="basin" else 2
			if game.quarry.mask!=bit+round_id:return fail("Replay selector")
		if round_id==0:
			# The host can play immediately. The guest must opt in.
			if hosting:
				await wait_for("guest-dead")
				click_again()
				while not alive():await process_frame
				current_scene.hunt_event(current_scene.recoil_pose,0,Vector3.UP*17.)
				if current_scene.pack[0].flinch!=Vector3.UP*17.:return fail("Host missed local event")
				await create_timer(.5).timeout
				if current_scene.players.size()!=1:return fail("Guest joined without clicking")
				mark("new-hunt")
			else:
				mark("guest-dead")
				await wait_for("new-hunt")
				if game.pack[0].flinch==Vector3.UP*17.:return fail("Guest received gameplay before joining")
				click_again()
		else:
			# An early guest click queues one join. It cannot restart the host.
			if hosting:
				await wait_for("guest-clicked")
				await create_timer(.5).timeout
				if alive():return fail("Guest restarted the host")
				click_again()
			else:
				click_again()
				mark("guest-clicked")

	print("Replay passed both click orders: ",args[0])
	if hosting:
		game.leave()
	else:
		while is_instance_valid(game) and not game.closing:await process_frame
	await create_timer(.4).timeout
	while not current_scene or current_scene.closing:await process_frame
	current_scene.quit_game()
