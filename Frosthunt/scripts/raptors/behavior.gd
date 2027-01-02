extends RefCounted
const Navigation=preload("res://scripts/animals/navigation.gd")
# Host-side Utahraptor pursuit, perception and attacks.
const UP=Vector3.UP
var game

func identified(d,id):
	if not game.players.has(id) or not d.traces.has(id):return false
	var t=d.traces[id]
	var u=game.players[id]
	if u.hp<=0 or t.life!=u.life or game.tick-t.stamp>24 or (t.weight<.62 and d.prey!=id):return false
	# An earlier glimpse cannot reveal a shooter now behind foliage.
	var sample=game.senses_at(d,u.p+UP*u.get("lift",0.),u.low,u.noise,true,false)
	return sample!=null and sample[0]


func alert(d,id,duration,wounded):
	if not game.players.has(id) or d.hp<=0 or d.has("maul"):return
	if not wounded and d.fury>0 and d.prey!=id:return
	if wounded:d.hunt.sound_only=false
	if d.prey!=id or d.life!=game.players[id].life or d.mem<=0:
		d.track=Vector3.ZERO
		d.look=0.
		d.fresh=0.
	d.prey=id
	d.life=game.players[id].life
	d.goal=game.players[id].p
	d.mem=max(d.mem,duration)
	if wounded:
		d.fury=duration
		d.reaction=0.
		if d.lunge>0:return
		d.stun=.055
		d.lunge=0.
		d.cool=min(d.cool,.35)
		d.charge=0.
		d.cry=1.6

func turn_head(d,dt):
	var h=d.hunt
	h.glance_left=maxf(0.,h.glance_left-dt)
	var run=smoothstep(3.,13.,d.speed)
	var goal=.11*sin(game.elapsed*1.57+d.id)*(1.-run)
	var focused=h.quarry and d.fresh>0.
	if focused or h.glance_left>0.:
		var point=d.goal if focused else h.glance_at
		var offset=point-game.sight_eye(d)
		if offset.x*offset.x+offset.z*offset.z>.01:
			goal=angle_difference(d.a,atan2(-offset.x,-offset.z))
	elif h.sound_left>0.:
		goal=h.listen_angle(d)
	elif h.mode=="stalk" and d.mem>0.:
		goal=clampf(angle_difference(d.a,atan2(d.p.x-d.goal.x,d.p.z-d.goal.z)),-.48,.48)
	var limit=lerpf(1.12,.38,run)
	# Keep the skull and sight cone on the observed prey during a lateral
	# stalk. Full-speed pursuit still needs the neck aligned for a leap.
	if focused and h.mode=="stalk":
		limit=lerpf(deg_to_rad(98.),.38,smoothstep(7.,14.,d.speed))
	if d.lunge>0. or d.stun>0. or h.mode=="escape":
		h.glance_left=0.
		goal=0.
	# A quick look toward movement, then a slower return to scanning.
	var speed=5.6 if focused or h.glance_left>0. or h.sound_left>0. else 2.45
	h.head_yaw=move_toward(h.head_yaw,clampf(goal,-limit,limit),dt*speed)


