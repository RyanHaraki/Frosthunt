extends RefCounted

# A bite in water holds one hunter. Only the host owns the grip timer.
const DURATION=4.
const STROKES=5
const UP=Vector3.UP
const FORWARD=Vector3.FORWARD
const Navigation=preload("res://scripts/animals/navigation.gd")

static func begin(game,d,u):
	if d.has("grip") or game.restrained(u) or u.hp<=0. or d.hp<=0.:return false
	if d.swim<.5 or game.water_level(u.p)<=u.p.y+u.get("lift",0.):return false
	var id=game.players.find_key(u)
	if id==null:return false
	game.set_gear(id,0,u.slot)
	game.reset_jump(u)
	u.erase("journey")
	u.noise=0.
	u.low=false
	u.calling=false
	u.radio_held=false
	u.aiming=false
	u.reload=0.
	u.a=d.a+PI
	u.drag=0.
	u.strokes=0
	u.next_stroke=0.
	d.prey=id
	d.life=u.life
	d.grip={id=id,life=u.life,tow=tow_direction(game.valley,d)}
	d.speed=0.
	return true

static func struggle(u,life):
	if not u or u.life!=life or u.hp<=0. or not u.has("drag"):return
	if u.drag<u.next_stroke or u.strokes>=STROKES:return
	u.next_stroke=u.drag+.14
	u.strokes+=1

# Negative mobility already carries the raptor pin and rise. Use a disjoint
# range and leave a gap between stroke counts for float32 rounding.
static func encode(u):
	return -8.-u.strokes-.75*u.drag/DURATION

static func decode(u,word):
	var value=-8.-word
	u.strokes=floori(value)
	u.drag=(value-u.strokes)*DURATION/.75

static func release_grip(game,d,u):
	d.erase("grip")
	if not u:return
	u.erase("drag")
	u.erase("strokes")
	u.erase("next_stroke")
	if u.hp>0.:
		u.p=game.valley.walk(u.p,true)
		u.noise=game.SWIM_NOISE

# Pull backwards when the channel permits. If the tail points up the
# bank, swim forward or across the current instead of beaching the jaws.
static func tow_direction(land,d):
	var forward=FORWARD.rotated(UP,d.a)
	var side=forward.cross(UP)
	var best=Vector3.ZERO
	var score=-INF
	for direction in [-forward,forward,side,-side,Vector3.ZERO]:
		var room=1.65
		for seconds in [1.,2.,3.,4.]:
			var root=d.p+direction*seconds*1.35
			var head=root+forward*5.48
			room=minf(room,land.water_level(root)-land.h(root.x,root.z)-d.kind.float_depth-.06)
			room=minf(room,land.water_level(head)-land.h(head.x,head.z)-land.SWIM_DRAFT)
		if room>score:
			score=room
			best=direction
			if room>=1.65:break
	return best

static func tick(game,d,dt):
	var u=game.players.get(d.grip.id)
	if not u or u.life!=d.grip.life or not u.has("drag"):
		release_grip(game,d,null)
		return false
	if d.hp<=0. or d.activity!=d.hunt.DRAG or u.hp<=0. or u.strokes>=STROKES:
		release_grip(game,d,u)
		return false
	u.drag+=dt
	var land=game.valley
	var forward=FORWARD.rotated(UP,d.a)
	# Keep the grip through a surface crossing. Limit both bodies to
	# the shallower end of the tow and stop if a solid blocks the pull.
	var root=Navigation.travel(land,d.p,d.p+d.grip.tow*dt*1.35,d.kind)
	var grip=root+forward*5.48
	var flat=Vector3(grip.x,u.p.y,grip.z)
	var feet=land.walk(u.p.move_toward(flat,dt*8.),true)
	var draft=land.water_level(root)-land.h(root.x,root.z)-d.kind.float_depth
	var depth=clampf(minf(draft-.06,feet.y-land.h(feet.x,feet.z)),0.,1.65*smoothstep(0.,1.4,u.drag))
	feet.y-=depth
	if land.clear_line(root+UP*(2.45-depth),feet+UP*1.4) and land.clear_line(u.p+UP,feet+UP):
		d.dive=depth
		d.p=root
		d.phase+=dt*2.8
		u.p=feet
	if u.drag>=DURATION-.00001:
		if u.p.y+1.67<land.water_level(u.p):
			game.down_hunter(u,Vector3.ZERO,"Spinosaurus drowning")
		else:
			game.down_hunter(u,forward*5.,"Spinosaurus bite")
		release_grip(game,d,u)
		return false
	return true

static func frame(game,u):
	var toward=FORWARD.rotated(UP,u.a)
	var focus=u.p+UP*1.34+toward*.86
	var side=toward.cross(UP)
	var offset=UP*.28
	for i in range(12,0,-1):
		var eye=focus+(side*2.66-toward*.67+UP*.29)*i/12.
		if eye.y>game.valley.h(eye.x,eye.z)+.18 and game.valley.clear_line(focus,eye):
			offset=eye-focus
			break
	game.cam.position=focus+offset
	game.cam.look_at(focus,toward if offset==UP*.28 else UP)
	game.cam.fov=68.
