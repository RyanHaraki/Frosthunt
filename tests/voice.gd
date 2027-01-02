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
	var bursts=[]
	voice.child_entered_tree.connect(func(node):
		if node is AudioStreamPlayer and str(node.name).begins_with("RadioBurst"):
			bursts.append(node.get_instance_id()))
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
	# The same inventory and shortcuts apply to the host and both guests.
	assert(game.item_count()==game.weapons.size()+2)
	var held=game.selected_item()
	for key in [KEY_9,KEY_Z]:
		var input=InputEventKey.new()
		input.keycode=key
		input.pressed=true
		game.hunt_input(input)
		assert(game.selected_item()==held and not game.radio_held)
	game.choose_item(game.weapons.size()+2,false)
	assert(not game.radio_held and game.selected_item()==held)
	game.preview=0
	game.overlay.inventory_until=game.elapsed+2.
	game.cycle_item(-1)
	assert(game.preview==game.weapons.size()+1)
	game.cycle_item(1)
	assert(game.preview==0)
	game.preview=-1
	game.overlay.inventory_until=0.
	print("Multiplayer inventory passed ",id)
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
		u.low=true
		for other in game.players:
			if other!=1:game.players[other].p=site+Vector3.RIGHT*120.
		voice.route(1,u.life,data)
		for distance in [26.,41.]:
			var d=game.beast(0)
			d.a=0.
			d.p=site+Vector3.FORWARD*distance
			game.raptors.behavior.sense(d)
			if distance<40.:assert(d.hunt.mode=="search" and d.goal==site and not d.hunt.quarry)
			else:assert(d.hunt.mode!="search")
		# Group spawn can fall back to a distant landing. Keep the test peers in range.
		var offset=Vector3.RIGHT*4.
		for other in game.players:
			if other!=1:
				game.players[other].p=game.valley.walk(site+offset,true)
				offset=-offset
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
	# Keep the icon checks free of random spawn cover. voice_cover.gd tests occlusion.
	var peers=voice.listening.keys()
	game.cam.global_position.y+=20.
	for other in peers:game.others[other].global_position.y+=20.
	voice._process(0.)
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
	game.cam.global_position.y-=20.
	for other in peers:game.others[other].global_position.y-=20.
	for other in voice.listening:
		assert(voice._speakers.has(other))
		game.players[other].p=game.players[id].p+Vector3.RIGHT*42.
	voice._physics_process(0.)
	voice._process(0.)
	for other in peers:
		assert(not game.others[other].get_node("VoiceIcon").visible)
	assert(voice.listening.is_empty() and voice._speakers.is_empty())
	for other in game.players:game.players[other].p=saved[other].p
	assert(bursts.is_empty())
	print("Voice routing passed ",id)
	await create_timer(.6).timeout
	# Separate the host from both guests. Leave the second guest's radio off.
	var guests=game.players.keys()
	guests.erase(1)
	guests.sort()
	var partner=guests[0]
	if id==1:
		var direction=Vector3.LEFT if u.p.x>0. else Vector3.RIGHT
		game.pos=game.valley.walk(u.p+direction*100.)
		u.p=game.pos
		# Inject power only in this audio test. Multiplayer players cannot
		# select a handset. Keep the transport and playback checks isolated.
		u.radio=true
		game.players[partner].radio=true
	while not game.players[1].get("radio",false) or not game.players[partner].get("radio",false):await process_frame
	assert(game.players[1].p.distance_to(game.players[partner].p)>70.)
	assert(not game.players[guests[1]].get("radio",false))
	await create_timer(.5).timeout
	var linked=id==1 or id==partner
	if linked:press(true)
	# Receive the opening burst even before the first audible speech packet.
	await create_timer(.25).timeout
	assert(bursts.size()==int(linked))
	for sentence in 2:
		for frame in 8:
			if linked:voice.packet.emit(data)
			await create_timer(.06).timeout
		if sentence==0:
			await create_timer(.55).timeout
			assert(voice.listening.is_empty())
			assert(bursts.size()==int(linked))
			await create_timer(.25).timeout
	assert(bursts.size()==int(linked))
	if id==guests[1]:
		assert(not voice.listening.has(1))
	else:
		var remote=partner if id==1 else 1
		assert(voice.listening.size()==1 and voice.listening.has(remote))
		assert(voice._speakers[remote].max_distance==0.)
		assert(not game.others[remote].voice_icon.visible)
		if id==1:
			for listener in [u,game.players[partner]]:
				assert(listener.radio_noise.origin==listener.p and listener.radio_noise.radius==30.)
				assert(listener.radio_noise.until>game.elapsed-.25)
			assert(not game.players[guests[1]].has("radio_noise"))
			# Isolate the host's receiver from the host's own speech.
			u.erase("voice_noise")
			u.erase("radio_noise")
			voice.route(partner,game.players[partner].life,data)
			for distance in [23.,32.]:
				var predator=game.beast(0)
				predator.id=-1
				predator.a=0.
				predator.p=u.p+Vector3.FORWARD*distance
				game.raptors.behavior.sense(predator)
				if distance<30.:assert(predator.hunt.mode=="search" and predator.goal==u.p and not predator.hunt.quarry)
				else:assert(predator.hunt.mode!="search")
	# Releasing V during silence must still close the radio exactly once.
	await create_timer(.4).timeout
	assert(bursts.size()==int(linked))
	await create_timer(.2).timeout
	if linked:press(false)
	await create_timer(.25).timeout
	assert(bursts.size()==2*int(linked))
	print("Radio bursts across two sentences ",bursts.size()," for peer ",id)
	# Power off during a fresh stream to verify immediate playback cleanup.
	await create_timer(.25).timeout
	if linked:press(true)
	for frame in 6:
		if linked:voice.packet.emit(data)
		await create_timer(.06).timeout
	if linked:assert(voice.listening.size()==1)
	await create_timer(.15).timeout
	if id==1:game.players[partner].radio=false
	while game.players[partner].radio:await process_frame
	if linked:press(false)
	voice._physics_process(0.)
	assert(not voice.listening.has(1) and (id!=1 or not voice.listening.has(partner)))
	print("Stowed radio routing and power-off passed ",id)
	await create_timer(.5).timeout
	quit()