func sense(d):
	var fleeing=d.hunt.mode=="escape"
	var best=INF
	var hunter=0
	var watch=0.
	var clue=d.p
	var sound_clue=false
	var loud=false
	var heard_at=d.p
	var visual=false
	var glance_score=0.
	var glance_id=0
	for id in game.players:
		var u=game.players[id]
		var diff=u.p-d.p
		var dist=diff.length()
		if u.hp<=0 or dist>game.valley.sight:
			d.traces.erase(id)
			continue
		var aware=d.hunt.quarry and d.prey==id and d.life==u.life
		# Another hunter cannot distract a raptor from confirmed prey.
		if d.hunt.quarry and not aware:continue
		var sample=game.senses_at(d,u.p+UP*u.get("lift",0.),u.low,u.noise,aware,fleeing)
		if sample==null:continue
		var seen=sample[0]
		var impact=u.get("crunch")
		var stepped=impact!=null and impact.life==u.life and game.elapsed<impact.until and d.p.distance_to(impact.origin)<=impact.reach
		var heard=sample[1] or stepped
		var sprint=(sample[1] and u.noise>25. and not u.low) or (stepped and impact.level==2)
		var source=impact.origin if stepped and not seen else u.p
		var urgent=sample[2]
		if fleeing and not seen:continue
		var facing=sample[3]
		var reach=sample[4]
		var trace=d.traces.get(id,{life=u.life,weight=0.,stamp=-100,p=u.p,v=Vector3.ZERO})
		if trace.life!=u.life:
			d.traces.erase(id)
			continue
		if seen:
			var gap=(game.tick-trace.stamp)/60.
			var v=(u.p-trace.p)/maxf(.016,gap)
			v.y=0.
			# Sample only visible movement. Hold the last point across brief
			# occlusion, without following a hidden hunter's transform.
			var moving_target=u.noise>0. or (gap<.25 and v.length_squared()>.16)
			var following=d.hunt.glance_left>0. and d.hunt.glance_id==id
			var distinct=sample[5]>=.999 or trace.weight>=.16
			if distinct and not aware and not fleeing and moving_target and (following or facing<game.DIRECT_DOT):
				var priority=(3. if following else 1.)*(1.+u.noise/40.)/maxf(dist,4.)
				if priority>glance_score:
					glance_score=priority
					glance_id=id
			trace.v=trace.v.lerp(v.limit_length(7.6),.57) if gap<.25 else Vector3.ZERO
			trace.p=u.p
			trace.stamp=game.tick
			var duration=game.recognition_time(dist,reach,facing,u.low,u.noise)
			# A loud sprint still gives away the sound source immediately.
			# Accumulate visual evidence through foliage even during a sprint.
			var instant=(urgent or sprint) and sample[5]>=.999
			trace.weight=1. if instant else minf(1.,trace.weight+.1*sample[5]/duration)
		elif heard:
			trace.weight=minf(.48,trace.weight+(.25 if stepped and impact.level==1 else (.26 if urgent else .11)))
		else:trace.weight=maxf(0.,trace.weight-.085)
		d.traces[id]=trace
		# A glimpse must not delay a sound investigation. Keep the sound
		# separate so footsteps cannot speed up visual identification.
		trace.steps=minf(.48,trace.get("steps",0.)+.11) if heard else 0.
		var evidence=maxf(trace.weight,.25 if stepped and impact.level==1 else trace.steps)
		if (seen or heard) and (evidence>watch or aware):
			watch=evidence
			clue=source
			sound_clue=heard
		# Scans, charge sounds and speech give fixed clues. They add no visual
		# evidence and cannot trigger the close sprint attack.
		for pulse in [u.get("scan_noise"),u.get("charge_noise"),u.get("voice_noise"),u.get("radio_noise"),u.get("switch_noise")]:
			if pulse!=null and pulse.life==u.life and game.elapsed<pulse.until and not fleeing and not pulse.listeners.has(d.id):
				if d.p.distance_squared_to(pulse.origin)<=pow(pulse.get("radius",game.SCAN_HEARING),2):
					pulse.listeners[d.id]=true
					if not sprint and not (aware and seen) and (watch<.5 or aware):
						watch=.5
						clue=pulse.origin
						sound_clue=true
		if aware and not seen:continue
		var investigating=d.hunt.mode=="search" or d.hunt.sound_only
		var recognized=seen and (aware or trace.weight>=1. or (investigating and sample[5]>=.999))
		if not sprint and not recognized:continue
		if d.fury>0 and d.prey!=id:continue
		var cost=dist*(.25 if urgent else (.54 if aware else 1.))
		if cost<best:
			best=cost
			hunter=id
			visual=recognized
			loud=sprint
			heard_at=source
	if glance_id and not hunter:
		d.hunt.glance_at=d.traces[glance_id].p
		d.hunt.glance_id=glance_id
		d.hunt.glance_left=.72
	if hunter:
		d.hunt.glance_left=0.
		var new_target=d.mem<=0 or d.prey!=hunter or d.life!=game.players[hunter].life
		var h=d.hunt
		var committed=d.fury>0. or d.lunge>0. or d.charge>0. or (not new_target and h.mode=="rush")
		alert(d,hunter,game.SOUND_MEMORY if loud else 4.5,false)
		if d.prey!=hunter:return
		if visual:
			if not h.quarry:h.last_direction=h.flat(d.goal-d.p)
			h.quarry=true
			d.track=d.traces[hunter].v
			if d.track.length_squared()>1.:h.last_direction=h.flat(d.track)
			d.fresh=.17
			h.facing=Vector3.FORWARD.rotated(UP,game.players[hunter].a)
			h.sound_only=false
		else:
			# Never infer heading, velocity or a new position from silence.
			d.goal=heard_at
			d.track=Vector3.ZERO
			d.fresh=0.
			if new_target:h.sound_only=true
		if committed:return
		if not visual:h.listen_at(d,heard_at)
		var gap=d.p.distance_to(d.goal)
		if loud and visual and gap<=game.CLOSE_SPRINT:
			h.mode="rush"
			h.freeze=0.
			h.rest=0.
			d.reaction=0.
			return
		if new_target:
			h.begin(d,game.players[hunter].a if visual else d.a,loud)
			h.next_breath=game.cue_rng.randf_range(3.8,6.5)
			h.next_leaves=game.cue_rng.randf_range(2.8,4.6)
		elif loud and h.mode=="stalk":
			h.sprint_clue=true
	elif d.hunt.quarry:
		# Hidden prey can give away a new position by making a sound.
		if sound_clue:
			d.fresh=0.
			d.track=Vector3.ZERO
			d.hunt.listen_at(d,clue)
			if d.hunt.mode=="search":
				d.hunt.investigate(d,clue,false)
			else:
				if d.goal.distance_squared_to(clue)>9.:
					d.hunt.replan=0.
					d.hunt.rest=0.
				d.goal=clue
	elif not fleeing and sound_clue and watch>.16 and d.hunt.sound_only and d.mem>0. and d.hunt.mode=="stalk":
		# A quieter second noise can redirect a sprint investigation.
		d.hunt.listen_at(d,clue)
		if d.goal.distance_squared_to(clue)>9.:
			d.hunt.replan=0.
			d.hunt.rest=0.
		d.goal=clue
	elif not fleeing and d.mem<=0 and watch>.16:
		if sound_clue:
			d.hunt.listen_at(d,clue)
			d.hunt.investigate(d,clue)
			return
		if d.hunt.mode=="search":return
		if d.look<=0:d.pause9=.78
		d.look=1.45
		d.goal=clue

