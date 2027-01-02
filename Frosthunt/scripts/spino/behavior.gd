extends "res://scripts/animals/state.gd"

const River=preload("res://scripts/spino/river.gd")
const Water=preload("res://scripts/animals/water.gd")
const Voice=preload("res://scripts/spino/voice.gd")
const Limbs=preload("res://scripts/spino/limbs.gd")
const UP=Vector3.UP
enum {PATROL, FISH, CATCH, BASK, CHECK, WARN, CHARGE, BITE, SWIPE, RECOVER, RETREAT, BANK, REST, DIVE, DISPLAY, DRAG, PREDATE, MAUL, FEED}
const Drag=preload("res://scripts/hunters/drag.gd")
const Fishing=preload("res://scripts/spino/fishing.gd")
const Predation=preload("res://scripts/spino/predation.gd")
var predation=Predation.new()
var defend_until=0.
var dive_ready=0.
var last_stroke=0.
var station=0
var ashore=false
var timer=0.
var bellow=0.
var reply=-1.
var commitment=Vector3.ZERO
var struck=false
var patience=0.
var alert_lock=0.

func enter(d,action,seconds):
	d.activity=action
	timer=seconds
	d.avoid=0.
	d.erase("path_plan")
	d.waypoint=d.p
	d.steering=Vector3.ZERO
	mode="escape" if action==RETREAT else ("rush" if action in [CHARGE,BITE,SWIPE] else "roam")
	if action not in [CHARGE,BITE,SWIPE,RETREAT]:d.speed=0.

func patrol(d):
	d.prey=0
	d.mem=0.
	d.fresh=0.
	quarry=false
	var site=d.river.route[station]
	# Cross to dry ground before turning back to fish. The short walk
	# above the waterline also gives the hunter a fresh trail to find.
	if station>0 and not ashore and site.shore.is_finite():
		d.goal=site.shore
		enter(d,BANK,30.)
	else:
		d.goal=site.p
		enter(d,PATROL,35.)

func next_station(d):
	station=(station+1)%d.river.route.size()
	ashore=false
	patrol(d)

func retreat(game,d):
	d.prey=0
	d.mem=0.
	d.fresh=0.
	quarry=false
	d.traces.clear()
	reply=-1.
	d.goal=River.closest_pool(d)
	enter(d,RETREAT,15.)
	if d.swim>.5:
		# Clear the point of impact even if already in the pool.
		d.goal=d.river.deep[0] if d.p.distance_to(d.river.deep[0])>12. else d.river.deep[-1]
	alert_lock=game.elapsed+5.

func investigate(d,point):
	d.goal=point
	d.mem=12.
	if d.activity!=CHECK:enter(d,CHECK,22.)
	patience=2.8

func hear_caller(game,d,source):
	if d.hp<=0 or source.distance_to(d.p)>d.kind.caller_range:return
	if d.activity in [WARN,CHARGE,BITE,SWIPE,RECOVER,RETREAT,DIVE,DRAG,DISPLAY,MAUL,FEED] or quarry:return
	if reply>=0. or game.elapsed<alert_lock:return
	reply=randf_range(.85,2.1)
	alert_lock=game.elapsed+7.
	investigate(d,source)

func sense(game,d,interval):
	# A sound is a fixed search point. Only repeated visual samples can
	# identify a hunter, including a swimmer whose splashes reach farther.
	var nearest=INF
	var heard=null
	var target=0
	var best=INF
	for id in game.players:
		var u=game.players[id]
		if u.hp<=0 or game.restrained(u):continue
		var p=u.p+UP*u.get("lift",0.)
		var gap=d.p.distance_to(p)
		var sample=game.senses_at(d,p,u.low,u.noise,d.mem>0.,false)
		var t=d.traces.get(id,{life=u.life,weight=0.})
		if t.life!=u.life:t={life=u.life,weight=0.}
		if sample and sample[0]:
			var need=game.recognition_time(gap,sample[4],sample[3],u.low,u.noise)
			t.weight=minf(1.,t.weight+interval*sample[5]/need)
			if t.weight>=1. and gap<best:
				target=id
				best=gap
		else:t.weight=maxf(0.,t.weight-.35*interval)
		d.traces[id]=t
		var sound=null
		var contact=u.get("crunch")
		if contact and contact.life==u.life and game.elapsed<=contact.until:
			var radius=contact.reach
			if game.water_level(contact.origin)>contact.origin.y and contact.level>0:radius*=2.2
			if contact.origin.distance_to(d.p)<=radius:sound=contact.origin
		if sound==null and sample and sample[1]:sound=p
		if sound!=null and gap<nearest:
			heard=sound
			nearest=gap
	if target:
		var u=game.players[target]
		d.prey=target
		d.life=u.life
		quarry=true
		d.fresh=.28
		reply=-1.
		confront(game,d,u.p,best)
	elif heard!=null and d.fresh<=0. and game.elapsed>=alert_lock:
		quarry=false
		d.prey=0
		investigate(d,heard)

