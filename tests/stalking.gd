# Control each sight line separately so a nearby plant alone cannot
# decide whether the hunter sees the animal.
class Cover:
	var face=1.
	var chest=1.
	var shoulder=1.
	func clear_line(_a,_b):return true
	func foliage_visibility(_a,b):
		if b.y>22.:return face
		return chest if absf(b.x)<.2 else shoulder
	func hidden(_p):return true
	func walk(p):return p

var checked=false
func stalker():
	var d=beast(0)
	d.p=Vector3(0,20.5,0)
	d.a=0.
	d.goal=players[1].p
	d.mem=4.
	d.prey=1
	d.hunt.quarry=true
	d.hunt.begin(d,PI,true)
	d.hunt.replan=3.
	d.hunt.point=d.goal
	d.fresh=.17
	return d

func advance(d,cover,frame,visible=true):
	if frame%6==0:
		if visible:d.traces[1]={stamp=frame}
		d.hunt.watch(d,players,cover,frame)
	return d.hunt.plan(d,cover,1./60.)

func _process(_dt):
	if checked or not playing:return
	checked=true
	var errors=[]
	var u=players[1]
	u.p=Vector3(0,20.5,-38)
	u.a=PI
	u.pitch=0.
	var cover=Cover.new()
	var slowest=0
	for offset in 6:
		var target=stalker()
		for frame in range(offset,offset+12):
			advance(target,cover,frame)
			if target.hunt.mode=="rush":
				slowest=maxi(slowest,frame-offset+1)
				break
		if target.hunt.mode!="rush" or target.reaction>0.:errors.append("exposed")
	var d=stalker()
	u.pitch=.92
	advance(d,cover,0)
	if d.hunt.watched or d.hunt.exposed:errors.append("looking above")
	u.pitch=0.
	d=stalker()
	cover.chest=.12
	cover.shoulder=.15
	for frame in 18:
		advance(d,cover,frame)
		if not d.hunt.stopped or d.hunt.posture!=1:errors.append("duck")
	if advance(d,cover,18)<=0. or not d.hunt.relocating:errors.append("relocate")
	d.p=d.hunt.point
	for frame in range(19,60):
		advance(d,cover,frame)
		if d.hunt.mode=="rush":break
	if d.hunt.mode!="rush":errors.append("repeat hiding")
	d=stalker()
	cover.face=.16
	for frame in 90:
		advance(d,cover,frame)
		if not d.hunt.stopped or d.hunt.moved_once:errors.append("concealed")
	cover.face=1.
	cover.chest=1.
	d=stalker()
	for frame in 30:advance(d,cover,frame,false)
	if d.hunt.watched or d.hunt.mode=="rush":errors.append("stale evidence")
	# Use the actual perception and movement loops. Grass around the hips
	# must not override a clear view of the face and torso.
	u.p=Vector3(0,190,-20)
	u.noise=0.
	u.low=false
	d=stalker()
	d.p=Vector3(0,190,0)
	d.life=u.life
	var bush=Vector2(0,1.)
	valley.cover_near(Vector2.ZERO)
	valley.canopy[bush]=192.-valley.h(0,1)
	for x in [-1,0]:
		for z in [-1,0]:
			var key=Vector2i(x,z)
			if not valley.cover_bins.has(key):valley.cover_bins[key]=[]
			valley.cover_bins[key].append(bush)
	if not valley.hidden(d.p):errors.append("missing bush")
	tick=0
	for j in 12:
		think(d,1./60.)
		if d.hunt.mode=="rush":break
		tick+=1
	if d.hunt.mode!="rush" or d.speed<=0.:errors.append("failed to launch")
	print("stalk charge frames ",slowest," errors ",errors.slice(0,5))
	get_tree().quit(0 if errors.is_empty() else 1)
