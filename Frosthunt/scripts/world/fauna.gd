extends Node3D
# The server owns paths and decisions. Clients pose the same rigs locally.
enum {SKIMMER, FROG, FISH, RUNNER, GLIDER, LIZARD, SHOREBIRD}
enum {ROAM, FEED, DRINK, FLEE, SEEK_WATER}
const STEP=34
const UP=Vector3.UP
const SPEED=[1.42,.54,.68,.88,3.8,.56,.81]
const ESCAPE=[4.8,2.15,2.9,5.6,7.4,4.1,7.9]
const MODELS=[preload("res://models/fauna/Skimmer.glb"),preload("res://models/fauna/Frog.glb"),
	preload("res://models/fauna/Fish.glb"),preload("res://models/fauna/Runner.glb"),
	preload("res://models/fauna/Glider.glb"),
	preload("res://models/fauna/Lizard.glb"),preload("res://models/fauna/Shorebird.glb")]
const STRIDE=8
var animals={}
var lost={}
const MAX_REMAINS=16
var remains={}
var next_slot=0
signal resting(id,at,pose)
signal wading(feet,fast)
var sleeping={}
var land

func setup(world):
	land=world

# Keep each glider at its own cruising height across streaming boundaries.
func cruise_height(id):
	return 16.+(hash(id)%601)*.01

func spawn(id,k,p):
	var m=MODELS[k].instantiate()
	add_child(m)
	m.position=p
	var rig=m.find_children("*","Skeleton3D")[0]
	var bones={}
	for i in rig.get_bone_count():bones[String(rig.get_bone_name(i))]=i
	var sound=AudioStreamPlayer3D.new()
	sound.max_distance=[8.,24.,11.,25.,40.,9.,32.][k]
	sound.unit_size=3.
	m.add_child(sound)
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(id)
	var dir=Vector3.FORWARD.rotated(UP,rng.randf()*TAU)
	animals[id]={node=m,k=k,rig=rig,bones=bones,sound=sound,rng=rng,dir=dir,
		velocity=Vector3.ZERO,target=p,yaw=0.,startle=0.,state=ROAM,timer=0.,phase=rng.randf()*TAU,
		meal=rng.randf_range(4.,13.),thirst=rng.randf_range(2.,9.),call=rng.randf_range(.4,3.),
		bend=0.,water=p,pace=1.,cruise=cruise_height(id) if k==GLIDER else 1.04}

func island_kind(p,id):
	var pt=Vector2(p.x,p.z)
	if p.y<18.8 or p.y>165.:return -1
	if pt.distance_to(Vector2(740,557))<165.:
		if p.y<19.7:return FISH
		if p.y<22.:return FROG if id%2 else SKIMMER
		return GLIDER if id%4==0 else RUNNER
	if p.y<19.98:return -1
	if p.y<28. and pt.length()>970.:return GLIDER if id%4==0 else SHOREBIRD
	if id%5==0:return GLIDER
	if land.zone(p.x,p.z).r>.32 and id%2:return RUNNER
	return LIZARD if id%3 else -1

func refresh(players):
	var keep={}
	for u in players.values():
		var cell=Vector2i(floori(u.p.x/STEP),floori(u.p.z/STEP))
		for x in range(cell.x-2,cell.x+3):
			for z in range(cell.y-2,cell.y+3):
				var id=(x+64)*128+z+64 if land.reserve==land.ASHLANDS else (x+32)*64+z+32
				if lost.has(id) or hash(id)%5==0:continue
				if animals.has(id) or sleeping.has(id):continue
				var p=land.ground(x*STEP+5+hash(id*23)%24,z*STEP+5+hash(id*17)%24)
				if maxf(absf(p.x),absf(p.z))>land.extent-1.:continue
				var k=RUNNER if id%3 else GLIDER
				if p.y<19.7:k=FISH if id%2 else SKIMMER
				elif p.y<23.:k=FROG if id%2 else SKIMMER
				if land.reserve==land.FRONTIER:
					if id%5!=0 or p.y>104.:continue
					k=SHOREBIRD
				if land.reserve==land.ASHLANDS:
					k=island_kind(p,id)
					if k<0:continue
				if k in [RUNNER,FROG,LIZARD,SHOREBIRD]:
					var safe=land.walk(p)
					if safe.distance_squared_to(p)>.01:continue
				if k==GLIDER:p.y+=cruise_height(id)
				elif k==SKIMMER:p.y=maxf(p.y,20.)+1.04
				elif k==FISH:p.y=19.81
				elif k==RUNNER:p.y+=.42
				elif k==LIZARD:p.y+=.09
				elif k==SHOREBIRD:p.y+=.32
				else:p.y=maxf(19.94,p.y)+.098
				spawn(id,k,p)
	# Stream by current position, not the cell where the animal was born.
	for id in sleeping.keys():
		var record=sleeping[id]
		if near_player(record[1],players,76.):
			spawn(id,record[0],record[1])
			sleeping.erase(id)
	for id in animals:
		var a=animals[id]
		if near_player(a.node.position,players,95.):keep[id]=true
		else:sleeping[id]=[a.k,a.node.position]
	prune(keep)