# 0: long leap. 1: short intercept. 2: check stride, then spring.
func choose_attack(d):
	var cross=absf(d.track.dot(Vector3.RIGHT.rotated(UP,d.a)))
	var roll=randf()
	d.attack=0 if roll<(.22 if cross>2 else .42) else (1 if roll<.70 else 2)
	d.check=.10 if d.attack==2 else 0.
	d.commit=[8.8,5.15,6.8][d.attack]+randf_range(-.55,.55)
	d.charge=1.48

# Only the host advances this clock, during undisturbed patrol or rest.
# Keep the charge warning independent of these quiet calls.
func roaming_voice(d,dt):
	if d.hp<=0 or d.hunt.mode!="roam" or d.mem>0 or d.cry>0 or d.stun>0 or d.cool>0 or d.lunge>0 or d.look>0:return
	if not d.has("call_wait"):d.call_wait=game.cue_rng.randf_range(12.,52.)
	d.call_wait-=dt
	if d.call_wait>0:return
	d.call_wait=game.cue_rng.randf_range(48.,96.)
	# Give each local caller a clear window, including its hunting partner.
	for other in game.pack:
		if other==d or other.hp<=0:continue
		if other.p.distance_squared_to(d.p)<d.kind.CONTACT_RANGE*d.kind.CONTACT_RANGE and game.elapsed-other.get("called_at",-100.)<14.:
			d.call_wait=game.cue_rng.randf_range(15.,25.)
			return
	voice(d)