# Defend the connected fishing shelves. The first distant intrusion
# earns a display. Remaining in the core or returning quickly provokes pursuit.
func territory(d,point):
	var nearest=INF
	for pool in d.river.deep:
		nearest=minf(nearest,flat_distance(point,pool))
	return nearest

func confront(game,d,point,gap):
	var core=territory(d,point)<=38.
	if not core and gap>32.:
		quarry=false
		d.prey=0
		return
	investigate(d,point)
	if game.elapsed<alert_lock:return
	if gap>8. and gap<32. and d.swim>.98 and game.elapsed>=dive_ready and game.water_level(point)>point.y:
		dive_ready=game.elapsed+14.
		var contact=game.players[d.prey].get("crunch")
		last_stroke=contact.until if contact else game.elapsed
		enter(d,DIVE,6.)
	elif core and gap>17. and game.elapsed>=defend_until:
		defend_until=game.elapsed+24.
		enter(d,DISPLAY,2.1)
		Voice.emit(game,d,Voice.CALL)
	elif gap<32. or (core and gap<42.):
		enter(d,WARN,1.16)
		Voice.emit(game,d,Voice.WARN)

func stalk(game,d,dt):
	# Commit to the last observed point. A silent sidestep breaks the
	# ambush. Only a fresh stroke from this hunter can update the bearing.
	var u=game.players.get(d.prey)
	if not u or u.hp<=0. or u.life!=d.life or game.restrained(u):
		patrol(d)
		return
	var sound=u.get("crunch")
	if sound and sound.life==u.life and sound.until>last_stroke and sound.until>=game.elapsed:
		last_stroke=sound.until
		if sound.level>0 and game.water_level(sound.origin)>sound.origin.y and sound.origin.distance_to(d.p)<sound.reach*2.2:
			d.goal=sound.origin
	var gap=flat_distance(d.p,d.goal)
	if timer<=0. or d.navigation.blocked>.45:
		enter(d,RECOVER,1.4)
	elif gap<7.6 or d.swim<.98:
		enter(d,WARN,.82)
		Voice.emit(game,d,Voice.WARN)
	else:
		d.dive=move_toward(d.get("dive",0.),2.58,dt*2.65)
		move_to(game,d,dt,4.7 if timer>4.9 else 7.)

func turn(d,dir,dt,rate):
	if dir.length_squared()>.001:d.a=rotate_toward(d.a,atan2(-dir.x,-dir.z),dt*rate)

func move_to(game,d,dt,speed):
	var dir=d.navigation.guide(game,d,d.goal,dt,12.,.18)
	turn(d,dir,dt,1.85)
	var forward=Vector3.FORWARD.rotated(UP,d.a)
	var pace=Water.pace(d,speed)*smoothstep(.04,.85,forward.dot(dir))
	advance(game,d,dt,forward,pace)

func advance(game,d,dt,forward,speed):
	d.speed=move_toward(d.speed,speed*d.mobility,dt*13.)
	var next=d.navigation.travel(game.valley,d.p,d.p+forward*dt*d.speed,d.kind)
	var travel=Vector2(next.x-d.p.x,next.z-d.p.z).length()
	if travel<dt*d.speed*.4 or not d.navigation.space_free(game.pack,d,next):
		d.navigation.blocked+=dt
		d.speed=0.
		d.avoid=0.
		return
	d.navigation.blocked=0.
	d.p=next
	d.phase+=TAU*travel/Limbs.stride(d.speed)

func strike(game,d):
	if struck:return
	var claw=d.activity==SWIPE
	var forward=Vector3.FORWARD.rotated(UP,d.a)
	var start=d.p+UP*maxf(1.65,game.water_level(d.p)-d.p.y+.23)
	for u in game.players.values():
		if u.hp<=0. or game.restrained(u):continue
		var chest=u.p+UP*(u.get("lift",0.)+(1.48 if game.valley.hunter_swimming(u.p) else (.74 if u.low else 1.15)))
		var delta=chest-start
		var along=forward.dot(delta)
		var lateral=forward.cross(UP).dot(delta)
		if absf(delta.y)>1.65:continue
		if claw:
			if along<.15 or along>3.65 or lateral< -2.25 or lateral>.4:continue
		elif along<2.45 or along>5.65 or absf(lateral)>1.06:continue
		if not game.valley.clear_line(start,chest):continue
		struck=true
		if not claw and Drag.begin(game,d,u):
			enter(d,DRAG,Drag.DURATION)
			return
		game.down_hunter(u,forward*9.+UP*2.,"Spinosaurus claw" if claw else "Spinosaurus bite")
		return