func near_player(p,players,r):
	for u in players.values():
		if p.distance_squared_to(u.p)<r*r:return true
	return false

func prune(keep):
	for id in animals.keys():
		if not keep.has(id):
			animals[id].node.queue_free()
			animals.erase(id)

func flee(a,point):
	if a.startle>.4:return
	var away=a.node.position-point
	away.y=0
	if away.length_squared()>.0001:a.dir=away.normalized()
	a.startle=a.rng.randf_range(2.1,3.4)
	a.state=FLEE
	a.timer=0.
	a.call=0.

func scare(p,r):
	for a in animals.values():
		var offset=a.node.position-p
		offset.y=0.
		if offset.length_squared()<r*r:flee(a,p)

func passing_shot(p,end):
	for a in animals.values():
		var closest=Geometry3D.get_closest_point_to_segment(a.node.position,p,end)
		if closest.distance_squared_to(a.node.position)<36.:flee(a,closest)

func choose(a):
	a.dir=a.dir.rotated(UP,a.rng.randf_range(-1.45,1.45))
	a.timer=a.rng.randf_range(2.,5.)
	a.state=ROAM
	a.pace=a.rng.randf_range(.72,1.2)

# Find a shallow shore. Approach on foot, stopping with the muzzle over water.
func seek(a):
	var p=a.node.position
	a.thirst=a.rng.randf_range(8.,15.)
	for j in 12:
		var d=a.dir.rotated(UP,j*TAU/12.)
		for i in range(1,17):
			var q=p+d*i
			if land.h(q.x,q.z)>20.:continue
			var shore=q-d
			for step in 6:
				var mid=(shore+q)*.5
				if land.h(mid.x,mid.z)>20.:shore=mid
				else:q=mid
			if land.h(shore.x-d.x*.32,shore.z-d.z*.32)>20.14:break
			a.water=q
			a.state=SEEK_WATER
			a.timer=24.
			a.dir=d
			return

func decide(a,dt):
	a.timer-=dt
	a.meal-=dt
	a.thirst-=dt
	if a.startle>0.:
		a.startle=maxf(0.,a.startle-dt)
		if a.startle==0.:choose(a)
		return
	if a.timer<=0.:choose(a)
	if a.state==ROAM:
		if a.k==RUNNER and a.thirst<=0.:seek(a)
		if a.state==ROAM and a.meal<=0. and a.k in [RUNNER,FROG,FISH,LIZARD,SHOREBIRD]:
			if a.k==RUNNER:
				var p=a.node.position
				var cover=land.cover_near(Vector2(p.x,p.z))
				var nearest=5.
				var food=Vector3.ZERO
				for patch in cover:
					if land.fern_sites.has(patch):continue
					var delta=Vector3(patch.x-p.x,0,patch.y-p.z)
					if delta.length()<nearest:
						nearest=delta.length()
						food=delta
				if nearest>1.1:
					if nearest<5.:
						a.dir=food.normalized()
						a.timer=nearest/SPEED[RUNNER]/a.pace
						a.meal=maxf(.15,a.timer-.6)
					else:a.meal=2.
					return
				if nearest>.01:a.dir=food.normalized()
			a.state=FEED
			a.timer=a.rng.randf_range(2.4,4.5)
			a.meal=a.rng.randf_range(4.,9.) if a.k in [LIZARD,SHOREBIRD] else a.rng.randf_range(13.,28.)
			a.call=0.
	if a.state==SEEK_WATER:
		var delta=a.water-a.node.position
		delta.y=0
		if delta.length()<.34:
			a.state=DRINK
			a.timer=3.1
			a.call=0.
			a.thirst=a.rng.randf_range(28.,48.)
		else:a.dir=delta.normalized()

