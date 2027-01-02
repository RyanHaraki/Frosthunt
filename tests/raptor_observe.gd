extends SceneTree

const DT=1./60.
var game
var u
var failures=[]

func _initialize():run.call_deferred()

func step(d):
	game.tick+=1
	game.elapsed+=DT
	game.think(d,DT)

func place():
	var d=game.beast(0)
	game.pack[0]=d
	d.p=game.valley.ground(44.,190.)
	d.a=-PI*.5
	u.p=game.valley.ground(450.,450.)
	u.noise=0.
	return d

func run():
	game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(721)
	game.start(0,4,1)
	game.set_physics_process(false)
	u=game.players[1]
	# Hear a scanner behind the animal. The hidden hunter then moves away.
	var d=place()
	var clue=game.valley.ground(50.,190.)
	d.a=PI*.5
	u.p=clue
	game.record_scan(1,u.life,0)
	game.raptors.behavior.sense(d)
	u.p=game.valley.ground(450.,450.)
	if d.hunt.mode!="search" or d.goal!=clue:failures.append("no scanner clue")
	var count=0
	var site=Vector3.ZERO
	var left=0.
	var right=0.
	for i in 900:
		step(d)
		if d.hunt.observe.active:
			if count==0:site=d.p
			count+=1
			left=minf(left,d.hunt.head_yaw)
			right=maxf(right,d.hunt.head_yaw)
			if d.goal!=clue or d.hunt.quarry or d.speed!=0. or d.p!=site:
				failures.append("moved or acquired hidden prey")
				break
	print("Raptor inspection frames ",count," distance ",site.distance_to(clue)," yaw ",[left,right])
	if count<180 or count>250 or site.distance_to(clue)>2.25 or left>-.3 or right<.3 or d.hunt.mode!="roam":
		failures.append("search duration, turn or release")
	# A lost target's last known position is a clue. Do not wait for
	# pursuit memory to expire. Clear sight interrupts the sweep.
	d=place()
	d.prey=1
	d.life=u.life
	d.mem=4.
	d.hunt.mode="rush"
	d.hunt.quarry=true
	d.goal=d.p+Vector3.RIGHT
	for i in 40:step(d)
	if not d.hunt.observe.active:failures.append("lost prey")
	u.p=game.valley.ground(46.,190.)
	for i in 6:step(d)
	if d.hunt.observe.active or d.hunt.mode!="rush" or d.fresh<=0.:failures.append("reacquire")
	d=place()
	d.prey=1
	d.life=u.life
	d.mem=game.SOUND_MEMORY
	d.goal=d.p+Vector3.RIGHT
	d.hunt.begin(d,d.a,true)
	step(d)
	if not d.hunt.observe.active or d.hunt.quarry:failures.append("sprint clue")
	d=place()
	d.detour={site=d.p,next=0.,remaining=10.}
	step(d)
	if not d.hunt.observe.active or d.speed>0.:failures.append("caller arrival")
	for i in 255:step(d)
	if d.has("detour") or d.hunt.observe.active:failures.append("caller release")
	d=place()
	d.hunt.investigate(d,d.p+Vector3.RIGHT*20.,false)
	d.hunt.search_left=0.
	step(d)
	if d.hunt.observe.active:failures.append("unreachable clue")
	print("Raptor observation failures ",failures)
	quit(int(not failures.is_empty()))
