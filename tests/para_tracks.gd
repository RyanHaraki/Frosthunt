extends SceneTree
var errors=[]
func _initialize():run.call_deferred()
func run():
	var g=load("res://hunt.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await process_frame
	seed(8317)
	g.start(0,0,3)
	g.set_physics_process(false)
	var v=g.valley
	var d=g.pack[24]
	var r=g.pack[0]
	# Both animals face a stationary hunter over a clear, unobstructed ray.
	for a in [r,d]:
		a.p=Vector3(0,190,0)
		a.a=0.
		var scale=.85 if a==d else 1.
		var reach=128.*scale
		if not is_equal_approx(g.sight_limit(a.p,false,a),reach):errors.append("open distance")
		if not g.senses_at(a,a.p+Vector3.FORWARD*(reach-.3),false,0.,false,false)[0]:errors.append("inside")
		if g.senses_at(a,a.p+Vector3.FORWARD*(reach+.3),false,0.,true,false)[0]:errors.append("outside")
		a.p=Vector3.ZERO
		if not is_equal_approx(g.sight_limit(a.p,true,a),92.*scale):errors.append("mist")
	var t=g.trails
	var survey={}
	for i in range(0,g.survey.prints.size(),t.STRIDE):
		var e=g.survey.prints
		if e[i+7]<24 or e[i+4]!=0.:continue
		survey[int(e[i+5])&193]=true
	if survey.size()!=4:errors.append("survey feet")
	var start=v.ground(93.37641,-255.3564)
	for pace in [1.64,8.]:
		d.p=start
		d.phase=0.
		d.print_step=0
		d.herd.erase("fore_step")
		d.speed=pace
		d.bleeding=true
		t.history.clear()
		t.pending.clear()
		var stride=d.kind.Limbs.stride(pace)
		for i in 121:
			d.phase=TAU*(i/120.)
			d.p=v.floor_at(start+Vector3.FORWARD*stride*i/120.)
			t.foot(d,g.elapsed)
			t.foot(d,g.elapsed)
		var feet={}
		for e in t.history:
			var flag=int(e[5])
			var fore=bool(flag&128)
			var side=1. if flag&1 else -1.
			feet[flag&193]=true
			if absf(e[0]-start.x-side*(.54 if fore else .59))>.002:errors.append("stance")
			if fore!=(e[3]<.45) or not t.active(e):errors.append("size or token")
			var info=g.tracking.describe(e,g.elapsed)
			if not info[4] or info[1]!=("Walking" if pace<6. else "Running"):errors.append("metadata")
		if t.history.size()!=4 or feet.size()!=4:errors.append(["stride",pace,feet,t.history.size()])
		var guest=load("res://scripts/world/trails.gd").new()
		guest.batch(t.pending,g.elapsed,g.elapsed)
		if guest.history!=t.history:errors.append("network")
		guest.free()
	print("Herd tracks and vision ",errors)
	quit(int(not errors.is_empty()))
