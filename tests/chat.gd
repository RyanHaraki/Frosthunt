extends SceneTree
# Run two instances with --script tests/chat.gd and user arguments host / join.
func _initialize():
	run.call_deferred()

func press(code,unicode=0):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.unicode=unicode
		event.pressed=down
		root.push_input(event,true)

func run():
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	create_timer(25).timeout.connect(func():quit(1))
	while game.others.is_empty():await process_frame
	var host=game.multiplayer.is_server()
	var peer=game.others.values()[0]
	var delta=peer.position-game.pos
	game.yaw=atan2(-delta.x,-delta.z)
	game.pitch=.07
	var chat=game.chat
	press(KEY_ENTER)
	press(KEY_M,109)
	press(KEY_C,99)
	press(KEY_T,116)
	assert(chat.entry.text=="mct" and game.scanner.ready_at==0. and not game.overlay.opened and not game.crouched)
	press(KEY_ESCAPE)
	assert(not chat.entry.visible and not game.pause_menu.visible)
	if host:
		game.publish_chat(1,"  ")
		game.publish_chat(1,"a".repeat(121))
		assert(chat.feed.get_child_count()==0)
		while chat.feed.get_child_count()==0:await process_frame
		assert(chat.feed.get_child(0).text=="Scout   Ready?")
		press(KEY_ENTER)
		chat.entry.text="Meet me by the river."
		press(KEY_ENTER)
	else:
		await create_timer(.6).timeout
		press(KEY_KP_ENTER)
		chat.entry.text="Ready?"
		press(KEY_ENTER)
		while chat.feed.get_child_count()<2:await process_frame
		assert(chat.feed.get_child(1).text=="Ranger   Meet me by the river.")
	assert(peer.has_node("SpeechBubble"))
	await create_timer(.5).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/hunt-after.png")
		press(KEY_ENTER)
		chat.entry.text="On my way"
		await create_timer(.25).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/hunt-input.png")
		press(KEY_ESCAPE)
		print("FPS ",Engine.get_frames_per_second())
	await create_timer(3.5).timeout
	assert(not peer.has_node("SpeechBubble"))
	assert(chat.feed.get_child_count()==2)
	print("Chat passed")
	if host:await create_timer(.5).timeout
	quit()
