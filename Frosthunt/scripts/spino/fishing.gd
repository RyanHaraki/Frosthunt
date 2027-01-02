extends RefCounted

# Both banks have small schools. Wildlife owns each fish from the start
# of the hunt. No fish appear when the predator enters its feeding pose.
const WAIT=5.
const REACH=4.7

static func stock(game,d):
	if not game.wildlife or not game.multiplayer.is_server():return
	for site in d.river.route:
		var center=site.p+site.face*REACH
		center.y=game.water_level(center)-.19
		game.wildlife.add_school(center,site.face)

# Hold the same fish while it swims across the muzzle. A hunter can scare
# it out of reach or shoot it during the approach.
static func select_fish(w,d):
	var best=INF
	var chosen=null
	var face=d.river.route[d.hunt.station].face
	for id in w.animals:
		var a=w.animals[id]
		if a.k!=w.FISH or a.state==w.FLEE:continue
		var offset=a.node.position-d.p
		offset.y=0.
		var gap=offset.length()
		if gap<REACH-.58 or gap>7. or face.dot(offset)<gap*.7:continue
		var score=absf(gap-REACH)+.28*absf(face.cross(offset).y)
		if score<best:
			chosen=id
			best=score
	return chosen

static func track(game,d,dt):
	var w=game.wildlife
	if not w:return false
	var h=d.hunt
	if h.timer>=WAIT-dt-.001:d.erase("fish_id")
	var id=d.get("fish_id")
	if id==null or not w.animals.has(id) or w.animals[id].state==w.FLEE:
		id=select_fish(w,d)
		d.fish_id=id
		if id==null:
			d.speed=0.
			return false
	var p=w.animals[id].node.position
	var offset=p-d.p
	offset.y=0.
	var gap=offset.length()
	if gap<REACH-.58 or gap>7.:
		d.erase("fish_id")
		d.speed=0.
		return false
	h.turn(d,offset,dt,.96)
	var forward=Vector3.FORWARD.rotated(Vector3.UP,d.a)
	if forward.dot(offset)<gap*.997:
		d.speed=0.
		return false
	if gap>REACH+.38:
		h.advance(game,d,dt,forward,1.25)
		return false
	d.speed=0.
	if h.timer>WAIT-1.6:return false
	var snout=d.p+forward*REACH
	snout.y=game.water_level(snout)-.19
	if p.distance_to(snout)>.6 or not game.valley.clear_line(d.p+Vector3.UP*1.5,p):return false
	game.guest_event(game.wildlife_eaten,id)
	w.consume(id)
	w.scare(p,9.)
	d.erase("fish_id")
	return true
