extends RefCounted

# Only the host runs perception and movement. Slots are contiguous per species.
const Limbs=preload("res://scripts/paras/limbs.gd")
const GROUP_SIZE=4
const UP=Vector3.UP
const CONTACT=0
const ALARM=1
const DISTRESS=2
const CALLS=[
	[preload("res://audio/paras/contact0.wav"),preload("res://audio/paras/contact1.wav"),preload("res://audio/paras/contact2.wav"),preload("res://audio/paras/contact3.wav")],
	[preload("res://audio/paras/alarm0.wav"),preload("res://audio/paras/alarm1.wav"),preload("res://audio/paras/alarm2.wav")],
	[preload("res://audio/paras/distress0.wav"),preload("res://audio/paras/distress1.wav"),preload("res://audio/paras/distress2.wav")]]
const LURES=[preload("res://audio/paras/lure0.wav"),preload("res://audio/paras/lure1.wav"),preload("res://audio/paras/lure2.wav")]
const GRAZE=1
const ALERT=2
const CALL=3
const FLEE=4
const FLIGHT_TIME=10.

# Each herd uses every recording before a repeat. Keep cosmetic choices
# on the host cue stream so other hunters hear the same individual.
var voices={}
func next_take(rng,group,kind):
	var key=Vector2i(group,kind)
	if not voices.has(key):voices[key]={bag=[],last=-1}
	var state=voices[key]
	if state.bag.is_empty():
		state.bag=range(CALLS[kind].size())
		for i in range(state.bag.size()-1,0,-1):
			var j=rng.randi_range(0,i)
			var item=state.bag[i]
			state.bag[i]=state.bag[j]
			state.bag[j]=item
		if state.bag.back()==state.last:state.bag.reverse()
	state.last=state.bag.pop_back()
	return state.last

func play_call(game,at,kind,take,pitch):
	if kind<0 or kind>=CALLS.size() or take<0 or take>=CALLS[kind].size():return
	var reach=145. if kind==CONTACT else 225.
	game.sample_sound(CALLS[kind][take],at+UP*2.7,false,-10. if kind==CONTACT else -6.,pitch,reach,true,true)

func pasture(land,p):
	return p.y>20.42 and p.y<124. and land.gradient(p).length_squared()<.085 and land.walk(p,false,.86).distance_squared_to(p)<.001

func roll_dens(land,count):
	var result=PackedVector2Array()
	var edge=land.extent*.85
	# Prefer broad, open banks. Keep each animal's own anchor so the survey,
	# respawn and multiplayer use the same locations, even in a mixed hunt.
	while result.size()<count:
		var site=Vector2(randf_range(-edge,edge),randf_range(-edge,edge))
		var closest=INF
		for other in result:closest=minf(closest,other.distance_squared_to(site))
		if closest<340.*340.:continue
		var p=land.ground(site.x,site.y)
		if p.y>46. or not pasture(land,p) or land.grove_weight(p.x,p.z)>.2:continue
		var group=PackedVector2Array([site])
		var angle=randf()*TAU
		for i in 16:
			var offset=Vector2.from_angle(angle+2.4*i)*randf_range(9.,18.)
			var at=site+offset
			var q=land.ground(at.x,at.y)
			if not pasture(land,q) or absf(q.y-p.y)>3. or land.grove_weight(q.x,q.z)>.3:continue
			var gap=INF
			for member in group:gap=minf(gap,member.distance_squared_to(at))
			if gap<8.*8.:continue
			group.append(at)
			if group.size()==GROUP_SIZE:break
		if group.size()==GROUP_SIZE:result.append_array(group.slice(0,count-result.size()))
	return result

# Choose a second grazing site along the gentlest dry approach. All four
# animals use the same route, offset by their original position in the herd.
func route(land,center):
	var destination=center
	var best=-INF
	for i in 12:
		var dir=Vector3.FORWARD.rotated(UP,i*TAU/12.)
		for step in range(1,10):
			var at=land.floor_at(center+dir*step*9.)
			if at.y<20.2 or land.gradient(at).length_squared()>.28:break
			var score=step-absf(center.y-at.y)*.25+land.moisture(at.x,at.z)*6.-land.grove_weight(at.x,at.z)*5.
			if score>best and pasture(land,at):
				best=score
				destination=at
	return destination-center

