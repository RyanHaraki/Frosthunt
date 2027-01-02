extends "res://scripts/animals/state.gd"
# Only sense() supplies observations. Navigation uses the last observation,
# never the hunter's present transform behind cover.
const UP=Vector3.UP
var glance_at=Vector3.ZERO
var glance_left=0.
var glance_id=0
var sound_at=Vector3.ZERO
var sound_left=0.
var head_lead=0.
var orienting=false
var turn_side=1.
var facing=Vector3.FORWARD
var point=Vector3.ZERO
var timer=0.
var sprint_clue=false
var sound_only=false
var last_direction=Vector3.ZERO
var sector=-1
var listen_until=0.
const LISTEN_RANGE=60.
const APPROACH_RANGE=30.
var replan=0.
var flank=1
var covered=false
var escape=Vector3.ZERO
var flight_start=Vector3.ZERO
var flight_range=0.
var flight_step=Vector3.ZERO
var patience=9.
var watched=false
var exposed=false
var spotted=0.
var freeze=0.
var tree=false
var stopped=false
var peek_time=0.
var rest=0.
var next_breath=2.1
var next_leaves=3.6
var crouch=0.
var lean=0.
func eye(d):
	return d.p+Vector3(-.72*lean,1.94-.57*crouch,-1.37).rotated(UP,d.a)
var duck=false
var retreat_to=Vector3.ZERO
var edge_wait=false

# Sample real nearby foliage as well as the broad jungle density field.
# Patrol and route planning call this only when selecting a new waypoint.
func shelter(land,p):
	var pt=Vector2(p.x,p.z)
	var leaves=0.
	for b in land.cover_near(pt):
		leaves=maxf(leaves,1.-pt.distance_squared_to(b)/25.)
	return land.grove_weight(p.x,p.z)*.55+leaves*.45

# Only evaluate hunter posture on a fresh visual observation. An animal
# behind solid cover can wait without reading the hunter's current aim.
var partial_time=0.
var observed_height=1.67
var relocating=false
var relocation_left=0.
var moved_once=false

func exposure(land,origin,p):
	if not land.clear_line(origin,p):return 0.
	return land.foliage_visibility(origin,p)

func watch(d,players,land,tick):
	var was_watched=watched
	watched=false
	exposed=false
	if not quarry or not players.has(d.prey):return
	var trace=d.traces.get(d.prey)
	if d.fresh<=0. or trace==null or trace.stamp!=tick:
		# Dropping below the leaves can break mutual sight. Stay down
		# briefly before resuming the search at the last observed point.
		if was_watched and duck:freeze=1.6
		partial_time=0.
		return
	var u=players[d.prey]
	observed_height=1.04 if u.low else 1.67
	var origin=d.goal+UP*observed_height
	var head=d.p+d.eye_offset.rotated(UP,d.a) if d.has("eye_offset") else eye(d)
	var forward=Vector3.FORWARD.rotated(UP,d.a)
	var chest=d.p+d.chest_offset.rotated(UP,d.a) if d.has("chest_offset") else d.p+UP*(1.25-.42*crouch)+forward*.65
	var look=Vector3.FORWARD.rotated(Vector3.RIGHT,u.get("pitch",0.)).rotated(UP,u.a)
	var alignment=maxf(look.dot(origin.direction_to(head)),look.dot(origin.direction_to(chest)))
	if alignment<.788:
		partial_time=0.
		freeze=0.
		return
	watched=true
	freeze=.15
	# Being near a plant says nothing about which parts stick out of it.
	var edge=forward.cross(UP)*.34
	var face=exposure(land,origin,head)
	var breast=exposure(land,origin,chest)
	var left=exposure(land,origin,chest-edge)
	var right=exposure(land,origin,chest+edge)
	var direct=alignment>=.966
	exposed=direct and face>=.45 and (breast>=.42 or minf(left,right)>=.48)
	if exposed:
		relocating=false
		return
	if direct and maxf(maxf(face,breast),maxf(left,right))>.22:
		partial_time+=.1
	else:
		partial_time=0.