func step_ok(a,p,q):
	if maxf(absf(q.x),absf(q.z))>land.extent-2.:return false
	var h=land.h(q.x,q.z)
	if a.k==FISH:return h<19.72
	if a.k==RUNNER and h<19.90:return false
	if a.k==FROG and h<19.65 and h<=land.h(p.x,p.z):return false
	if a.k==SHOREBIRD and a.state==FLEE:return h>19.97 and not land.district.blocked(p,q)
	if a.k in [LIZARD,SHOREBIRD] and h<19.98:return false
	if a.k in [FROG,RUNNER,LIZARD,SHOREBIRD]:
		if absf(h-land.h(p.x,p.z))>p.distance_to(q)*1.1+.002:return false
		var floor_p=land.walk(Vector3(q.x,h,q.z))
		return Vector2(floor_p.x-q.x,floor_p.z-q.z).length_squared()<.0001 and absf(floor_p.y-h)<.15
	return not land.district.blocked(p,q)

func move_animal(a,dt):
	var k=a.k
	var m=a.node
	var p=m.position
	var speed=ESCAPE[k] if a.state==FLEE else SPEED[k]*a.pace
	if a.state in [FEED,DRINK]:speed=0.
	if k==FROG:speed*=maxf(0.,sin(a.phase))*PI
	var q=p
	if speed>0.:
		for angle in [0.,.64,-.64,1.23,-1.23,2.1,-2.1,PI]:
			var direction=a.dir.rotated(UP,angle)
			var next=p+direction*speed*dt
			if not step_ok(a,p,next):continue
			q=next
			if angle!=0. and a.state==SEEK_WATER:choose(a)
			a.dir=direction
			break
		if q==p and a.state!=FLEE:choose(a)
	var h=land.h(q.x,q.z)
	match k:
		LIZARD:q.y=h+.09
		SHOREBIRD:
			var lift=2.6*smoothstep(0.,.92,a.startle)
			q.y=maxf(h+.32,move_toward(p.y,h+.32+lift,dt*4.8))
		RUNNER:q.y=h+.42
		FROG:q.y=maxf(19.94,h)+.098+.16*maxf(0.,sin(a.phase)) if speed>0 else maxf(19.94,h)+.098
		FISH:q.y=19.81+.055*sin(a.phase*.3)
		SKIMMER,GLIDER:
			var surface=maxf(h,20.)
			var minimum=h+.4
			if k==GLIDER:
				# Start climbing before a ridge, then coast down over the far side.
				var ahead=q+a.dir*8.
				minimum=surface+10.
				surface=maxf(surface,land.h(ahead.x,ahead.z)-3.)
			var climb=(6. if k==GLIDER else .52) if a.state==FLEE else 0.
			var goal=surface+a.cruise+climb+.22*sin(a.phase*.23)
			q.y=maxf(minimum,move_toward(p.y,goal,dt*4.))
	a.velocity=(q-p)/maxf(dt,.0001)
	m.position=q
	m.rotation.y=lerp_angle(m.rotation.y,atan2(-a.dir.x,-a.dir.z),minf(1.,dt*(16. if a.state==FLEE else 6.)))

func advance(dt,_t,players):
	for u in players.values():scare(u.p,3.)
	for a in animals.values():
		decide(a,dt)
		move_animal(a,dt)
		animate(a,dt)

func pose(a,bone,x=0.,y=0.,z=0.):
	a.rig.set_bone_pose_rotation(a.bones[bone],Quaternion.from_euler(Vector3(x,y,z)))