func setup(d,first_id,land,dens):
	var index=d.id-first_id
	var anchor=dens[d.id]
	var group=d.id-index%GROUP_SIZE
	var at=dens[group]
	var center=land.ground(at.x,at.y)
	d.p=land.ground(anchor.x,anchor.y)
	d.home=d.p
	d.goal=d.p
	d.waypoint=d.p
	d.eye_offset=Vector3(0.,2.75,-2.85)
	d.phase=randf()*TAU
	d.herd={group=group,offset=(group-first_id)*7.,route=route(land,center),watch=0.,focus=d.p,flight=0.,delay=0.,
		voice=0.,next_call=randf_range(4.,15.),confidence=0.,plan=0.,dir=Vector3.ZERO,
		trip=Vector3.ZERO,blocked=0.,detour=0.,side=d.side,call_lock=0.}

# Natural contact calls are independent of danger and player caller cues.
# Remember a sound position, never a moving target or visual evidence.
func quiet_group(game,d):
	for mate in game.pack:
		if not mate.has("herd") or mate.herd.group!=d.herd.group:continue
		mate.herd.erase("social")
		mate.herd.next_call=maxf(mate.herd.next_call,randf_range(8.,18.))

func exchange(game,d):
	var group=[]
	var listeners=[]
	for mate in game.pack:
		if mate.hp<=0. or not mate.has("herd") or mate.herd.group!=d.herd.group:continue
		if mate.p.distance_squared_to(d.p)>85.*85.:continue
		var state=mate.herd
		if state.flight>0. or state.watch>0. or state.voice>0. or state.has("reply") or mate.stun>0.:
			d.herd.next_call=randf_range(5.,11.)
			return
		group.append(mate)
		if mate.id!=d.id:listeners.append(mate)
	# Schedule the whole exchange here. No reply can start another chorus.
	var interval=randf_range(12.,20.)
	for mate in group:
		mate.herd.next_call=interval+randf_range(0.,8.)+(6. if mate.id==d.id else 0.)
	call_out(game,d,CONTACT)
	if listeners.is_empty():return
	listeners.shuffle()
	var reply_at=game.elapsed+randf_range(2.2,3.1)
	for i in listeners.size():
		var mate=listeners[i]
		var start=game.elapsed+randf_range(.14,.64)+mate.p.distance_to(d.p)/343.
		var answer=INF
		if i==0:answer=reply_at
		elif i==1 and randf()<.27:answer=reply_at+randf_range(2.2,3.1)
		elif randf()<.5:continue
		var stop=answer+1.5 if is_finite(answer) else start+randf_range(1.2,2.3)
		mate.herd.social={start=start,stop=stop,source=d.p,answer=answer}
	d.herd.social={start=game.elapsed,stop=reply_at+1.65,source=listeners[0].p,answer=INF}

func hear_caller(game,d,source):
	if d.hp<=0. or d.herd.flight>0. or d.p.distance_to(source)>d.kind.caller_range:return
	notice(game,d,source)
	# The first living listener answers for the herd. Repeated calls within
	# a short window hold its attention without producing a chorus.
	if game.elapsed<d.herd.get("answered",0.):return
	quiet_group(game,d)
	for mate in game.pack:
		if not mate.has("herd") or mate.herd.group!=d.herd.group:continue
		mate.herd.answered=game.elapsed+14.
	d.herd.reply=game.elapsed+randf_range(1.8,2.7)

func call_out(game,d,kind):
	var take=next_take(game.cue_rng,d.herd.group,kind)
	var pitch=.94+.04*(d.id%GROUP_SIZE)+game.cue_rng.randf_range(-.015,.015)
	d.herd.voice=CALLS[kind][take].get_length()/pitch-.12
	d.activity=CALL
	game.hunt_event(game.animal_call,d.id,d.p,kind,0,take,pitch)
	if kind==CONTACT:return
	# Only idle predators investigate. They get the position of the call,
	# never the shooter's location or the moving herd's current position.
	for r in game.pack:
		if r.hp>0. and r.kind.predator and d.p.distance_squared_to(r.p)<=155.*155.:
			r.kind.hear_alarm(r,d.p)

func alarm(game,d,origin):
	var h=d.herd
	var fresh=h.call_lock<=0.
	var away=d.hunt.flat(d.p-origin)
	if away.is_zero_approx():away=Vector3.FORWARD.rotated(UP,d.a)
	var sender=d if d.hp>0. else null
	for member in game.pack:
		if member.hp<=0. or not member.has("herd") or member.herd.group!=h.group:continue
		var gap=member.p.distance_to(d.p)
		if gap>155.:continue
		if not sender:sender=member
		var state=member.herd
		if state.flight>FLIGHT_TIME-.8:continue
		state.call_lock=7.
		state.delay=gap/343.+(.22 if member.id!=d.id else .1) if state.flight<=0. else 0.
		state.erase("reply")
		state.erase("social")
		state.next_call=maxf(state.next_call,randf_range(16.,26.))
		state.flight=FLIGHT_TIME
		state.trip=d.p+away*123.+(member.home-d.home)
		state.plan=0.
		state.watch=0.
		state.confidence=0.
		state.voice=0.
		member.hunt.mode="escape"
	if sender and fresh:
		h.call_lock=7.
		call_out(game,sender,DISTRESS if sender.hp<100. else ALARM)
	elif d.hp>0. and d.hp<100. and h.voice<=0. and not h.has("distress"):
		# The muzzle report can arrive before the impact. Let its alarm
		# finish before a wounded animal answers from its new position.
		h.distress=game.elapsed+2.1

