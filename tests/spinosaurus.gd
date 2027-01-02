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
	var mask=5 if "mixed" in OS.get_cmdline_user_args() else 4
	g.start(0,4,mask)
	g.set_physics_process(false)
	land=g.valley
	u=g.players[1]
	var slot=g.pack.size()-1
	check(slot==(12 if mask==5 else 0) and g.pack[slot].species==&"spinosaurus","roster")
	check(g.trails.owners.size()==slot+1 and g.survey.points.size()==slot+1,"survey")
	var d=g.pack[slot]
	u.p=d.p+Vector3.RIGHT*18.
	g.device.cycle(g.roster.size()-1)
	check(g.device.plates[g.device.selected]==d.kind.caller_plate,"caller")
	g.use_caller(1,u.life,g.device.selected)
	check(d.hunt.reply>0. and d.activity==B.CHECK and d.goal==u.p,"lure")
	if mask==5:
		var raptor=g.pack[0]
		raptor.p=d.p+Vector3.RIGHT*4.
		g.tick=18-d.id
		d.kind.think(g,d,1./60.)
		check(raptor.hunt.mode=="escape","raptor intimidation")
		for other in g.pack.slice(0,slot):other.p=Vector3(550.,50.,550.)
	u.p=land.ground(-451,414)
	# Follow the actual controller through all six fishing stations.
	for pool in River.POOLS:
		var pos=River.den(land,pool[0],-1.)
		g.dens[slot]=Vector2(pos.x,pos.z)
		d=g.beast(slot)
		g.pack[slot]=d
		var catches=[]
		var swam=false
		var dry_walk=0.
		var hidden=0
		var waits=0
		for frame in 14400:
			var prev=d.activity
			var before=d.p
			step(d)
			if d.activity==B.LURK:
				if prev!=B.LURK:waits+=1
				if d.get("dive",0.)>2.28:hidden+=1
			if d.activity==B.BANK and d.wade==0.:dry_walk+=before.distance_to(d.p)
			if d.swim>.99:swam=true
			if d.activity==B.CATCH and prev!=B.CATCH:catches.append(d.hunt.station)
			if catches.size()==6:break
		print("Underwater patrol ",pos," waits ",waits," hidden seconds ",hidden/60.)
		check(waits==3 and hidden>3*13*60,["submerged crossings",pos,waits,hidden])
		check(dry_walk>10.,["shoreline walk",dry_walk])
		check(swam and catches==[0,1,2,3,4,5],["circuit",pos,catches])
	# A single wet contact can draw it from across the pool. The next
	# position of the silent hunter must not update the remembered splash.
	d=place(46.,190.)
	var splash=land.walk(Vector3(10.,20.,190.),true)
	u.p=splash
	u.noise=24.
	g.check_debris(1,u,splash-Vector3.RIGHT*.1)
	d.hunt.sense(g,d,.1)
	check(d.goal==splash and d.activity==B.CHECK and not d.hunt.quarry,"splash")
	u.p=land.ground(-451,414)
	u.noise=0.
	for frame in 45:step(d)
	check(d.goal==splash and d.prey==0,"heard silent relocation")
	d.kind.startled(g,d,1,Vector3.LEFT,55,true)
	check(d.activity==B.RETREAT,"wounded retreat")
	for frame in 360:step(d)
	check(d.swim>.98,"failed to reach deep water")
	# A strafe after commitment must evade the bite. Remaining in the
	# path must be fatal. Point-blank attacks use the planted swipe.
	for gap in [15.,15.,2.4,4.6]:
		d=place(40.,190.)
		u.hp=100.
		u.p=land.ground(40.+gap,190.)
		d.goal=u.p
		d.prey=1
		d.life=u.life
		d.hunt.quarry=true
		d.hunt.confront(g,d,u.p,gap)
		var dodge=gap==15. and not u.has("dodged")
		var attacks=[]
		for i in 300:
			step(d)
			if d.activity==B.BITE and dodge:
				u.p=land.ground(55.,195.)
				u.dodged=true
			if not attacks.has(d.activity):attacks.append(d.activity)
			if d.activity==B.RECOVER:break
		check((u.hp>0.)==dodge,["attack",gap,dodge,u.hp,d.p,attacks])
		check((B.SWIPE if gap<3. else B.BITE) in attacks,["action",gap,attacks])
	# Check the full transition from a sighting to a swimming bite.
	d=place(14.,190.)
	u.hp=100.
	u.p=land.walk(Vector3(27.,20.,190.),true)
	# The animal is turning away on its patrol. A stroke gives it a
	# place to investigate while visual recognition builds.
	u.noise=g.SWIM_NOISE
	g.check_debris(1,u,u.p-Vector3.RIGHT*.1)
	u.noise=0.
	var warned=false
	var stalked=false
	var grabbed=false
	for i in 1920:
		step(d)
		if d.activity==B.STALK:stalked=true
		if d.activity==B.WARN:warned=true
		if d.activity==B.DRAG:grabbed=true
		if u.hp<=0.:break
	check(stalked and warned and grabbed and u.hp<=0. and d.swim>.99,["swimming attack",d.p,d.activity,warned])
	# Track both limb pairs through a full gait cycle on dry soil.
	u.hp=100.
	d=place(45.,190.)
	var start=g.trails.history.size()
	d.speed=3.
	for i in range(1,62):
		d.phase=i*TAU/60.
		d.p.x+=d.kind.Limbs.stride(d.speed)/60.
		g.record_tracks(d)
	var signs=[]
	for entry in g.trails.history.slice(start):signs.append(int(entry[5])&129)
	signs.sort()
	check(signs==[0,1,128,129],["foot contacts",signs])
	d.speed=0.
	g.pos=d.p+Vector3.BACK*9.
	g.cam.position=g.pos+Vector3.UP*2.
	g.animate(.6)
	var r=g.models[slot]
	var target=r.global_transform*(r.get_bone_pose(3)*d.kind.organs[0][2])
	var across=Vector3.BACK
	g.projectiles.append({owner=1,profile=g.weapons[0],charged=false,volley=63,pellet=0,p=target+across*1.2,v=-across*800.,left=100.,limit=100.})
	g.ballistics(.003)
	check(u.score==1 and d.hp<=0. and g.remains.size()==1,"brain hit")
	if not g.remains.is_empty():
		var body=g.remains[0]
		check(body.rag.bodies.size()==23,"ragdoll")
		for frame in 320:
			await physics_frame
			g.update_bodies(1./60.)
		check(body.rag.bodies.is_empty(),"settlement")
		g.exam.open(body)
		check(g.exam.kind==d.kind and g.exam.visible,"inspection")
		g.close_exam()
		body.ttl=0.
		g.pos=d.p+Vector3.BACK*40.
		u.p=g.pos
		g.update_bodies(.1)
		check(g.remains.is_empty(),"cleanup")
	print("Spinosaurus ",mask," errors ",errors)
	quit(0 if errors.is_empty() else 1)