func relocate(d,land):
	# Prefer a short, screened sidestep. Test a retreat as well when both
	# sides are blocked. Commit to one destination until the move finishes.
	var back=flat(d.p-d.goal)
	var best=-INF
	retreat_to=d.p
	for angle in [1.36,-1.36,.82,-.82,0.]:
		for length_m in [2.6,4.2]:
			var p=land.walk(d.p+back.rotated(UP,angle*flank)*length_m)
			if p.y<20. or absf(p.y-d.p.y)>1.25 or d.p.distance_to(p)<1.8:continue
			if not land.clear_line(d.p+UP,p+UP):continue
			var score=1.-exposure(land,d.goal+UP*observed_height,p+UP*1.25)
			score+=float(land.hidden(p))*.35+absf(angle)*.08
			if score>best:
				best=score
				retreat_to=p
	relocating=best>-INF
	relocation_left=1.45
	moved_once=true
	partial_time=0.

func rush(d):
	mode="rush"
	posture=0
	stopped=false
	rest=0.
	freeze=0.
	d.reaction=0.
	d.avoid=0.
	return -1.

func hold(d,dt):
	stopped=true
	posture=1
	if tree:
		# Keep hips planted. Turn toward the last sighting before leaning.
		var target=atan2(d.p.x-d.goal.x,d.p.z-d.goal.z)
		d.a=rotate_toward(d.a,target,dt*2.35)
		peek_time+=dt
		if abs(angle_difference(d.a,target))<.13 and peek_time>.43 and peek_time<1.74:
			posture=2*flank
		if peek_time>3.15:peek_time=0.
	return 0.
func begin(d,heading,sprint=false):
	sprint_clue=sprint
	sound_only=sprint and d.fresh<=0.
	listen_until=randf_range(.72,1.18) if sprint and d.p.distance_to(d.goal)>=LISTEN_RANGE else 0.
	facing=Vector3.FORWARD.rotated(UP,heading)
	flank=d.side
	freeze=0.
	spotted=0.
	duck=false
	partial_time=0.
	relocating=false
	moved_once=false
	exposed=false
	tree=false
	peek_time=0.
	rest=0.
	watched=false
	mode="stalk" if sprint or d.p.distance_to(d.goal)>9. else "rush"
	timer=0.
	patience=randf_range(7.5,12.)
	replan=0.
	covered=false
	d.reaction=.08 if mode=="rush" else .15


func route(d,land,flee):
	if flee:
		# Turn along the boundary or around a snag before choosing cover.
		var probe=d.p+escape*20.
		if absf(probe.x)>land.extent-2. or absf(probe.z)>land.extent-2. or d.p.distance_squared_to(flight_step)<4.:
			var best_exit=-INF
			var exit_dir=escape
			for angle in [1.25,-1.25,1.75,-1.75,2.35,-2.35,PI]:
				var candidate=escape.rotated(UP,angle*flank)
				var end=d.p+candidate*20.
				if absf(end.x)>land.extent-2. or absf(end.z)>land.extent-2.:continue
				var score=end.distance_to(flight_start)-absf(angle)*3.
				if score>best_exit:
					best_exit=score
					exit_dir=candidate
			escape=exit_dir
		flight_step=d.p
	var direct=escape if flee else flat(d.goal-d.p)
	var ahead=direct.rotated(UP,flank*(.26 if flee else .69))
	var distance=d.p.distance_to(d.goal)
	var step=17. if flee else clampf(distance*.43,5.,14.)
	var choices=[]
	var trunks={}
	for angle in [0.,-.31,.31,-.62,.62]:
		choices.append(land.walk(d.p+ahead.rotated(UP,angle)*step))
	# Look for real cover close to the desired line. Stand on its far side.
	var centre=d.p+ahead*step
	var lo=land.tile(centre-Vector3(12,0,12))
	var hi=land.tile(centre+Vector3(12,0,12))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var q=Vector2i(x,z)
			for t in land.trees(q):
				var base=Vector3(t.x,t.y,t.z)
				if base.distance_squared_to(centre)<144.:
					var behind=land.walk(base+(escape if flee else flat(base-d.goal))*(1.1 if flee else 2.72))
					choices.append(behind)
					trunks[behind]=true
			for c in land.columns(q):
				var base=land.ground(c[0].x,c[0].y)
				if base.distance_squared_to(centre)<144.:
					choices.append(land.walk(base+(escape if flee else flat(base-d.goal))*(c[1]+1.1)))
			for b in land.brush(q):
				if Vector2(centre.x,centre.z).distance_squared_to(b)<100.:
					choices.append(land.walk(Vector3(b.x,0,b.y)))
	var jungle=not flee and land.zone(d.p.x,d.p.z).r>.34
	var best=-INF
	edge_wait=false
	covered=false
	point=choices[0]
	tree=false
	for p in choices:
		var leg=p-d.p
		if leg.length()<2. or leg.length()>24. or abs(leg.y)>leg.length()*.48:continue
		if flat(leg).dot(direct)<.26 or p.y<19.:continue
		if not flee and p.distance_to(d.goal)>distance-1.:continue
		if not land.clear_line(d.p+UP,p+UP):continue
		var screen=not land.clear_line(d.goal+UP*1.54,p+UP*1.35)
		var brush=land.hidden(p)
		var score=-p.distance_to(centre)-abs(leg.y)*.6+float(screen)*14.+float(brush)*12.+float(trunks.has(p))*5.
		var margin=false
		if jungle:
			var cover=shelter(land,p)
			var front=p+flat(d.goal-p)*5.
			margin=brush and shelter(land,front)<.28 and land.clear_line(p+UP*1.94,d.goal+UP*1.54)
			score+=cover*10.+shelter(land,d.p.lerp(p,.5))*7.+(15. if margin else 0.)
		if not flee:score-=facing.dot(flat(p-d.goal))*4.
		if score>best:
			best=score
			point=p
			edge_wait=margin
			covered=screen or brush
			tree=trunks.has(p) and screen
	# When already at the rim, look along it for the next ambush rather
	# than following the shortest route across an exposed clearing.
	if jungle and quarry and distance>10. and land.hidden(d.p) and not covered:
		for side in [flank,-flank]:
			var probe=d.p+direct.rotated(UP,side*1.42)*7.
			for b in land.cover_near(Vector2(probe.x,probe.z)):
				var p=land.walk(Vector3(b.x,0,b.y))
				var leg=p-d.p
				if leg.length()<3. or leg.length()>11. or absf(leg.y)>3.:continue
				if p.distance_to(d.goal)>distance+.35 or not land.clear_line(d.p+UP,p+UP):continue
				point=p
				covered=true
				edge_wait=true
				break
			if covered:break
		if not covered and d.fresh>0. and timer<patience:
			point=d.p
			covered=true
			edge_wait=true
	replan=clampf(d.p.distance_to(point)/3.6+.72,1.55,5.1) if not flee else 1.45