func notice(game,d,where):
	var h=d.herd
	if h.watch<=0.:
		quiet_group(game,d)
		# A neighbour can see the lookout raise its head, but this does not
		# supply its missing visual evidence or trigger a second warning.
		for other in game.pack:
			if other.hp<=0. or not other.has("herd") or other.herd.group!=h.group:continue
			if other.herd.watch>0. or other.herd.flight>0. or other.p.distance_to(d.p)>26.:continue
			other.herd.watch=1.8
			other.herd.focus=where
	h.watch=3.2
	h.focus=where

func sense(game,d):
	var h=d.herd
	var strongest=0.
	var threat=d.p
	for u in game.players.values():
		if u.hp<=0. or u.p.distance_squared_to(d.p)>game.valley.sight*game.valley.sight:continue
		var at=u.p+UP*u.get("lift",0.)
		var sample=game.senses_at(d,at,u.low,u.noise,h.watch>0.,false)
		if sample==null:continue
		var dist=d.p.distance_to(at)
		var impact=u.get("crunch")
		var step=impact!=null and impact.life==u.life and game.elapsed<impact.until and d.p.distance_to(impact.origin)<=impact.reach
		var evidence=0.
		if sample[0]:
			evidence=.1*sample[5]/game.recognition_time(dist,sample[4],sample[3],u.low,u.noise)
			if dist<6. and sample[5]>=.999:evidence=1.
		if sample[1] or step:
			evidence=maxf(evidence,.35 if sample[2] else (.12 if u.noise>25. else .045))
		if evidence>strongest:
			strongest=evidence
			threat=impact.origin if step and not sample[0] else at
		for pulse in [u.get("scan_noise"),u.get("charge_noise"),u.get("voice_noise"),u.get("radio_noise"),u.get("switch_noise")]:
			if pulse==null or pulse.life!=u.life or game.elapsed>=pulse.until or pulse.listeners.has(d.id):continue
			if d.p.distance_to(pulse.origin)>pulse.get("radius",game.SCAN_HEARING):continue
			pulse.listeners[d.id]=true
			notice(game,d,pulse.origin)
	for r in game.pack:
		if r.hp<=0. or not r.kind.predator or r.p.distance_squared_to(d.p)>pow(44.*d.kind.vision_scale,2):continue
		var head=game.sight_eye(d)
		var chest=r.p+UP*1.25
		if not game.valley.clear_line(head,chest) or game.valley.foliage_visibility(head,chest)<.35:continue
		alarm(game,d,r.p)
		return
	h.confidence=maxf(0.,h.confidence+(strongest if strongest>0. else -.065))
	if h.confidence>=1.:alarm(game,d,threat)
	elif strongest>0. and h.confidence>=.15:notice(game,d,threat)

func plan(game,d,running):
	var h=d.herd
	var toward=d.hunt.flat(d.goal-d.p)
	var repel=Vector3.ZERO
	for other in game.pack:
		if other.id==d.id or other.hp<=0. or not other.has("herd"):continue
		var diff=d.p-other.p
		if diff.length_squared()<64.:repel+=d.hunt.flat(diff)*(1.-smoothstep(2.,8.,diff.length()))
	var dir=(toward+repel*1.65).normalized()
	if h.detour>0.:dir=dir.rotated(UP,h.side*1.35)
	for angle in [0.,.62,-.62,1.18,-1.18,1.65,-1.65,2.32,-2.32]:
		var candidate=dir.rotated(UP,angle*h.side)
		var point=d.p+candidate*(4.5 if running else 2.8)
		var ground=game.valley.floor_at(point)
		if ground.y<19.7 or game.valley.gradient(ground).length_squared()>.42:continue
		if not game.valley.clear_line(d.p+UP,ground+UP):continue
		return candidate
	return dir