func voice(d):
	d.called_at=game.elapsed
	d.call_take=(d.call_take+game.cue_rng.randi_range(1,2))%3 if d.has("call_take") else game.cue_rng.randi_range(0,2)
	game.hunt_event(game.animal_call,d.id,d.hunt.eye(d),d.kind.CONTACT,0,d.call_take,game.cue_rng.randf_range(.87,1.04))


# Trigger before the leap, including close ambushes that skip the windup.
func rush_warning(d,closing):
	if not closing:
		d.warned=false
		return
	# A long pursuit can start outside audible range. Keep the warning
	# pending until it carries to the target, even after a wound call.
	if not d.get("warned",false) and d.p.distance_to(d.goal)<=game.RUN_REACH:
		game.hunt_event(game.animal_call,d.id,d.p,d.kind.RUSH)
		d.cry=3.
		d.warned=true
		d.warn_until=game.elapsed+.38


func pounce(d,id):
	var u=game.players[id]
	var to=u.p-d.p
	to.y=0.
	var landing=raptor_move(d.p,u.p-to.normalized()*1.34)
	if not game.bite_clear(landing,u) or landing.distance_to(u.p)>1.85:return false
	d.a=atan2(-to.x,-to.z)
	d.p=landing
	d.prey=id
	d.life=u.life
	d.hunt.quarry=true
	d.maul=0.
	d.damage_rate=u.hp/game.MAUL_TIME
	d.lunge=0.
	d.speed=0.
	d.charge=0.
	d.check=0.
	game.set_gear(id,0,u.slot)
	game.reset_jump(u)
	u.erase("journey")
	u.noise=0.
	u.low=false
	u.calling=false
	u.radio_held=false
	u.a=d.a+PI
	u.pin=0.
	game.hunt_event(game.animal_call,d.id,u.p,d.kind.POUNCE,id)
	return true

func release_pin(d):
	var u=game.players.get(d.prey)
	if u and u.life==d.life and u.has("pin"):
		u.erase("pin")
		if u.hp>0.:u.recovery=0.
	d.erase("maul")
	d.erase("damage_rate")
	if d.hp>0.:
		d.hunt.flee_from(d,game.valley,Vector3.BACK.rotated(UP,d.a),null,false)

func maul_tick(d,dt):
	var u=game.players.get(d.prey)
	if not u or u.life!=d.life or u.hp<=0. or not u.has("pin") or d.hp<=0.:
		release_pin(d)
		return
	var previous=d.maul
	d.maul+=dt
	u.pin=d.maul
	for i in 4:
		var contact=.4+.75*i
		if previous<contact and d.maul>=contact:
			game.hunt_event(game.animal_call,d.id,u.p,d.kind.BITE,d.prey,i%3)
	u.hp-=d.damage_rate*dt
	if d.maul>=game.MAUL_TIME-.00001 or u.hp<=0.:
		game.down_hunter(u,Vector3.ZERO)
		release_pin(d)


func raptor_step(p):
	return game.valley.walk(p,true,.51)

func raptor_move(before,target):
	# Even lunges and delayed simulation ticks must cross a solid in
	# increments smaller than the animal's radius.
	var delta=target-before
	delta.y=0.
	var count=maxi(1,ceili(delta.length()/.22))
	var p=before
	for i in count:
		var next=raptor_step(p+delta/count)
		if Vector2(next.x-p.x,next.z-p.z).length_squared()>.28*.28:break
		if game.valley.push_stones(next,.50)!=next:break
		if game.valley.district and game.valley.district.crosses_model(p,next):break
		p=next
	return p