func flee_from(d,land,incoming,shot,wounded):
	# passing_shot runs before wound resolution for the same projectile.
	# A later near miss must not shorten an existing wound escape.
	if not wounded and ((shot!=null and last_volley==shot) or (mode=="escape" and flight_range>0.)):return
	if shot!=null:last_volley=shot
	escape=flat(incoming)
	if escape.is_zero_approx():escape=Vector3.FORWARD.rotated(UP,d.a)
	mode="escape"
	quarry=false
	sound_only=false
	sprint_clue=false
	flight_start=d.p
	flight_step=d.p-escape*10.
	flight_range=land.sight+randf_range(20.,45.) if wounded else 0.
	# Allow for injury and detours. The timeout only guards against traps.
	timer=flight_range*2.5/(16.4*d.mobility) if wounded else randf_range(3.8,5.2)
	rest=0.
	flank=1 if randf()>.5 else -1
	d.goal=d.p-escape*24.
	d.mem=0.
	d.prey=0
	d.look=0.
	d.fury=0.
	d.fresh=0.
	d.track=Vector3.ZERO
	d.traces.clear()
	d.reaction=0.
	d.charge=0.
	d.check=0.
	d.cool=0.
	d.avoid=0.
	route(d,land,true)

# Keep an observation, not a reference to the hunter. Travel and search
# have independent budgets so a distant clue still gets inspected.
var search_left=0.
var sweep_left=0.
var sweep_heading=0.
var sweep_side=1.
# This uses a recorded position, never a live reference to a hunter.
func listen_at(d,where):
	if mode in ["escape","rush"] or d.lunge>0. or d.fury>0. or d.cool>0.:return
	glance_left=0.
	var delta=where-d.p
	var angle=angle_difference(d.a,atan2(-delta.x,-delta.z))
	# Repeated pulses from one step must not restart the pause.
	if sound_left<=0. or (not orienting and sound_at.distance_squared_to(where)>9. and absf(angle)>1.2):
		orienting=absf(angle)>.42
		head_lead=.18 if orienting else 0.
		turn_side=signf(angle)
	sound_at=where
	sound_left=1.22