func advance(game,d,dt,speed):
	var h=d.herd
	h.plan-=dt
	h.detour-=dt
	if h.plan<=0.:
		h.dir=plan(game,d,h.flight>0.)
		h.plan=.18 if h.flight>0. else .58
	d.steering=h.dir
	d.waypoint=d.goal
	d.a=rotate_toward(d.a,atan2(-h.dir.x,-h.dir.z),dt*(2.35 if h.flight>0. else 1.15))
	var forward=Vector3.FORWARD.rotated(UP,d.a)
	var target=speed*d.mobility*smoothstep(.03,.75,h.dir.dot(forward))
	d.speed=move_toward(d.speed,target,dt*7.5)
	if d.speed<.01:return
	var before=d.p
	var next=game.valley.walk(before+forward*dt*d.speed,false,.83)
	var moved=Vector2(next.x-before.x,next.z-before.z).length()
	if next.y<19.55 or game.valley.gradient(next).length_squared()>.52 or moved>dt*d.speed+.03 or moved<.35*dt*d.speed:
		h.blocked+=dt
		if h.blocked>.12:
			h.plan=0.
			if h.detour<=0.:h.side*=-1
			h.detour=1.4
			d.speed=0.
			h.blocked=0.
		return
	h.blocked=0.
	d.p=next
	d.phase+=TAU*moved/Limbs.stride(d.speed)
	if d.speed>6. and h.flight>0.:
		for u in game.players.values():
			var diff=u.p-before
			if u.hp<=0. or absf(diff.y+u.get("lift",0.))>1.2 or forward.dot(diff)<=0.:continue
			if Vector2(diff.x,diff.z).length_squared()>1.5*1.5:continue
			if game.bite_clear(d.p,u):game.down_hunter(u,forward*d.speed,"Trampled by Parasaurolophus")

func think(game,d,dt):
	if d.hp<=0.:
		d.dead-=dt
		if d.dead<=0. and game.players.values().all(func(u):return u.p.distance_to(d.home)>game.valley.sight+10.):
			game.pack[d.id]=game.beast(d.id)
		return
	game.bleed(d,dt)
	if d.hp<=0.:return
	var h=d.herd
	h.watch-=dt
	h.voice-=dt
	h.flight-=dt
	h.delay-=dt
	h.next_call-=dt
	h.call_lock-=dt
	d.stun-=dt
	d.steering=Vector3.ZERO
	d.waypoint=d.p
	d.activity=0
	if h.flight<=0.:
		d.hunt.mode="roam"
		if (game.tick+d.id)%6==0:sense(game,d)
	var looking=h.watch>0. and h.flight<=0.
	if h.next_call<=0. and h.flight<=0. and not looking and d.stun<=0.:exchange(game,d)
	var social=h.get("social")
	if social and (game.elapsed>=social.stop or looking or h.flight>0. or d.stun>0.):
		h.erase("social")
		social=null
	var listening=social!=null and game.elapsed>=social.start
	var glance=.2*sin(game.elapsed*1.3+d.id)
	if looking or listening:
		var source=h.focus if looking else social.source
		glance=angle_difference(d.a,atan2(d.p.x-source.x,d.p.z-source.z))
	if listening and game.elapsed>=social.answer:
		social.answer=INF
		call_out(game,d,CONTACT)
	d.hunt.head_yaw=move_toward(d.hunt.head_yaw,clampf(glance,-.75,.75),dt*2.7)
	if d.stun>0. or h.delay>0. or looking:
		d.speed=0.
		d.activity=ALERT
		if looking:d.a=rotate_toward(d.a,d.a+glance,dt*.87)
	elif h.flight>0.:
		d.activity=FLEE
		d.goal=h.trip
		advance(game,d,dt,11.2)
	else:
		var time=game.elapsed+h.offset
		var turn=int(time/75.)%2
		d.goal=d.home+h.route*turn
		d.goal=game.valley.floor_at(d.goal)
		var gap=d.p.distance_to(d.goal)
		if gap>2.7:
			advance(game,d,dt,3.8 if gap>96. else 1.64)
		else:
			d.speed=0.
			# One sentry at a time keeps its head up while others feed.
			d.activity=ALERT if int(time/6.)%GROUP_SIZE==d.id-h.group else GRAZE
			if listening:
				d.activity=ALERT
				d.a=rotate_toward(d.a,d.a+glance,dt*.54)
	if game.elapsed>=h.get("distress",INF):
		h.erase("distress")
		call_out(game,d,DISTRESS)
	if game.elapsed>=h.get("reply",INF):
		h.erase("reply")
		call_out(game,d,CONTACT)
		h.next_call=randf_range(12.,24.)
	if h.voice>0.:d.activity=CALL
