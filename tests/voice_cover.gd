extends SceneTree

# Run with --script tests/voice_cover.gd -- solo map=4.
# Use actual playback and a posed remote hunter without opening a microphone.
var game
var voice
var hunter
var packet=PackedByteArray()

func _initialize():
	create_timer(20.).timeout.connect(func():quit(1))
	run.call_deferred()

func place(listener,speaker):
	game.players[1].p=listener
	game.players[2].p=speaker
	game.cam.global_position=game.hunter_eye(listener,false)
	hunter.global_position=speaker
	for i in 12:hunter.step_pose(1./60.,game.players[2],game.weapons[0])
	game.cam.look_at(hunter.head_position())

func check(title,expected):
	voice.receive(2,game.players[2].life,packet)
	voice._process(0.)
	print(title," icon ",hunter.voice_icon.visible)
	assert(voice._speakers.has(2))
	assert(hunter.voice_icon.visible==expected)

func run():
	game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	voice=game.get_node("Voice")
	game.players[2]=game.players[1].duplicate(true)
	game.players[2].outfit=1
	hunter=game.HUNTER.new()
	game.add_child(hunter)
	hunter.setup(1)
	game.others[2]=hunter
	packet.resize(voice.PACKET_SIZE)
	packet.fill(140)
	var district=game.valley.district
	place(Vector3(-4,20.31,80),Vector3(4,20.31,80))
	check("Open bridge",true)
	# A low wall blocks the head but leaves a clear ray to the raised icon.
	var halfway=game.cam.global_position.lerp(hunter.head_position(),.5)
	district.solid(halfway-Vector3.UP*.9-district.origin,Vector3(.1,2.,4.))
	assert(game.valley.clear_line(game.cam.global_position,hunter.overhead_position()))
	check("Low wall",false)
	# A hunter who ducks behind a shorter barrier must lose the marker too.
	var screen=Vector3(8,20.31,80)
	district.solid(screen+Vector3.UP*.75-district.origin,Vector3(.1,1.5,4.))
	place(Vector3(5,20.31,80),Vector3(11,20.31,80))
	check("Standing behind short barrier",true)
	game.players[2].low=true
	place(Vector3(5,20.31,80),Vector3(11,20.31,80))
	check("Crouched behind short barrier",false)
	game.players[2].low=false
	place(Vector3(42,24,80),Vector3(42,30,80))
	check("Tower floor",false)
	var stand=district.layout(Vector2i(0,4)).bamboo.front().origin
	place(stand-Vector3.RIGHT*3.,stand+Vector3.RIGHT*3.)
	assert(game.valley.screened(game.cam.global_position,hunter.head_position()))
	check("Bamboo",false)
	place(Vector3(1,20.31,80),Vector3(4,20.31,80))
	check("Same side of wall",true)
	quit()
