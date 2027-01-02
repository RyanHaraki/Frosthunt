extends SceneTree

const B=preload("res://scripts/spino/behavior.gd")
const River=preload("res://scripts/spino/river.gd")
const Water=preload("res://scripts/animals/water.gd")
var errors=[]
var g
var land
var u

func _initialize():run.call_deferred()

func check(ok,label):
	if not ok:errors.append(label)

func step(d):
	g.tick+=1
	g.elapsed+=1./60.
	g.think(d,1./60.)

func place(x,z):
	var d=g.beast(g.slots.size()-1)
	d.p=land.ground(x,z)
	d.a=-PI*.5
	g.pack[d.id]=d
	Water.sample(land,d)
	return d

func run():
	g=load("res://hunt.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await process_frame
	seed(721)
	var mask=4
	g.start(0,4,mask)
	g.set_physics_process(false)
	land=g.valley
	u=g.players[1]
	g.dens[0]=Vector2(47.,205.)
	# Verify bed clearance and reconstructed network depth in all three pools.
	for pool in River.POOLS:
		var row=pool[1]
		var d=place((row.x+row.y)*.5,row.z)
		d.dive=3.
		Water.sample(land,d)
		check(d.p.y>=land.h(d.p.x,d.p.z) and d.dive>2.3,["bed",d.p])
		var anchor=d.p
		d.dive=0.
		Water.sample(land,d,false)
		check(d.p==anchor and d.dive>2.3 and d.swim==1.,"guest depth")
	var d=place(6.,190.)
	d.dive=2.
	Water.sample(land,d)
	check(d.dive==0. and d.swim==0.,"shallow bed")
	for noisy in [false,true]:
		d=place(12.,190.)
		u.p=land.walk(Vector3(30.,20.,190.),true)
		u.noise=g.SWIM_NOISE
		g.check_debris(1,u,u.p-Vector3.RIGHT*.1)
		u.noise=0.
		var original=u.p
		var relocated=false
		var warned=false
		var seconds=0.
		var sightings=0
		var hidden=false
		var deepest=0.
		var sideways=0.
		for i in 1680:
			step(d)
			if d.activity==B.STALK:
				seconds+=1./60.
				var dive=d.get("dive",0.)
				deepest=maxf(deepest,dive)
				sideways=maxf(sideways,absf(d.p.z-original.z))
				if dive>2.28:hidden=true
				if hidden and dive<1.88:
					hidden=false
					sightings+=1
			# A fixed world-axis dodge can move straight into the flank.
			# Step across the final bearing after the stalk instead.
			if not relocated and d.activity==B.DIVE:
				relocated=true
				var lateral=d.hunt.flat(d.goal-d.p).cross(Vector3.UP)
				if lateral.x>0.:lateral=-lateral
				u.p=land.walk(u.p+lateral*3.,true)
				if noisy:
					u.noise=g.SWIM_NOISE
					g.check_debris(1,u,u.p-lateral*.1)
					u.noise=0.
			if d.activity==B.WARN:
				warned=true
				check(d.goal==(u.p if noisy else original),"sound tracking")
				if noisy:break
			if d.activity==B.RECOVER:break
		check(seconds>=B.Stalk.MIN_TIME-.02 and seconds<=B.Stalk.MAX_TIME+.02,["stalk duration",seconds])
		check(hidden and deepest>2.4 and sightings in [1,2],["sail passes",sightings,deepest])
		check(sideways>2.,["no flank",sideways])
		check(relocated and warned,["submerged approach",d.p,d.activity])
		if not noisy:check(d.activity==B.RECOVER and u.hp>0. and not u.has("drag"),"evaded")
	# A splash can interrupt a quiet crossing without disclosing where
	# the hunter moved afterwards.
	d=place(20.,190.)
	d.hunt.enter(d,B.LURK,20.)
	u.p=land.ground(450.,450.)
	for i in 130:step(d)
	check(d.dive>2.28,"quiet patrol depth")
	d.a=PI*.5
	u.p=land.walk(Vector3(30.,20.,190.),true)
	u.noise=g.SWIM_NOISE
	g.check_debris(1,u,u.p-Vector3.RIGHT*.1)
	var clue=u.p
	u.noise=0.
	u.p=land.ground(450.,450.)
	for i in 6:step(d)
	check(d.activity==B.CHECK and d.goal==clue and d.dive>2.28 and not d.hunt.quarry,"submerged sound approach")
	var takes=[]
	var peer=B.new()
	var peak=0.
	for i in 600:
		step(d)
		var o=d.hunt.observe
		if not o.active:continue
		peak=maxf(peak,o.lift)
		if o.take>=0 and (takes.is_empty() or o.take!=takes.back()):takes.append(o.take)
		var value=PackedFloat32Array([o.encode(d.hunt.head_yaw)])[0]
		var angle=peer.observe.decode(value)
		check(absf(peer.observe.lift-o.lift)<.003 and absf(angle-d.hunt.head_yaw)<.001,"guest sniff")
		check(d.speed==0. and d.dive<.15 and d.goal==clue,"surface inspection")
	check(takes.size()==2 and peak>.98 and not d.hunt.observe.active,["sniff cycle",takes,peak])
	# Distant intruders receive a display. The animal remembers the intrusion
	# for a limited time and ignores distant hunters outside its feeding area.
	d=place(12.,190.)
	var bank=land.ground(48.,190.)
	d.hunt.confront(g,d,bank,36.)
	check(d.activity==B.DISPLAY,"territorial display")
	u.p=land.ground(500.,500.)
	for i in 130:step(d)
	check(d.activity!=B.WARN and d.activity!=B.CHARGE,"back away")
	d.hunt.confront(g,d,bank,36.)
	check(d.activity==B.WARN,"return during defense")
	g.elapsed+=25.
	d.hunt.confront(g,d,bank,36.)
	check(d.activity==B.DISPLAY,"defense expired")
	d=place(40.,190.)
	d.hunt.confront(g,d,land.ground(76.,190.),36.)
	check(d.activity!=B.DISPLAY and d.activity!=B.WARN,"territory boundary")
	print("Ambush and territory errors ",errors)
	quit(0 if errors.is_empty() else 1)