func follow_structure(d,dt):
	if d.prey==0 or d.hunt.mode=="escape" or d.stun>0 or d.cool>0 or d.lunge>0 or d.reaction>0:
		d.erase("route")
		return false
	if d.mem<=0 and not d.has("route"):return false
	# Keep ordinary hunting tactics on unobstructed ground.
	if not d.has("route"):
		if d.get("route_retry",0.)>game.elapsed:return false
		if not game.valley.district.near_structure(d.p,d.goal):
			d.route_retry=game.elapsed+.25
			return false
		if absf(d.p.y-d.goal.y)<.4 and game.bite_clear(d.p,{"p":d.goal}):
			d.route_retry=game.elapsed+.12
			return false
	if d.p.distance_to(d.goal)<2.85 and game.bite_clear(d.p,{"p":d.goal}):
		d.erase("route")
		return false
	# Use only the last seen or heard position. Finish investigating that
	# location even when the hunter moves silently out of sight.
	if not d.has("route") or d.route.goal.distance_to(d.goal)>1.1:
		var path=game.valley.district.pursuit_path(d.p,d.goal)
		if path.is_empty():
			d.erase("route")
			d.route_retry=game.elapsed+.32
			return false
		d.route={points=path,index=0,goal=d.goal,until=game.elapsed+9.}
	var route=d.route
	while route.index<route.points.size() and d.p.distance_to(route.points[route.index])<.17:
		route.index+=1
	if route.index>=route.points.size() or game.elapsed>=route.until:
		d.erase("route")
		return false
	d.waypoint=route.points[route.index]
	var diff=d.waypoint-d.p
	diff.y=0.
	d.steering=diff.normalized()
	d.a=rotate_toward(d.a,atan2(-diff.x,-diff.z),dt*8.)
	var before=d.p
	var speed=6.8*d.mobility*smoothstep(-.18,.8,Vector3.FORWARD.rotated(UP,d.a).dot(d.steering))
	d.p=raptor_move(d.p,before+d.steering*minf(diff.length(),dt*speed))
	d.speed=before.distance_to(d.p)/dt
	d.phase+=dt*d.kind.gait.phase(d.speed)
	d.avoid=0.
	d.charge=0.
	return true

