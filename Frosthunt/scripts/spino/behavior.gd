extends "res://scripts/animals/state.gd"

const River=preload("res://scripts/spino/river.gd")
const Water=preload("res://scripts/animals/water.gd")
const Voice=preload("res://scripts/spino/voice.gd")
const Limbs=preload("res://scripts/spino/limbs.gd")
const UP=Vector3.UP
const CLAW_RANGE=3.6
enum {PATROL, FISH, CATCH, BASK, CHECK, WARN, CHARGE, BITE, SWIPE, RECOVER, RETREAT, BANK, REST, DIVE, DISPLAY, DRAG, PREDATE, MAUL, FEED, STALK, LURK}
const Drag=preload("res://scripts/hunters/drag.gd")
const Fishing=preload("res://scripts/spino/fishing.gd")
const Predation=preload("res://scripts/spino/predation.gd")
const Stalk=preload("res://scripts/spino/stalk.gd")
var shadow=Stalk.new()
var predation=Predation.new()
var defend_until=0.
var dive_ready=0.
var last_stroke=0.
var ambush=false
var last_seen=-INF
var next_sample=0.
var lead=Vector3.ZERO
var focus_until=0.
var lurked=false
var station=0
var ashore=false
var timer=0.
var bellow=0.
var reply=-1.
var commitment=Vector3.ZERO
var struck=false
var caller_ready=0.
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
	ambush=false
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
	lurked=false
	station=(station+1)%d.river.route.size()
	ashore=false
	patrol(d)

func retreat(game,d):
	ambush=false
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

func hear_caller(game,d,source):
	if d.hp<=0 or source.distance_to(d.p)>d.kind.caller_range:return
	if d.activity in [WARN,CHARGE,BITE,SWIPE,RECOVER,RETREAT,STALK,DIVE,DRAG,DISPLAY,MAUL,FEED] or quarry:return
	if reply>=0. or game.elapsed<maxf(caller_ready,alert_lock):return
	reply=randf_range(.85,2.1)
	caller_ready=game.elapsed+7.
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
			# Pause a patrol turn while resolving a clear nearby silhouette.
			if gap<42. and sample[5]>.75 and t.weight<1.:focus_until=game.elapsed+.11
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
	last_seen=game.elapsed
	next_sample=game.elapsed+.075
	lead=Vector3.ZERO
	ambush=false
	var wet=game.water_level(point)>point.y
	var bank=gap<26. and core and not game.valley.district.on_deck(point)
	if gap>8. and gap<32. and d.swim>.98 and game.elapsed>=dive_ready and (wet or bank):
		var delay=shadow.begin(game.valley,d)
		dive_ready=game.elapsed+delay+14.
		var contact=game.players[d.prey].get("crunch")
		last_stroke=contact.until if contact else game.elapsed
		if delay>0.:enter(d,STALK,delay)
		else:enter(d,DIVE,7.)
	elif core and gap>17. and game.elapsed>=defend_until:
		defend_until=game.elapsed+24.
		enter(d,DISPLAY,.68)
		Voice.emit(game,d,Voice.WARN)
	elif gap<32. or (core and gap<42.):
		enter(d,WARN,.1 if gap<6. else .31)
		if gap>=6.:Voice.emit(game,d,Voice.HUFF)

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
	if d.activity==STALK:
		if timer>0.:
			shadow.swim(game,d,dt)
			return
		enter(d,DIVE,8.)
	var gap=flat_distance(d.p,d.goal)
	if timer<=0. or d.navigation.blocked>.45:
		enter(d,RECOVER,1.4)
	elif gap<7.6 or d.swim<.98:
		ambush=true
		enter(d,WARN,.55)
	else:
		d.dive=move_toward(d.get("dive",0.),2.58,dt*2.65)
		move_to(game,d,dt,7.)

func turn(d,dir,dt,rate):
	if dir.length_squared()>.001:d.a=rotate_toward(d.a,atan2(-dir.x,-dir.z),dt*rate)

func move_to(game,d,dt,speed,point=null):
	var dir=d.navigation.guide(game,d,d.goal if point==null else point,dt,12.,.18)
	turn(d,dir,dt,1.85)
	var forward=Vector3.FORWARD.rotated(UP,d.a)
	var pace=Water.pace(d,speed)*smoothstep(.04,.85,forward.dot(dir))
	advance(game,d,dt,forward,pace)

