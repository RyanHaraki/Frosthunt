extends SceneTree

# Run one host and two join processes. Exercise the real RPC path without a microphone.
func _initialize():
	run.call_deferred()

func press(down):
	var event=InputEventKey.new()
	event.keycode=KEY_V
	event.pressed=down
	root.push_input(event,true)

func run():
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	create_timer(24).timeout.connect(func():quit(1))
	while game.players.size()<3 or game.others.size()<2:await process_frame
	var voice=game.get_node("Voice")
	var icon=voice.indicator
	for hunter in game.others.values():
		var mic=hunter.get_node("VoiceIcon")
		assert(mic is Sprite3D and mic.texture==icon.texture and not mic.visible)
		assert(mic.alpha_cut==SpriteBase3D.ALPHA_CUT_DISCARD and not mic.no_depth_test)
	assert(icon is TextureRect and icon.texture and not icon.visible)
	assert(not icon.get_rect().intersects(Rect2(1208,640,44,44)))
	# Test the HUD without requesting access to a physical microphone.
	voice._setup_input()
	voice._mic.stream=AudioStreamGenerator.new()
	press(true)
	voice._physics_process(0.)
	assert(icon.visible and icon.modulate.a>0. and icon.modulate.a<1.)
	press(false)
	voice._physics_process(0.)
	assert(not icon.visible)
	var id=game.multiplayer.get_unique_id()
	var u=game.players[id]
	game.chat.open()
	press(true)
	assert(not voice.held)
	press(false)
	game.chat.close()
	game.pause_menu.open()
	press(true)
	assert(not voice.held)
	press(false)
	game.pause_menu.resume()
	var data=PackedByteArray()
	data.resize(voice.PACKET_SIZE)
	data.fill(145)
	if id==1:
		voice.route(1,u.life-1,data)
		voice.route(1,u.life,data.slice(1))
		assert(not u.has("voice_noise"))
		var site=u.p
		var original=game.players.duplicate(true)
		u.low=true
		for other in game.players:
			if other!=1:game.players[other].p=site+Vector3.RIGHT*120.
		voice.route(1,u.life,data)
		for distance in [26.,41.]:
			var d=game.beast(0)
			d.a=0.
			d.p=site+Vector3.FORWARD*distance
			game.sense(d)
			if distance<40.:assert(d.hunt.mode=="search" and d.goal==site and not d.hunt.quarry)
			else:assert(d.hunt.mode!="search")
		for other in game.players:
			if other!=1:game.players[other].p=original[other].p
		print("Voice hearing and packet validation passed")
	await create_timer(.7).timeout
	for frame in 12:
		press(true)
		assert(voice.held and not game.caller_open)
		voice.packet.emit(data)
		press(false)
		assert(not voice.held)
		await create_timer(.06).timeout
	var saved=game.players.duplicate(true)
	assert(voice.listening.size()==2 and not voice.listening.has(id))
	voice._process(0.)
	var peers=voice.listening.keys()
	for other in peers:
		var hunter=game.others[other]
		var mic=hunter.get_node("VoiceIcon")
		assert(mic.visible and mic.global_position.y>hunter.global_position.y)
	# Expire one stream without a wall-clock delay or more network traffic.
	voice._speakers[peers[0]].set_meta("last_packet",Time.get_ticks_msec()-500)
	voice._physics_process(0.)
	voice._process(0.)
	assert(not game.others[peers[0]].get_node("VoiceIcon").visible)
	assert(game.others[peers[1]].get_node("VoiceIcon").visible)
	voice.receive(peers[0],game.players[peers[0]].life,data)
	voice._process(0.)
	assert(game.others[peers[0]].get_node("VoiceIcon").visible)
	for other in voice.listening:
		assert(voice._speakers.has(other))
		game.players[other].p=game.players[id].p+Vector3.RIGHT*42.
	voice._physics_process(0.)
	voice._process(0.)
	for other in peers:
		assert(not game.others[other].get_node("VoiceIcon").visible)
	assert(voice.listening.is_empty() and voice._speakers.is_empty())
	for other in game.players:game.players[other].p=saved[other].p
	print("Voice routing passed ",id)
	await create_timer(.6).timeout
	quit()