func move_raptor(d,dt):
	d.activity=0
	# A stopped animal has no active waypoint, even if a previous plan remains.
	d.waypoint=d.p
	d.steering=Vector3.ZERO
	if d.has("maul"):
		if d.hp>0:game.bleed(d,dt)
		if d.has("maul"):maul_tick(d,dt)
		return
	if d.hp<=0:
		d.dead-=dt
		if d.dead<=0 and game.players.values().all(func(u):return u.p.distance_to(d.home)>game.valley.sight+85.):game.pack[d.id]=game.beast(d.id)
		return
	game.bleed(d,dt)
	if d.hp<=0:return
	d.mem-=dt
	d.fury-=dt
	d.cool-=dt
	d.stun-=dt
	d.charge-=dt
	d.cry-=dt
	d.avoid-=dt
	d.reaction-=dt
	if d.lunge>0:
		d.lunge-=dt
		if d.lunge<=0:
			d.charge=0.
			d.cool=.74
			d.side*=-1
	if d.prey and (not game.players.has(d.prey) or game.players[d.prey].hp<=0 or game.players[d.prey].life!=d.life):
		d.mem=0.
		d.hunt.quarry=false
		d.hunt.mode="roam"
		d.goal=d.home
		d.fury=0.
		d.prey=0
		d.charge=0.
		d.lunge=0.
	d.look-=dt
	d.pause9-=dt
	d.fresh-=dt
	if (game.tick+d.id)%6==0:sense(d)
	d.kind.caller.update(game,d)
	if d.hunt.turn_to_sound(d,dt):return
	if d.hunt.mode=="stalk" and (game.tick+d.id)%6==0:
		d.hunt.watch(d,game.players,game.valley,game.tick)
	if game.valley.district and follow_structure(d,dt):return
	var tactical=d.hunt.plan(d,game.valley,dt)
	rush_warning(d,tactical<0 and d.mem>0 and d.cool<=0 and d.stun<=0)
	if d.get("warned",false) and game.elapsed<d.get("warn_until",0.) and d.p.distance_to(d.goal)<5.:
		# Give point-blank encounters a visible windup before the leap.
		d.speed=0.
		d.a=rotate_toward(d.a,atan2(d.p.x-d.goal.x,d.p.z-d.goal.z),dt*7.)
		return
	if d.hunt.stopped:
		d.speed=0.
		return
	# Back into cover without turning away or carrying forward momentum.
	if tactical>0. and d.hunt.mode=="stalk" and d.hunt.duck:
		var start=d.p
		d.waypoint=d.hunt.point
		d.steering=start.direction_to(d.waypoint)
		d.p=raptor_move(d.p,start.move_toward(d.waypoint,tactical*dt*d.mobility))
		d.speed=start.distance_to(d.p)/dt
		d.phase+=dt*d.kind.gait.phase(d.speed)
		d.a=rotate_toward(d.a,atan2(d.p.x-d.goal.x,d.p.z-d.goal.z),dt*5.)
		return
	if tactical<0 and d.mem<=0 and d.look>0 and d.lunge<=0 and d.cool<=0:
		var delta9=d.goal-d.p
		if d.pause9<=0 and delta9.length()>4.:d.waypoint=d.goal
		d.a=rotate_toward(d.a,atan2(-delta9.x,-delta9.z),dt*2.45)
		d.speed=move_toward(d.speed,2.35 if d.pause9<=0 and delta9.length()>4. else 0.,dt*9.)
		d.p=raptor_move(d.p,d.p+Vector3.FORWARD.rotated(UP,d.a)*dt*d.speed)
		d.phase+=dt*d.kind.gait.phase(d.speed)
		return
	if tactical<0 and d.mem<=0:
		var resting=false
		if not d.kind.caller.walking(d,d.kind.territories,dt):
			resting=d.kind.territories.roam(d,dt)
			if not d.has("reply"):roaming_voice(d,dt)
		d.prey=0
		d.steer=0.
		if resting:return
	elif d.has("range_plan"):
		d.range_plan.next=0.
		d.range_plan.pause=0.
	var destination=d.hunt.point if tactical>=0 else d.goal
	var to=destination-d.p
	to.y=0.
	var dist=to.length()
	var dir=to.normalized()
	var forward=Vector3.FORWARD.rotated(UP,d.a)
	var speed=1.38 if tactical<0 else tactical
	var turn=4.9
	if tactical>=0:
		turn=6.1 if d.hunt.mode=="escape" else 3.3
		speed*=smoothstep(-.05,.75,forward.dot(dir))
	elif d.mem>0:
		var wounded=d.fury>0
		var paired=d.partner>=0 and game.pack[d.partner].hp>0 and game.pack[d.partner].prey==d.prey and game.pack[d.partner].mem>0
		# Split the pack. One closes fast while the other makes a wider approach.
		var wide=paired and not wounded and (game.pack[d.partner].fury>0 or d.id%2==1)
		speed=16.7 if wounded else (13.7 if wide else 14.9)
		turn=lerpf(4.7,2.05,smoothstep(4.,16.,d.speed))
		# Keep a single approach side. A partner takes the wider route.
		var arc=(.38 if wide else d.arc)*d.side
		arc*=smoothstep(10.,27.,dist)
		d.steer=move_toward(d.steer,arc,dt*.85)
		if d.charge<=0 and d.cool<=0 and d.stun<=0 and d.reaction<=0 and dist<13. and dist>2 and forward.dot(dir)>.8 and d.fresh>0:
			choose_attack(d)
		if d.fresh>0 and d.lunge<=0:
			# Extrapolate only measured motion. Never read a hunter's input.
			var lead=clampf((dist-1.6)/17.+.064,.0,.61)
			if d.charge>0:lead*=[.22,1.02,.9][d.attack]
			destination+=d.track*lead
			dir=(to+d.track*lead).normalized()
		if d.charge>0:
			turn=5.9
			speed=19.8
			if d.check>0:
				d.check-=dt
				speed=3.2
			elif d.attack==1 and dist>6.:
				speed=12.2
			if dist<d.commit and d.check<=0 and d.lunge<=0 and d.speed>7. and forward.dot(dir)>.976:
				d.lunge=.53/d.mobility
		elif dist>9.:
			dir=dir.rotated(UP,d.steer)
		if d.fresh<=0 and d.fury<=0 and dist<3. and d.lunge<=0:
			d.speed=0.
			d.a=rotate_toward(d.a,atan2(-to.x,-to.z),dt*3.)
			return
		if paired:
			var away=d.p-game.pack[d.partner].p
			if away.length()<5. and dist>6:dir=(dir+away.normalized()*.48*(1.-smoothstep(1.,5.,away.length()))).normalized()
	if d.lunge>0:
		speed=19.8
		dir=forward
		turn=.01
	# Brake on a miss, plant the feet and turn toward the last sighting.
	# A successful strike starts with a short backstep. Never steer tangentially.
	if d.cool>0:
		var before=d.p
		if d.cool>.75:
			d.p=raptor_move(d.p,d.p-forward*dt*3.45)
			d.speed=0.
		else:
			d.speed=move_toward(d.speed,0.,dt*68.)
			d.p=raptor_move(d.p,d.p+forward*dt*d.speed)
		if dist>.08:d.a=rotate_toward(d.a,atan2(-to.x,-to.z),dt*5.3)
		d.phase+=dt*d.kind.gait.phase(before.distance_to(d.p)/dt)
		d.avoid=0.
		return
	if d.reaction>0:
		d.speed=move_toward(d.speed,0.,dt*17.)
		d.a=rotate_toward(d.a,atan2(-to.x,-to.z),dt*3.5)
		d.p=raptor_move(d.p,d.p+forward*dt*d.speed)
		d.phase+=dt*d.kind.gait.phase(d.speed)
		return
	# Limit the turning radius before committing to the final leap. The
	# raptor must be able to face a nearby hunter even if they step past it.
	if tactical<0 and d.mem>0 and d.lunge<=0:
		var facing=forward.dot(dir)
		var proximity=1.-smoothstep(6.,16.,dist)
		turn=maxf(turn,lerpf(3.1,6.3,proximity))
		if facing<.8:
			d.charge=0.
			speed*=smoothstep(.24,.81,facing)
			d.speed=minf(d.speed,speed+dist*.32)
		if dist<6.:
			speed=minf(speed,maxf(1.45,dist*2.3))
		if dist<2.8 and facing<.8:
			d.speed=0.
			speed=0.
		if dist<.62:
			d.p=raptor_move(d.p,d.p-forward*dt*2.3)
	if d.stun>0:
		speed=0.
		turn=7.
	if speed>0. and d.lunge<=0. and dist>.35:
		if d.avoid<=0. or not d.has("route_heading") or dir.dot(d.route_heading)<.94 or d.route_goal.distance_to(destination)>1.5:
			d.route_heading=dir
			var reach=minf(dist,clampf(4.+speed*.4,4.,12.))
			d.route_goal=destination
			var course=Navigation.new().course(game.valley,d,destination,dir,reach,.85)
			d.route_point=d.waypoint
			d.bypass=course if course.dot(dir)<.99999 else Vector3.ZERO
			d.avoid=.09 if speed>5. else .28
		d.waypoint=d.route_point
		if d.bypass!=Vector3.ZERO:
			dir=d.bypass
			turn=maxf(turn,4.9)
			speed*=smoothstep(.05,.85,forward.dot(dir))
	if speed>0.:
		if d.lunge>0.:d.waypoint=d.p+dir*speed*d.lunge
		elif dist<=.35:d.waypoint=destination
		d.steering=dir
	if forward.dot(dir)<-.1 and d.charge<=0:speed*=.2
	d.a=rotate_toward(d.a,atan2(-dir.x,-dir.z),dt*turn)
	d.speed=move_toward(d.speed,speed*d.mobility,dt*(49 if d.stun>0 else 39))
	forward=Vector3.FORWARD.rotated(UP,d.a)
	var next=raptor_move(d.p,d.p+forward*dt*d.speed)
	if d.speed>1 and next.distance_to(d.p)<dt*d.speed*.42:
		d.avoid=0.
	d.phase+=dt*d.kind.gait.phase(minf(d.speed,next.distance_to(d.p)/dt))
	d.p=next
	if tactical<0 and d.mem>0 and d.cool<=0 and d.stun<=0 and d.get("warned",false) and game.elapsed>=d.warn_until:
		for id in game.players:
			var u=game.players[id]
			if u.hp<=0 or game.restrained(u):continue
			if (u.p-d.p).normalized().dot(forward)>.56 and (d.p+forward*.96).distance_to(u.p)<1.13 and game.bite_clear(d.p,u):
				if pounce(d,id):break