func advance(game,d,dt,forward,speed):
	d.speed=move_toward(d.speed,speed*d.mobility,dt*(20. if d.activity==CHARGE else 13.))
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
		# The neck reaches uphill from a floating torso. Keep the old
		# height gate between floors and check solids along the strike.
		var rise=1.65
		var site=game.valley.district
		if not claw and d.wade>.05 and site and not site.on_deck(u.p) and not site.on_deck(d.p):
			rise+=clampf(along*.19,0.,.95)
		if absf(delta.y)>rise:continue
		if claw:
			if along<.15 or along>3.65 or lateral< -2.25 or lateral>.4:continue
		elif along<(1. if d.swim>.4 else 2.45) or along>5.65 or absf(lateral)>1.06:continue
		if not game.valley.clear_line(start,chest):continue
		struck=true
		if not claw and Drag.begin(game,d,u):
			enter(d,DRAG,Drag.DURATION)
			return
		game.down_hunter(u,forward*9.+UP*2.,"Spinosaurus claw" if claw else "Spinosaurus bite")
		return

# Re-sample only a previously identified hunter. Keep the last known
# position behind cover. A glimpse cannot steer the charge through foliage.
func track(game,d):
	if game.elapsed<next_sample or not quarry:return
	next_sample=game.elapsed+.075
	var u=game.players.get(d.prey)
	if not u or u.life!=d.life or u.hp<=0. or game.restrained(u):
		quarry=false
		return
	var point=u.p+UP*u.get("lift",0.)
	var sample=game.senses_at(d,point,u.low,u.noise,true,false)
	if not sample or not sample[0] or sample[5]<.45:return
	var elapsed=game.elapsed-last_seen
	if elapsed>.001 and elapsed<.24:
		var velocity=(point-d.goal)/elapsed
		velocity.y=0.
		lead=lead.lerp(velocity.limit_length(9.),.55)
	else:lead=Vector3.ZERO
	d.goal=point
	last_seen=game.elapsed

func windup(d,claw):
	struck=false
	commitment=Vector3.FORWARD.rotated(UP,d.a)
	enter(d,SWIPE if claw else BITE,.56 if claw else .52)

func pursue(game,d,dt):
	var gap=flat_distance(d.goal,d.p)
	var target=d.goal
	# Cut across a sustained strafe. Lose the lead if sight breaks.
	if game.elapsed-last_seen<.15:
		target+=lead*clampf((gap-4.)/17.,.08,.46)
	var dir=flat(target-d.p)
	var claw=gap<CLAW_RANGE and d.swim<.4
	if claw:dir=dir.rotated(UP,-.39)
	var reach=4.9+maxf(0.,d.speed-1.4)*.18
	var nearby=gap<=reach
	var clear=nearby and game.valley.clear_line(d.p+UP*maxf(1.65,game.water_level(d.p)-d.p.y+.23),d.goal+UP*1.15)
	if not clear:
		dir=d.navigation.guide(game,d,target,dt,14.,.09)
	turn(d,dir,dt,lerpf(4.6,1.65,smoothstep(3.,14.,d.speed)))
	var forward=Vector3.FORWARD.rotated(UP,d.a)
	var alignment=forward.dot(dir)
	if clear and alignment>.984:
		windup(d,claw)
		return
	if timer<=0. or d.navigation.blocked>.36 or territory(d,d.p)>70.:
		enter(d,RECOVER,.5)
		return
	var speed=14.6*smoothstep(.28,.95,alignment)
	if nearby:speed=minf(speed,5.)
	advance(game,d,dt,forward,Water.pace(d,speed))

