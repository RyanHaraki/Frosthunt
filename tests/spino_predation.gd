extends SceneTree

const B=preload("res://scripts/spino/behavior.gd")
const Water=preload("res://scripts/animals/water.gd")
const DT=1./60.
var errors=[]
var game

func _initialize():run.call_deferred()

func check(ok,label):
	if not ok:errors.append(label)

func encounter(x,gap):
	var d=game.beast(12)
	var r=game.beast(0)
	game.pack[12]=d
	game.pack[0]=r
	d.p=game.valley.ground(x,190.)
	r.p=game.valley.ground(x+gap,190.)
	d.a=-PI*.5
	r.a=PI*.5
	Water.sample(game.valley,d)
	Water.sample(game.valley,r)
	game.tick=11
	return d

func step(d):
	game.tick+=1
	game.elapsed+=DT
	game.think(game.pack[0],DT)
	game.think(d,DT)

func run():
	game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(43254)
	game.start(0,4,5)
	game.set_physics_process(false)
	var v=game.valley
	game.players[1].p=v.ground(-451,414)
	game.dens[12]=Vector2(47.,205.)
	for other in game.pack:other.p=v.ground(-440,400)
	# Caller or hunter investigation has priority. Never steal a kill.
	var d=encounter(40.,9.)
	step(d)
	check(d.activity==B.PREDATE,"no pursuit")
	d.hunt.hear_caller(game,d,d.p+Vector3.RIGHT*12.)
	step(d)
	check(d.activity==B.CHECK and d.hunt.predation.target==-1,"caller ignored")
	d=encounter(40.,4.)
	step(d)
	check(d.activity==B.MAUL,"missing windup")
	game.die(game.pack[0],1,"Brain")
	step(d)
	check(game.remains.size()==1 and game.players[1].score==1 and d.activity!=B.FEED,"stolen kill")
	# Follow both autonomous controllers. Raptor swimming speed is lower.
	d=encounter(12.,10.)
	var r=game.pack[0]
	var first=d.p
	var states=[]
	for i in 660:
		step(d)
		if not states.has(d.activity):
			states.append(d.activity)
			var copy={hunt=B.new()}
			var wire=PackedFloat32Array([d.kind.encode_pose(d)])
			d.kind.decode_pose(copy,wire[0])
			check(copy.activity==d.activity,"pose mismatch")
			if d.activity==B.FEED:check(absf(copy.hunt.timer-d.hunt.timer)<.001,"feeding out of sync")
		await physics_frame
		game.update_bodies(DT)
		if d.hunt.predation.bites==3 and d.activity!=B.FEED:break
	check(first.distance_to(d.p)>5. and B.PREDATE in states and B.MAUL in states and B.FEED in states,["pursuit",states])
	check(r.hp==0. and r.dead>0. and game.players[1].score==1,"wild kill scored")
	check(game.remains.size()==2,"ragdoll count")
	if game.remains.size()==2:
		var body=game.remains.back()
		check(body.index==r.id and body.cause=="Spinosaurus bite","wrong victim")
		check(body.marks.size()==3 and game.remains.front().marks.is_empty(),["bite marks",body.marks.size()])
		check(d.hunt.predation.next_hunt>game.elapsed,"no rest after feeding")
	print("Predation ",states," errors ",errors)
	quit(0 if errors.is_empty() else 1)
