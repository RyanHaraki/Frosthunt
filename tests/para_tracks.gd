extends SceneTree
var errors=[]

# Capture calls before the headless audio backend discards them.
class FootAudio:
	var elapsed=0.
	var valley
	var cue_rng=RandomNumberGenerator.new()
	var impacts=[]
	func run_gain(_distance):return 0.
	func splash(_p,_local,_vol,_rate,_reach,_linear,_low,_slope,_power):return false
	func sample_sound(_stream,p,_local,gain,_pitch,_reach,_grounded,_linear):
		impacts.append([p,gain])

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
	var audio=FootAudio.new()
	audio.valley=v
	var model=g.models[d.id]
	for pace in [1.64,3.8,4.,8.,11.2]:
		audio.impacts.clear()
		var running=pace>=4.
		var expected=2 if running else 4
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
			# Repeated frames with the same phase must not double a contact.
			for repeat in 2:
				t.foot(d,g.elapsed)
				d.kind.animate(audio,d,model,d.p,0.,0.,Vector3.FORWARD,10.,1./60.)
		var feet={}
		for e in t.history:
			var flag=int(e[5])
			var fore=bool(flag&128)
			if running and fore:errors.append("sprinting forefoot")
			var side=1. if flag&1 else -1.
			feet[flag&193]=true
			if absf(e[0]-start.x-side*(.54 if fore else .59))>.002:errors.append("stance")
			if fore!=(e[3]<.45) or not t.active(e):errors.append("size or token")
			var info=g.tracking.describe(e,g.elapsed)
			if not info[4] or info[1]!=("Running" if running else "Walking"):errors.append("metadata")
		if t.history.size()!=expected or feet.size()!=expected:errors.append(["stride",pace,feet,t.history.size()])
		if audio.impacts.size()!=expected:errors.append(["audio contacts",pace,audio.impacts.size()])
		for i in mini(audio.impacts.size(),t.history.size()):
			var e=t.history[i]
			var impact=audio.impacts[i]
			if impact[0].distance_to(v.ground(e[0],e[1]))>.005:errors.append("sound off footprint")
			if bool(int(e[5])&128)!=(impact[1]<-6.):errors.append("wrong limb gain")
		var guest=load("res://scripts/world/trails.gd").new()
		guest.batch(t.pending,g.elapsed,g.elapsed)
		if guest.history!=t.history:errors.append("network")
		guest.free()
	# An abrupt halt must lower the chest without creating new impacts.
	d.speed=0.
	audio.impacts.clear()
	for frame in 16:
		d.kind.animate(audio,d,model,d.p,0.,0.,Vector3.FORWARD,10.,1./60.)
		var pose=d.kind.capture(model)
		if frame==0 and pose.fore_speed<=4.:errors.append("abrupt drop")
		if frame==15 and pose.fore_speed!=0.:errors.append("failed to settle")
	if not audio.impacts.is_empty():errors.append("phantom landing")
	print("Herd tracks and vision ",errors)
	quit(int(not errors.is_empty()))