func listen_angle(d):
	var delta=sound_at-d.p
	var angle=angle_difference(d.a,atan2(-delta.x,-delta.z))
	# Keep both turns on the same side for a noise directly behind.
	return absf(angle)*turn_side if orienting and absf(angle)>3.03 else angle

func turn_to_sound(d,dt):
	if sound_left<=0.:return false
	sound_left=maxf(0.,sound_left-dt)
	if d.fresh>0. or mode in ["escape","rush"] or d.fury>0. or d.lunge>0. or d.stun>0.:
		sound_left=0.
		orienting=false
		return false
	if not orienting:return false
	var angle=listen_angle(d)
	if head_lead>0.:
		head_lead-=dt
	elif absf(angle)>.10:
		d.a+=clampf(angle,-3.6*dt,3.6*dt)
	else:
		orienting=false
		return false
	d.speed=0.
	stopped=true
	return true

func investigate(d,where,listen=true):
	var starting=mode!="search"
	var moved=d.goal.distance_squared_to(where)>4.
	mode="search"
	if not quarry:d.prey=0
	d.look=0.
	d.goal=where
	sound_only=false
	sprint_clue=false
	if starting:
		d.pause9=.78 if listen else 0.
		sweep_side=float(d.side)
	if starting or moved or d.p.distance_to(where)>3. or sweep_left<(5. if quarry else 2.):
		sweep_left=0.
	search_left=clampf(6.+d.p.distance_to(where)/1.8,8.,70.)

func can_inspect(d):
	return d.fresh<=0. and d.fury<=0. and d.lunge<=0. and d.charge<=0. and d.cool<=0. and d.stun<=0.

func search(d,land,dt):
	search_left-=dt
	var offset=d.goal-d.p
	var distance=offset.length()
	var heading=atan2(-offset.x,-offset.z)
	if d.pause9>0.:
		stopped=true
		d.a=rotate_toward(d.a,heading,dt*3.2)
		return 0.
	if sweep_left<=0. and distance>2.25 and search_left>0.:
		point=d.goal
		return minf(5.6 if quarry else 2.35,distance*.95)
	# Inspect the clue once before probing either side. A route timeout
	# far from the clue can trigger the sweep, but never a sniff.
	if sweep_left<=0.:
		if distance<=2.25 and can_inspect(d) and observe.search(d.kind.behavior.game,d,dt):
			stopped=true
			return 0.
		sweep_left=15. if quarry else 6.
		sector=-1
		sweep_heading=heading if distance>.25 else d.a
		# Check one side of the sound, without walking through a barrier.
		var side=Vector3.FORWARD.rotated(UP,sweep_heading+sweep_side*1.32)
		var probe=land.walk(d.goal+side*3.6)
		point=probe if distance<3. and absf(probe.y-d.p.y)<2. and land.clear_line(d.p+UP,probe+UP) else d.p
	sweep_left-=dt
	if sweep_left<=0.:
		mode="roam"
		quarry=false
		d.prey=0
		d.goal=d.home
		return -1.
	if quarry:
		# First check the observed direction of travel, then both sides.
		# All probes are relative to the last clue, even if the hunter moves.
		var stage=clampi(int((15.-sweep_left)/5.),0,2)
		if stage!=sector:
			sector=stage
			var heading_dir=last_direction if not last_direction.is_zero_approx() else Vector3.FORWARD.rotated(UP,sweep_heading)
			var angle=[0.,1.28,-1.28][stage]*sweep_side
			point=d.p
			for radius in [6.,3.]:
				var probe=land.walk(d.goal+heading_dir.rotated(UP,angle)*radius)
				if probe.distance_to(d.p)<14. and absf(probe.y-d.p.y)<3. and land.clear_line(d.p+UP,probe+UP):
					point=probe
					break
		var phase=fmod(15.-sweep_left,5.)
		if phase<3.65 and point.distance_to(d.p)>.95:return 3.8
		stopped=true
		d.a=rotate_toward(d.a,sweep_heading+sweep_side*(1.55 if stage==1 else -1.55),dt*2.4)
		return 0.
	if sweep_left<4.6 and sweep_left>1.8 and point.distance_to(d.p)>.85:
		return 1.6
	stopped=true
	var turn=sweep_side*(1.22 if sweep_left>3. else -1.42)
	d.a=rotate_toward(d.a,sweep_heading+turn,dt*1.85)
	return 0.