func animate(a,dt):
	var fast=a.state==FLEE
	var feeding=a.state in [FEED,DRINK]
	var rate=[55.,7.,5.,7.5,5.6,13.,9.][a.k]
	var previous=a.phase
	a.phase+=dt*rate*(2.05 if fast else (.52 if feeding else a.pace))
	var t=a.phase
	a.bend=move_toward(a.bend,1. if feeding else 0.,dt*3.)
	var f=a.bend
	match a.k:
		LIZARD:
			var gait=(1.-f)*sin(t)
			pose(a,"Body",0.,.11*gait)
			pose(a,"Head",.18*f,-.12*gait+.14*sin(t*.17))
			pose(a,"Tail",0.,-.27*gait)
			pose(a,"Tip",0.,-.39*sin(t-.9)*(1.-.88*f))
			for side in [-1,1]:
				pose(a,"Leg"+str(side),0.,.56*gait,-.12*maxf(0.,side*gait)*side)
				pose(a,"Arm"+str(side),0.,-.54*gait,.12*maxf(0.,-side*gait)*side)
		SHOREBIRD:
			var wing=move_toward(a.get("spread",0.),1. if fast else 0.,dt*5.)
			a.spread=wing
			pose(a,"Body",-.53*f+.05*sin(t*2.))
			pose(a,"Head",-.83*f*(.77+.23*sin(t*2.)),.16*sin(t*.33))
			for side in [-1,1]:
				pose(a,"Leg"+str(side),.44*side*sin(t)*(1.-f)*(1.-wing)-1.13*wing)
				pose(a,"Wing"+str(side),wing*.83*sin(t),side*wing*1.52)
		RUNNER:
			if not feeding and a.node.position.y<20.42 and a.velocity.length_squared()>.01 and signf(cos(previous))!=signf(cos(t)):
				wading.emit(a.node.position-UP*.42,fast)
			var reach=(.78 if fast else .36)*(1.-f)
			var dip=f*(1.72+.105*sin(t))
			pose(a,"Body",-.37*f)
			pose(a,"Neck",-dip,.12*sin(.44*t))
			pose(a,"Head",dip*.61+.08*sin(2.*t))
			pose(a,"Tail",-.1*f,.17*sin(t))
			pose(a,"Tip",.05*sin(t),.18*sin(t-.75))
			for side in [-1,1]:
				var swing=reach*sin(t)*side
				var fold=reach*maxf(0.,cos(t)*side)
				pose(a,"Hip"+str(side),swing+.32*fold+.37*f)
				pose(a,"Knee"+str(side),-fold)
				pose(a,"Foot"+str(side),.72*fold-swing*.38)
		FROG:
			pose(a,"Head",.14*sin(t)-.38*f)
			for side in [-1,1]:pose(a,"Leg"+str(side),.92*maxf(0.,sin(t))*(1.-f))
		FISH:
			pose(a,"Body",-.24*f,.13*sin(t))
			pose(a,"Tail",0.,.34*sin(t-.7))
			pose(a,"Tip",0.,.52*sin(t-1.3))
		GLIDER,SKIMMER:
			var flap=.62*sin(t)
			if a.k==GLIDER:
				if not fast:flap*=smoothstep(-.55,.35,sin(t*.18))
				pose(a,"Head",-.18,.24*sin(.34*t))
			for side in [-1,1]:pose(a,"Wing"+str(side),0.,0.,side*(.12+flap))
	cue(a,dt)

func snapshot(p):
	var data=PackedFloat32Array()
	for id in animals:
		var a=animals[id]
		var v=a.node.position
		if p.distance_squared_to(v)<90.*90.:
			data.append_array(PackedFloat32Array([id,a.k,v.x,v.y,v.z,a.node.rotation.y,a.state,a.pace]))
	return data

func receive(data):
	if data.size()%STRIDE:return
	var keep={}
	for i in range(0,data.size(),STRIDE):
		var id=int(data[i])
		if lost.has(id):continue
		keep[id]=true
		var p=Vector3(data[i+2],data[i+3],data[i+4])
		if not animals.has(id):spawn(id,int(data[i+1]),p)
		var a=animals[id]
		a.target=p
		a.yaw=data[i+5]
		if a.state!=int(data[i+6]):a.call=0.
		a.state=int(data[i+6])
		a.pace=data[i+7]
	prune(keep)

func interpolate(dt):
	for a in animals.values():
		var before=a.node.position
		a.node.position=a.node.position.lerp(a.target,minf(1.,dt*14.))
		a.velocity=(a.node.position-before)/maxf(dt,.0001)
		a.node.rotation.y=lerp_angle(a.node.rotation.y,a.yaw,minf(1.,dt*14.))
		animate(a,dt)

