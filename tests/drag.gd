extends SceneTree

const Drag=preload("res://scripts/hunters/drag.gd")
const Water=preload("res://scripts/animals/water.gd")
const DT=1./60.
var errors=[]
var game
var u

func _initialize():run.call_deferred()

func check(ok,label):
	if not ok:errors.append(label)

func step(d,n):
	for i in n:
		game.elapsed+=DT
		game.tick+=1
		game.think(d,DT)

func bite(x=18.):
	var d=game.beast(0)
	game.pack[0]=d
	d.p=game.valley.ground(x,190.)
	d.a=-PI*.5
	Water.sample(game.valley,d)
	u.p=game.valley.walk(Vector3(x+5.,20.,190.),true)
	u.hp=100.
	d.goal=u.p
	d.hunt.windup(d,false)
	for i in 20:
		step(d,1)
		if u.has("drag"):break
	check(u.has("drag") and game.restrained(u),"swimming bite")
	return d

func run():
	game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	game.start(0,4,4)
	game.set_physics_process(false)
	u=game.players[1]
	var d=bite()
	if not u.has("drag"):
		print(errors)
		quit(1)
		return
	step(d,90)
	check(game.water_level(u.p)-u.p.y>2.5 and u.p.x<22.,"underwater pull")
	var key=InputEventKey.new()
	key.keycode=KEY_SPACE
	key.pressed=true
	key.echo=true
	game._input(key)
	Drag.struggle(u,u.life+1)
	check(u.strokes==0,"echo or wrong life")
	key.echo=false
	for count in Drag.STROKES:
		game._input(key)
		game._input(key)
		var peer={}
		Drag.decode(peer,PackedFloat32Array([game.hunter_state(u)])[0])
		check(peer.strokes==count+1 and absf(peer.drag-u.drag)<.001,"peer state")
		step(d,12)
	check(not game.restrained(u) and u.hp>0. and not d.has("grip"),"break free")
	check(absf(u.p.y+game.valley.SWIM_DRAFT-game.water_level(u.p))<.01,"surface")
	d=bite()
	step(d,60)
	d.kind.startled(game,d,1,Vector3.LEFT,55,true)
	step(d,1)
	check(not game.restrained(u) and u.hp>0. and d.activity==d.hunt.RETREAT,"rescue shot")
	d=bite()
	d.hp=0.
	step(d,1)
	check(not game.restrained(u) and u.hp>0.,"dead attacker")
	d=bite()
	game.players.erase(1)
	step(d,1)
	check(not d.has("grip"),"disconnected swimmer")
	game.players[1]=u.duplicate()
	u=game.players[1]
	u.erase("drag")
	# With the tail near shore the original backward drag freed this
	# swimmer at 2.2 s. Choose a deeper tow without losing the grip.
	d=bite(12.)
	step(d,171)
	check(d.p.x>12. and game.restrained(u) and u.p.y<18.,"tow away from bank")
	d.kind.startled(game,d,1,Vector3.LEFT,55,true)
	step(d,1)
	# If the tow still surfaces, keep the same clock and escape progress.
	d=bite(12.)
	d.grip.tow=Vector3.LEFT
	step(d,85)
	Drag.struggle(u,u.life)
	step(d,98)
	check(u.has("drag") and u.strokes==1 and u.p.y+1.67>=game.water_level(u.p),"surface grip")
	step(d,57)
	check(u.hp<=0 and u.death_impulse!=Vector3.ZERO,"surface bite")
	# A wader can be pulled in from the shelf. Dry feet stay out of the drag.
	d=bite(30.)
	step(d,130)
	check(u.p.x<34. and u.p.y<18. and game.restrained(u),"wading pull")
	d.kind.startled(game,d,1,Vector3.LEFT,55,true)
	step(d,1)
	u.p=game.valley.ground(39.,190.)
	check(not Drag.begin(game,d,u),"dry hunter drag")
	d=bite()
	step(d,238)
	check(u.hp>0. and game.restrained(u),"premature drowning")
	step(d,2)
	check(not game.restrained(u) and u.hp<=0.,"drowning")
	print("Swimmer drag errors ",errors)
	quit(int(not errors.is_empty()))