func attack(game,d,dt):
	# Only the final lunge is locked. Preserve an underwater approach's
	# remembered splash through the first strike, even after surfacing.
	if d.activity in [DISPLAY,WARN,CHARGE,RECOVER] and not ambush:track(game,d)
	if d.activity==DISPLAY:
		turn(d,flat(d.goal-d.p),dt,3.2)
		if timer>0. and flat_distance(d.p,d.goal)>15.:return
		if game.elapsed-last_seen>.29 or not quarry:
			patrol(d)
			return
		enter(d,CHARGE,8.)
	if d.activity==WARN:
		var bearing=flat(d.goal-d.p)
		if d.swim<.4 and flat_distance(d.goal,d.p)<CLAW_RANGE:bearing=bearing.rotated(UP,-.39)
		turn(d,bearing,dt,4.4)
		if timer>0.:return
		enter(d,CHARGE,8.)
	if d.activity==CHARGE:
		pursue(game,d,dt)
		return
	if d.activity in [BITE,SWIPE]:
		if d.activity==BITE:advance(game,d,dt,commitment,0.)
		else:d.speed=0.
		if timer<=.36 and timer+dt>.36:Voice.emit(game,d,Voice.SNAP)
		if timer<=.35 and timer>.1:strike(game,d)
		if d.activity==DRAG:return
		if timer<=0.:
			ambush=false
			enter(d,RECOVER,.43 if not struck else .85)
		return
	turn(d,flat(d.goal-d.p),dt,3.8)
	if timer>0.:return
	if quarry and game.elapsed-last_seen<.24 and flat_distance(d.p,d.goal)<32. and territory(d,d.p)<66.:
		enter(d,CHARGE,5.)
	else:
		patrol(d)

func flat_distance(a,b):
	return Vector2(a.x-b.x,a.z-b.z).length()

func think(game,d,dt):
	if not observe.active:head_yaw=move_toward(head_yaw,0.,dt*3.)
	if d.has("grip") and not Drag.tick(game,d,dt) and d.activity==DRAG and d.hp>0.:
		quarry=false
		ambush=false
		alert_lock=game.elapsed+1.5
		enter(d,RECOVER,.85)
	if d.hp<=0.:
		d.dead-=dt
		if d.dead<=0 and game.players.values().all(func(u):return u.p.distance_to(d.home)>game.valley.sight+35.):
			game.pack[d.id]=game.beast(d.id)
		return
	game.bleed(d,dt)
	if d.hp<=0. or d.activity==DRAG:return
	# Stay below the surface on the approach to a sound. Start rising
	# before reaching it so the nostrils clear the water for inspection.
	var hidden=d.activity==LURK or (d.activity==CHECK and d.get("dive",0.)>.55 and flat_distance(d.goal,d.p)>6.)
	if hidden:
		d.dive=move_toward(d.get("dive",0.),Stalk.DEEP,dt*1.85)
	elif d.activity not in [STALK,DIVE,DRAG] and d.get("dive",0.)>0.:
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
	if d.activity in [STALK,DIVE]:
		stalk(game,d,dt)
		return
	if d.activity==RETREAT:
		move_to(game,d,dt,9.6)
		if timer<=0. or flat_distance(d.p,d.goal)<2.:
			next_station(d)
		return
	if d.activity in [DISPLAY,WARN,CHARGE,BITE,SWIPE,RECOVER]:
		attack(game,d,dt)
		return
	if reply>=0.:
		reply-=dt
		if reply<0.:Voice.emit(game,d,Voice.CALL)
	if (game.tick+d.id)%6==0:sense(game,d,dt*6.)
	if game.elapsed<focus_until and d.activity in [PATROL,BANK]:
		d.speed=move_toward(d.speed,0.,dt*13.)
		return
	if predation.tick(game,d,dt):return
	var gap=flat_distance(d.goal,d.p)
	match d.activity:
		CHECK:
			if d.fresh<=0.:quarry=false
			if d.mem<=0. or timer<=0. or flat_distance(d.p,River.closest_pool(d))>67.:
				alert_lock=game.elapsed+5.
				patrol(d)
			elif gap>4.:move_to(game,d,dt,6.4 if quarry else 4.1)
			else:
				d.speed=0.
				turn(d,flat(d.goal-d.p),dt,2.)
				if not quarry and d.get("dive",0.)<.15 and not observe.search(game,d,dt):patrol(d)
		LURK:
			# Hold a crossing even when no hunter has entered the pool.
			turn(d,flat(d.goal-d.p),dt,.45)
			if timer<=0.:enter(d,BANK,30.)
		BANK:
			var hide=d.river.hides[station>>1]
			if not lurked and station%2 and hide.is_finite() and timer>0.:
				if d.swim>.98 and Stalk.depth(game.valley,d.p)>=5.08:
					lurked=true
					enter(d,LURK,randf_range(15.,25.))
				else:move_to(game,d,dt,4.7,hide)
			elif gap>.48 and timer>0.:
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