func trace(p,dir,limit):
	var result=null
	for id in animals:
		var a=animals[id]
		var v=a.node.position-p
		var d=v.dot(dir)
		if d<0 or d>limit:continue
		var r=[.09,.13,.2,.23,.21,.117,.18][a.k]
		if (v-dir*d).length_squared()>r*r:continue
		result=[id,d]
		limit=d
	return result

func pose_data(rig):
	var rotations=[]
	for i in rig.get_bone_count():rotations.append(rig.get_bone_pose_rotation(i))
	return rotations

func apply_pose(rig,rotations):
	for i in rotations.size():rig.set_bone_pose_rotation(i,rotations[i])

func strike(id,shot=Vector3.RIGHT,offset=Vector3.ZERO):
	if not animals.has(id):return
	lost[id]=true
	var a=animals[id]
	animals.erase(id)
	a.sound.stop()
	var rag=preload("res://scripts/world/wildlife_fall.gd").new()
	add_child(rag)
	if remains.size()>=MAX_REMAINS:discard(remains.keys()[0])
	rag.setup(a,land,a.velocity,shot,offset,next_slot)
	next_slot=(next_slot+1)%MAX_REMAINS
	remains[id]=rag

func discard(id):
	remains[id].model.queue_free()
	remains[id].queue_free()
	remains.erase(id)

func _physics_process(dt):
	for id in remains.keys():
		var rag=remains[id]
		rag.ttl-=dt
		if rag.ttl<=0.:
			discard(id)
		elif rag.settled and multiplayer.is_server():
			rag.settled=false
			resting.emit(id,rag.model.transform,pose_data(rag.rig))

const FLUTTER=preload("res://audio/fauna/flutter.wav")
const RIPPLE=preload("res://audio/fauna/ripple.wav")
const SPLASH=preload("res://audio/fauna/splash.wav")
const ALARM=preload("res://audio/fauna/alarm.wav")
const CHEW=preload("res://audio/movement/crackle.wav")
const RIBBIT=preload("res://audio/fauna/ribbit.wav")
const NORMAL=[FLUTTER,RIBBIT,RIPPLE,
	preload("res://audio/movement/litter1.wav"),preload("res://audio/fauna/call.wav"),
	preload("res://audio/movement/litter1.wav"),preload("res://audio/fauna/shore.wav")]
const ALERT=[FLUTTER,SPLASH,SPLASH,ALARM,preload("res://audio/fauna/wings.wav"),
	preload("res://audio/movement/grass1.wav"),preload("res://audio/fauna/wings.wav")]

func cue(a,dt):
	a.call-=dt
	if a.call>0.:return
	var fast=a.state==FLEE
	var s=a.sound
	var clip=NORMAL[a.k]
	a.call=a.rng.randf_range(3.,8.)
	if fast:
		clip=ALERT[a.k]
		a.call=1.25 if a.k!=RUNNER else 3.5
	elif a.state==DRINK:
		clip=preload("res://audio/fauna/sip.wav")
		a.call=1.5
	elif a.state==FEED:
		if a.k==LIZARD:return
		clip=CHEW if a.k in [RUNNER,SHOREBIRD] else RIPPLE
		a.call=1.37
	elif a.k==RUNNER:
		a.call=.65/a.pace
		if a.node.position.y<20.42:return
	elif a.k==FROG:
		if a.get("last_ribbit",false) and a.rng.randf()<.3:
			clip=preload("res://audio/fauna/croak.wav")
		a.last_ribbit=clip==RIBBIT
	if a.k==FROG and land and land.h(a.node.position.x,a.node.position.z)>20.18:
		if fast:clip=preload("res://audio/movement/grass2.wav")
		elif a.state==FEED:clip=preload("res://audio/movement/twig0.wav")
	s.stream=clip
	s.pitch_scale=a.rng.randf_range(.92,1.08)*(1.45 if a.k==SKIMMER or clip==CHEW or clip==NORMAL[RUNNER] else 1.)
	s.volume_db=[-23.,-13.,-22.,-17.,-12.,-27.,-14.][a.k]+(4. if fast else 0.)
	if clip==RIBBIT:s.volume_db+=4.
	if DisplayServer.get_name()!="headless" and s.is_inside_tree():s.play()
