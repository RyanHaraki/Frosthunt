extends SceneTree

const B=preload("res://scripts/spino/behavior.gd")
const Water=preload("res://scripts/animals/water.gd")
const DT=1./60.
var game
var u
var failures=[]

func _initialize():run.call_deferred()

func check(ok,label):
	if not ok:failures.append(label)

func place(start,x,target,z):
	var land=game.valley
	game.dens[0]=start
	var d=game.beast(0)
	game.pack[0]=d
	d.p=land.ground(x,z)
	d.a=-PI*.5 if target>x else PI*.5
	Water.sample(land,d)
	u.p=land.walk(Vector3(target,20.,z),true)
	u.hp=100.
	u.noise=0.
	game.tick=0
	check(u.p.y>land.water_level(u.p),"hunter must stand on dry land")
	return d

func step(d):
	game.tick+=1
	game.elapsed+=DT
	game.think(d,DT)

# No forced attack, caller or noise. The animal must recognize the hunter,
# reach the bank and make contact before giving up.
func encounter(d,label,limit):
	var actions=[]
	var started=d.p
	for frame in int(limit*60.):
		step(d)
		if actions.is_empty() or actions.back()!=d.activity:actions.append(d.activity)
		if u.hp<=0. or u.has("drag"):break
	var record=[label,started,u.p,d.p,actions,game.tick*DT]
	print(record)
	check(u.hp<=0. and not u.has("drag") and (B.BITE in actions or B.SWIPE in actions),record)

func run():
	game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(721)
	game.start(0,4,4)
	game.set_physics_process(false)
	u=game.players[1]
	var den=Vector2(47.,205.)
	var d=place(den,20.,39.,190.)
	check(d.swim>.99,"deep start")
	encounter(d,"water to steep bank",26.)
	check(game.tick*DT>=B.Stalk.MIN_TIME,"skipped bank stalk")
	encounter(place(den,12.,49.,190.),"cross pool and climb",9.)
	var bank=Vector2(42.,190.)
	d=place(bank,55.,40.,188.)
	check(d.wade==0.,"dry approach")
	encounter(d,"dry bank",4.)
	# Early lateral motion should get intercepted. Dodge only after the
	# jaws commit and verify that the attacker pivots for a follow-up.
	for late in [false,true]:
		d=place(bank,55.,40.,188.)
		var moved=0.
		var dodged=false
		var first_miss=-1
		var follow=false
		var lock=Vector3.ZERO
		for frame in 300:
			step(d)
			if d.activity==B.BITE and not dodged:
				dodged=true
				lock=d.hunt.commitment
			if (dodged if late else d.activity==B.CHARGE) and moved<3.:
				var stride=DT*(8. if late else 4.)
				u.p=game.valley.walk(u.p+Vector3.BACK*stride,true)
				moved+=stride
			if d.activity==B.RECOVER and first_miss<0 and u.hp>0.:first_miss=frame
			if not follow and first_miss>=0 and d.activity in [B.CHARGE,B.SWIPE,B.BITE]:
				follow=frame-first_miss<40 and lock.dot(Vector3.FORWARD.rotated(Vector3.UP,d.a))<.97
			if u.hp<=0.:break
		var result=[late,moved,first_miss,follow,u.hp,game.tick,d.p,u.p]
		print("Strafe ",result)
		if late:check(first_miss>=0 and follow and d.activity==B.SWIPE and u.hp<=0.,result)
		else:check(moved>1.5 and first_miss<0 and u.hp<=0.,result)
	# A mature trunk sits at (44.92, 175). Do not see or bite through it.
	d=place(bank,49.,43.8,175.)
	var line=game.valley.clear_line(game.sight_eye(d),game.hunter_eye(u.p,false))
	check(not line,"trunk must block initial sight")
	# Step out, then slip back during the bite windup. The hunter remains
	# in jaw range but the trunk blocks the strike.
	var cover=u.p
	u.p=game.valley.walk(cover+Vector3.BACK*.6,true)
	var lunged=false
	for i in 180:
		step(d)
		if d.activity==B.BITE:
			lunged=true
			u.p=game.valley.walk(u.p.move_toward(cover,DT*5.),true)
		if u.hp<=0. or (lunged and d.activity==B.RECOVER):break
	check(lunged and d.activity==B.RECOVER and u.hp>0.,"bite through trunk")
	print("Spinosaurus land failures ",failures)
	quit(int(not failures.is_empty()))
