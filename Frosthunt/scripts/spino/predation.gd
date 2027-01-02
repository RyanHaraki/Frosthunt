extends RefCounted

const Voice=preload("res://scripts/spino/voice.gd")
const River=preload("res://scripts/spino/river.gd")
const UP=Vector3.UP
const FEED_TIME=6.
const FIRST_BITE=4.8
const INTERVAL=1.65

# Server-only decisions. The ordinary pose snapshot carries the pursuit,
# jaw strike and feeding poses. Keep prey slots separate from hunter IDs.
var target=-1
var serial=-1
var next_hunt=0.
var unseen=0.
var bites=0

func choose(game,d):
	var closest=36.
	var chosen=-1
	var forward=Vector3.FORWARD.rotated(UP,d.a)
	for other in game.pack:
		if other.species!=&"utahraptor" or other.hp<=0.:continue
		var delta=other.p-d.p
		var gap=delta.length()
		if gap>=closest or (gap>8. and forward.dot(delta)<-.3*gap):continue
		if not game.valley.clear_line(d.p+UP*2.3,other.p+UP*1.22):continue
		closest=gap
		chosen=other.id
	return chosen

func finish(game,d,delay):
	target=-1
	serial=-1
	next_hunt=game.elapsed+delay
	d.hunt.patrol(d)

func tick(game,d,dt):
	var h=d.hunt
	if d.activity==h.FEED:
		feed(game,d,dt)
		return true
	if d.activity not in [h.PREDATE,h.MAUL]:
		# A wound, caller or hunter sighting can interrupt the hunt.
		if target>=0 or serial>=0:
			target=-1
			serial=-1
			next_hunt=game.elapsed+10.
		if d.activity not in [h.PATROL,h.BANK,h.REST,h.BASK]:return false
		if game.elapsed<next_hunt or (game.tick+d.id)%12!=0:return false
		target=choose(game,d)
		if target<0:return false
		d.goal=game.pack[target].p
		unseen=0.
		h.enter(d,h.PREDATE,7.)
	var prey=game.pack[target]
	if prey.hp<=0. or h.timer<=0. or h.flat_distance(d.p,River.closest_pool(d))>60.:
		finish(game,d,12.)
		return true
	var delta=prey.p-d.p
	var gap=h.flat_distance(d.p,prey.p)
	var clear=game.valley.clear_line(d.p+UP*1.85,prey.p+UP*1.15)
	if clear:
		unseen=0.
		d.goal=prey.p
	else:
		unseen+=dt
		if unseen>.85:
			finish(game,d,9.)
			return true
	if d.activity==h.MAUL:
		h.turn(d,h.flat(d.goal-d.p),dt,2.8)
		# Follow through for the first fifth of a second. A fleeing raptor
		# can still outrun the jaws or cut sideways to escape.
		if h.timer>.42 and gap>4.1:
			h.advance(game,d,dt,Vector3.FORWARD.rotated(UP,d.a),d.speed)
			return true
		d.speed=0.
		if h.timer<=.42 and clear and absf(delta.y)<1.65 and gap>=2.1 and gap<5.35:
			var forward=Vector3.FORWARD.rotated(UP,d.a)
			if forward.dot(delta)>0. and absf(forward.cross(UP).dot(delta))<1.15:
				kill(game,d,prey)
		return true
	h.move_to(game,d,dt,13.)
	if clear and gap<4.95 and gap>=2.1 and Vector3.FORWARD.rotated(UP,d.a).dot(h.flat(delta))>.94:
		var speed=d.speed
		h.enter(d,h.MAUL,.62)
		d.speed=speed
		Voice.emit(game,d,Voice.SNAP)
	return true

func kill(game,d,prey):
	# A predator can hunt outside all players' render distances. Pose
	# the victim before capturing the fall even if the host skipped it.
	var slope=Vector3.FORWARD.rotated(UP,prey.a)
	prey.kind.animate(game,prey,game.models[prey.id],prey.p,0.,0.,slope,INF,0.)
	prey.kind.after_hit(game,prey,d.p)
	prey.speed=minf(prey.speed,1.5)
	game.die(prey,0,"Spinosaurus bite")
	serial=game.fall_serial
	target=-1
	bites=0
	d.hunt.enter(d,d.hunt.FEED,FEED_TIME)
	game.hunt_event(game.blood_spray,prey.p+UP*1.25,Vector3.DOWN,.55,.5)

func feed(game,d,dt):
	var h=d.hunt
	var body=null
	for item in game.remains:
		if item.serial==serial:
			body=item
			break
	if body==null or h.timer<=0.:
		finish(game,d,85.)
		return
	var chest=body.kind.center(body.model)
	var gap=h.flat_distance(d.p,chest)
	if gap<2. or gap>9. or not game.valley.clear_line(d.p+UP*1.6,chest):
		finish(game,d,25.)
		return
	d.goal=chest
	h.turn(d,h.flat(chest-d.p),dt,1.8)
	if gap>4.7:
		h.move_to(game,d,dt,1.65)
		return
	d.speed=0.
	if bites>=3 or h.timer>FIRST_BITE-INTERVAL*bites:return
	# Leave torn hide on the actual ragdoll. The normal reliable impact
	# event replicates both the tug and the persistent mark to each peer.
	var point=Vector3(0.,0.,-.57+.22*bites)
	var mark=["Core",point,Vector3.DOWN,.23]
	var pull=(d.p-chest).normalized()*.78+UP*3.3
	game.hunt_event(game.disturb,serial,[["Core",point,pull,mark]])
	game.hunt_event(game.blood_spray,chest,Vector3.DOWN,.35,.42)
	Voice.emit(game,d,Voice.SNAP)
	bites+=1