func attack(game,d,dt):
	if d.activity==WARN:
		var bearing=flat(d.goal-d.p)
		if d.swim<.4 and flat_distance(d.goal,d.p)<3.1:bearing=bearing.rotated(UP,-.39)
		turn(d,bearing,dt,3.4)
		if timer>0.:return
		# Commit to the warned line. A sidestep after the warning can
		# evade the entire charge, even if the hunter is still visible.
		commitment=Vector3.FORWARD.rotated(UP,d.a)
		var gap=flat_distance(d.goal,d.p)
		struck=false
		if gap<3.1 and d.swim<.4:enter(d,SWIPE,.83)
		elif gap<5.6:enter(d,BITE,.72)
		else:enter(d,CHARGE,4.8)
		return
	if d.activity==CHARGE:
		d.waypoint=d.goal
		d.steering=commitment
		advance(game,d,dt,commitment,Water.pace(d,12.8))
		# Account for the distance covered during jaw windup. A slow
		# swimmer must approach closer than an animal sprinting on land.
		var reach=4.75+maxf(0.,d.speed-1.65)*.25
		if (d.goal-d.p).dot(commitment)<reach:
			enter(d,BITE,.72)
		elif timer<=0. or d.navigation.blocked>.16:
			enter(d,RECOVER,2.8)
		return
	if d.activity in [BITE,SWIPE]:
		if d.activity==BITE:advance(game,d,dt,commitment,0.)
		else:d.speed=0.
		if timer<=.48 and timer+dt>.48:Voice.emit(game,d,Voice.SNAP)
		if timer<.47 and timer>.18:strike(game,d)
		if d.activity==DRAG:return
		if timer<=0.:enter(d,RECOVER,2.6)
		return
	if timer<=0.:
		alert_lock=game.elapsed+.5
		patrol(d)

func flat_distance(a,b):
	return Vector2(a.x-b.x,a.z-b.z).length()

func think(game,d,dt):
	if d.has("grip") and not Drag.tick(game,d,dt) and d.activity==DRAG and d.hp>0.:
		enter(d,RECOVER,2.6)
	if d.hp<=0.:
		d.dead-=dt
		if d.dead<=0 and game.players.values().all(func(u):return u.p.distance_to(d.home)>game.valley.sight+35.):
			game.pack[d.id]=game.beast(d.id)
		return
	game.bleed(d,dt)
	if d.hp<=0. or d.activity==DRAG:return
	if d.activity not in [DIVE,DRAG] and d.get("dive",0.)>0.:
		d.dive=move_toward(d.dive,0.,dt*4.6)
	timer-=dt
	d.mem=maxf(0.,d.mem-dt)
	d.fresh=maxf(0.,d.fresh-dt)
	d.stun-=dt
	if d.stun>0.:
		d.speed=0.
		return
	if (game.tick+d.id)%18==0:
		for other in game.pack:
			if other==d or other.hp<=0. or other.p.distance_squared_to(d.p)>24.*24.:continue
			if game.valley.clear_line(d.p+UP*2.4,other.p+UP*1.45):other.kind.intimidate(game,other,d.p)
	if d.activity==DIVE:
		stalk(game,d,dt)
		return
	if d.activity==DISPLAY:
		turn(d,flat(d.goal-d.p),dt,2.)
		if timer<=0.:
			patrol(d)
			d.mem=2.
		return
	if d.activity==RETREAT:
		move_to(game,d,dt,9.6)
		if timer<=0. or flat_distance(d.p,d.goal)<2.:
			next_station(d)
		return
	if d.activity in [WARN,CHARGE,BITE,SWIPE,RECOVER]:
		attack(game,d,dt)
		return
	if reply>=0.:
		reply-=dt
		if reply<0.:Voice.emit(game,d,Voice.CALL)
	if (game.tick+d.id)%6==0:sense(game,d,dt*6.)
	if predation.tick(game,d,dt):return
	var gap=flat_distance(d.goal,d.p)
	match d.activity:
		CHECK:
			if d.mem<=0. or timer<=0. or flat_distance(d.p,River.closest_pool(d))>67.:
				alert_lock=game.elapsed+5.
				patrol(d)
			elif gap>4.:move_to(game,d,dt,6.4 if quarry else 4.1)
			else:
				d.speed=0.
				turn(d,flat(d.goal-d.p),dt,2.)
				patience-=dt
				if patience<=0.:patrol(d)
		BANK:
			if gap>.48 and timer>0.:
				move_to(game,d,dt,minf(4.7 if station%2 else 2.45,.7+gap*1.4))
			else:
				ashore=true
				enter(d,REST,randf_range(2.,5.) if station%2 else .35)
		REST:
			if timer<=0.:patrol(d)
		PATROL:
			if timer<=0.:
				next_station(d)
			elif gap>.22:move_to(game,d,dt,minf(3.6,.6+gap*1.6))
			else:
				d.speed=0.
				var face=d.river.route[station].face
				turn(d,face,dt,1.3)
				if Vector3.FORWARD.rotated(UP,d.a).dot(face)>.995:enter(d,FISH,Fishing.WAIT)
		FISH:
			if Fishing.track(game,d,dt):
				enter(d,CATCH,1.7)
				Voice.emit(game,d,Voice.SNAP)
			elif timer<=0.:next_station(d)
		CATCH:
			if timer<=0.:
				enter(d,BASK,randf_range(2.,4.))
				Voice.emit(game,d,Voice.CALL if game.elapsed>=bellow else Voice.HUFF)
				if game.elapsed>=bellow:bellow=game.elapsed+45.
		BASK:
			if timer<=0.:next_station(d)