# A negative result delegates to normal pursuit, recovery or patrol.
func plan(d,land,dt):
	stopped=false
	posture=0
	freeze=maxf(0.,freeze-dt)
	voice_gap-=dt
	if rest<=0.:replan-=dt
	if mode=="escape":
		timer-=dt
		var remaining=flight_range-Vector2(d.p.x-flight_start.x,d.p.z-flight_start.z).length()
		if timer<=0. or (flight_range>0. and remaining<=0.):
			flight_range=0.
			mode="roam"
			d.goal=d.p
			d.look=1.4
			d.pause9=1.4
			return 0.
		if replan<=0. or d.p.distance_to(point)<2.:route(d,land,true)
		if flight_range>0.:return 16.4 if remaining>15. else 10.8
		return 16.4 if timer>1.2 else 10.8
	# Losing visual contact also leaves a last known point. Never resume
	# a patrol mid-pursuit unless the hunter left or respawned.
	if d.prey!=0 and mode in ["rush","stalk"]:
		# Start investigating on arrival instead of waiting motionless
		# for pursuit memory to expire. Never interrupt a committed attack.
		if can_inspect(d) and d.p.distance_to(d.goal)<(4. if sprint_clue else 3.):d.mem=0.
		if d.mem<=0.:investigate(d,d.goal,false)
	if mode=="search":return search(d,land,dt)
	if mode!="stalk":return -1.
	if d.mem<=0:
		mode="roam"
		sound_only=false
		sprint_clue=false
		return -1.
	timer+=dt
	var range_m=d.p.distance_to(d.goal)
	var seen=d.fresh>0.
	duck=false
	if exposed and seen:
		spotted+=dt
		if spotted>=.065:return rush(d)
		stopped=true
		return 0.
	spotted=0.
	if not watched and freeze<=0. and not relocating:
		partial_time=0.
		moved_once=false
	if watched and partial_time>=.39 and not relocating:
		if moved_once:return rush(d)
		relocate(d,land)
		if not relocating:return rush(d)
	if relocating or watched or freeze>0.:
		duck=true
		posture=1
		replan=0.
		rest=0.
		tree=false
		if relocating:
			relocation_left-=dt
			if d.p.distance_to(retreat_to)>.45 and relocation_left>0.:
				point=retreat_to
				return 4.6
			relocating=false
			partial_time=0.
		return hold(d,dt)
	var behind=facing.dot(flat(d.p-d.goal))<.12
	var distracted=behind or d.track.dot(flat(d.goal-d.p))>2.
	if seen and not watched and freeze<=0. and (not sprint_clue or range_m<APPROACH_RANGE):
		if range_m<8. or (range_m<26. and distracted and timer>2.35 and (not tree or replan<=0.)) or (timer>patience and range_m<32.):
			return rush(d)
	# Distance is measured to the last clue, never to an unseen player.
	if sprint_clue and range_m>=LISTEN_RANGE and (not quarry or timer<listen_until+1.5):
		replan=0.
		tree=false
		rest=0.
		point=d.goal
		if timer<listen_until:
			stopped=true
			d.a=rotate_toward(d.a,atan2(d.p.x-d.goal.x,d.p.z-d.goal.z),dt*2.8)
			return 0.
		return 2.35
	if sound_only and range_m<15. and timer<.65:
		var heading=atan2(d.p.x-d.goal.x,d.p.z-d.goal.z)
		d.a=rotate_toward(d.a,heading,dt*5.6)
		stopped=true
		return 0.
	if sprint_clue and not seen and range_m<4.:
		tree=false
		replan=0.
		return hold(d,dt)
	if replan>0. and d.p.distance_to(point)<(.39 if tree else .72):
		rest=randf_range(3.2,5.) if edge_wait else (randf_range(2.15,3.25) if covered else .15)
		peek_time=0.
		replan=0.
	var losing_ground=quarry and seen and range_m>19. and d.track.dot(flat(d.goal-d.p))>1.
	if rest>0.:
		rest-=dt
		if rest>0. and not losing_ground:return hold(d,dt)
		rest=0.
		if not seen:
			point=land.walk(d.p+flat(d.goal-d.p).rotated(UP,flank*1.34)*3.2)
			replan=.78
		tree=false
	if replan<=0.:route(d,land,false)
	if edge_wait and point==d.p:return hold(d,dt)
	if losing_ground:
		return 6.9
	if sprint_clue and range_m>=APPROACH_RANGE:return 2.45 if covered else 3.15
	return 3.6 if covered or not behind else 5.3
