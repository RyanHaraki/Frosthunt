extends SceneTree

var game
var errors=[]

func _initialize():run.call_deferred()

func check_peek(slot,at,hidden,low,distance,label):
	var u=game.players[1]
	u.p=at
	u.low=low
	u.noise=0.
	var d=game.beast(slot)
	d.p=at+Vector3.BACK*distance
	d.a=0.
	var pack=game.pack
	game.pack=[d]
	var rate=game.senses_at(d,at,low,0.,false,false)[5]
	var blocked=game.senses_at(d,hidden,low,0.,false,false)[5]
	var key=[d.species,label,low,distance]
	if blocked!=0. or rate<=0. or rate>.35:errors.append([key,"cover",rate,blocked])
	# Two brief looks with time behind cover, followed by a sustained look.
	var acquired=-1
	for i in 80:
		u.p=hidden if i<10 and i%5>=2 else at
		game.tick+=6
		game.elapsed+=.1
		if slot==0:game.raptors.behavior.sense(d)
		else:d.kind.herd.sense(game,d)
		var turned=(d.look>0. or d.hunt.glance_left>0.) if slot==0 else d.herd.watch>0.
		if i<10 and turned:
			errors.append([key,"turned during peek"])
			break
		var reacted=d.hunt.quarry if slot==0 else d.herd.flight>0.
		if reacted:
			acquired=i-9
			break
	if acquired<12:errors.append([key,"recognition ticks",acquired])
	print(key," rate ",rate," ticks ",acquired)
	game.pack=pack

func run():
	game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(72165)
	game.start(0,0,3)
	game.set_physics_process(false)
	var v=game.valley
	# Isolate both sides of one trunk and a dense reed patch above terrain.
	v.trees(Vector2i.ZERO).append(Vector4(12,190,13.5,1.))
	v.register_cover(Vector2(28,13.5),194.-v.h(28,13.5))
	for slot in [0,24]:
		for low in [false,true]:
			for side in [-1.,1.]:
				var trunk=Vector3(12,190,12)
				var reeds=Vector3(28,190,12)
				check_peek(slot,trunk+Vector3.RIGHT*side*.27,trunk,low,20.,"tree")
				check_peek(slot,reeds+Vector3.RIGHT*side*1.47,reeds,low,20.,"grass")
		check_peek(slot,Vector3(12.27,190,12),Vector3(12,190,12),false,5.,"close")
	# Peripheral movement normally triggers a head turn immediately.
	# At 20 m crouch steps are silent, so only the outline should matter.
	var u=game.players[1]
	u.low=true
	u.noise=game.STEP_NOISE[0]
	for x in [12.27,13.]:
		u.p=Vector3(x,190,12)
		var d=game.beast(0)
		d.p=u.p+Vector3.BACK*20.
		d.eye_offset=Vector3.UP*1.9
		d.a=PI/4.
		game.tick+=6
		game.raptors.behavior.sense(d)
		if (d.hunt.glance_left>0.)!=(x==13.):errors.append(["peripheral",x])
	print("Peek errors ",errors)
	quit(int(not errors.is_empty()))
