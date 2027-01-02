extends SceneTree

const B=preload("res://scripts/spino/behavior.gd")
const Fishing=preload("res://scripts/spino/fishing.gd")
const Fauna=preload("res://scripts/world/fauna.gd")
var errors=[]

func _initialize():run.call_deferred()

func check(ok,label):
	if not ok:errors.append(label)

func run():
	var g=load("res://hunt.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await process_frame
	seed(721)
	g.start(0,4,4)
	g.set_physics_process(false)
	g.players[1].p=g.valley.ground(-451,414)
	var d=g.pack[0]
	var w=g.wildlife
	var peer=Fauna.new()
	root.add_child(peer)
	peer.setup(g.valley)
	Fishing.stock(g,d)
	check(w.animals.size()==12,"two fish per shelf even after a respawn")
	w.refresh(g.players)
	var seen={}
	var snaps=0
	var lost=null
	var dt=1./60.
	for i in 11000:
		g.tick+=1
		g.elapsed+=dt
		w.advance(dt,g.elapsed,g.players)
		var before=d.activity
		var frame=w.snapshot(d.p) if before==B.FISH else null
		g.think(d,dt)
		if d.activity==B.FISH:seen[d.hunt.station]=true
		if d.activity==B.CATCH and before==B.FISH:
			snaps+=1
			check(w.lost.size()==snaps,"every successful bite consumes one fish")
			if w.lost.is_empty():break
			lost=w.lost.keys().back()
			peer.receive(frame)
			check(peer.animals.has(lost),"guest sees live prey")
			if peer.animals.has(lost):
				var fish=peer.animals[lost].target
				var reach=d.p+Vector3.FORWARD.rotated(Vector3.UP,d.a)*Fishing.REACH
				reach.y=g.water_level(reach)-.19
				check(fish.distance_to(reach)<.61,"prey within jaws")
			peer.consume(lost)
			peer.receive(frame)
			check(not peer.animals.has(lost),"late snapshot cannot restore catch")
			check(not w.remains.has(lost) and not w.animals.has(lost),"no duplicate body")
		if seen.size()==6 and d.activity in [B.CATCH,B.BASK,B.BANK,B.PATROL]:break
	check(seen.size()==6 and snaps>0,["live fishing circuit",seen,snaps])
	check(g.players[1].score==0,"no hunter credit")
	var site=d.river.route[0]
	d.p=site.p
	d.a=atan2(-site.face.x,-site.face.z)
	d.hunt.station=0
	d.hunt.enter(d,B.FISH,Fishing.WAIT)
	w.scare(site.p,12.)
	for i in 330:
		g.think(d,dt)
		if d.activity!=B.FISH:break
	check(d.hunt.station==1 and d.activity!=B.CATCH,"fleeing fish cannot be caught")
	for id in w.animals.keys():
		if w.animals[id].k==w.FISH:w.consume(id)
	d.hunt.station=0
	d.hunt.enter(d,B.FISH,Fishing.WAIT)
	for i in 330:
		g.think(d,dt)
		if d.activity!=B.FISH:break
	check(d.hunt.station==1 and d.activity!=B.CATCH,"no catch in empty water")
	peer.queue_free()
	print("Live catches ",snaps," errors ",errors)
	quit(0 if errors.is_empty() else 1)
