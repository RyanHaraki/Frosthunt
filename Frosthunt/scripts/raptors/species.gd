extends "res://scripts/animals/species.gd"
const UP=Vector3.UP
const R=preload("res://models/raptor/cinder/model.glb")
const Entity=preload("res://scripts/animals/entity.gd")
const TACTICS=preload("res://scripts/raptors/tactics.gd")
const Fall=preload("res://scripts/raptors/fall.gd")
var gait=preload("res://scripts/raptors/gait.gd").new()
var caller=preload("res://scripts/raptors/caller.gd").new()
var territories=preload("res://scripts/raptors/territories.gd").new()
const CONTACT_CALLS=[
	preload("res://audio/raptors/contact0.wav"),
	preload("res://audio/raptors/contact1.wav"),
	preload("res://audio/raptors/contact2.wav")]
const BITES=[preload("res://audio/raptors/bite0.wav"),preload("res://audio/raptors/bite1.wav"),preload("res://audio/raptors/bite2.wav")]
const RUN_STEPS=[preload("res://audio/raptors/stride0.wav"),preload("res://audio/raptors/stride1.wav"),preload("res://audio/raptors/stride2.wav")]
const RUN_REACH=78.

func _init():
	anatomy=preload("res://scripts/raptors/anatomy.gd").new()
	feeding_bones=true
	predator=true
	organs=anatomy.ORGANS
	caller_plate=preload("res://textures/caller/raptor.png")
	caller_range=caller.RANGE
	caller_sounds=[
	preload("res://audio/caller0.wav"),
	preload("res://audio/caller.wav"),
	preload("res://audio/caller2.wav")]
	sounds={roar=preload("res://audio/raptors/roar.wav"),pounce=preload("res://audio/raptors/pounce.wav"),
		chuff=preload("res://audio/raptors/chuff.wav"),huff=preload("res://audio/raptors/huff.wav"),
		bites=BITES,contact=CONTACT_CALLS,steps=RUN_STEPS}

func roll(game):
	return territories.roll_dens(game.valley,count)
func setup_sites(game,anchors):
	territories.setup(game.valley,anchors)
	game.sites.append_array(territories.feeding)
func survey_sites(_game,points):
	territories.place_remains(points)

func spawn(game,i):
	var valley=game.valley
	var dens=game.dens
	var players=game.players
	var anchor=dens[i]
	var feed=territories.feeding[i-first]
	if feed.is_finite() and (i-first>=valley.paired or not valley.accessible(valley.ground(anchor.x,anchor.y))):
		anchor=Vector2(feed.x,feed.z)
	var p=feed
	for j in 80:
		var radius=(16. if i-first<valley.paired else 63.)+max(0,j-22)*6.
		p=valley.walk(Vector3(anchor.x,0,anchor.y)+Vector3.FORWARD.rotated(UP,randf()*TAU)*randf_range(3,radius))
		if j<22 and feed.is_finite() and absf(p.y-feed.y)>24.:continue
		if p.y>20.34 and valley.accessible(p) and players.values().all(func(u):return u.p.distance_to(p)>valley.sight+10.):break
		p=feed
	var d=Entity.create(i,self,p,TACTICS.new())
	var partner=(i-first)^1
	if i-first<valley.paired and partner<count:d.partner=first+partner
	return d

func model(parent,reserve,live):
	var r=R.instantiate()
	parent.add_child(r)
	var rig=preload("res://scripts/raptors/cinder.gd").new()
	rig.attach(r,reserve)
	if not live:rig.set_dead()
	return r

var behavior=preload("res://scripts/raptors/behavior.gd").new()
func bind_game(game):
	behavior.game=game
func on_death(d):
	if d.has("maul"):behavior.release_pin(d)
func think(_game,d,dt):
	behavior.move_raptor(d,dt)
	if d.hp>0.:behavior.turn_head(d,dt)

func startled(game,d,id,incoming,shot,wounded):
	if behavior.identified(d,id):
		d.hunt.mode="rush"
		d.hunt.quarry=true
		d.hunt.sound_only=false
		behavior.alert(d,id,7.,wounded)
		d.goal=d.traces[id].p
	else:
		d.hunt.flee_from(d,game.valley,incoming,shot,wounded)
		if wounded:d.stun=.075

func hear_caller(game,d,source):
	caller.hear(d,source,game.elapsed,game.valley)
func after_hit(game,d,_source):
	d.cry=1.6
	game.hunt_event(game.animal_call,d.id,d.p,WOUND)
func landmarks(r):
	return [r.get_node("Core").global_transform*Vector3(0.,0.,-.39),
		r.get_node("Skull").global_transform*Vector3(0.,.03,-.16)]
func center(r):
	return r.get_node("Core").global_position
func marks(r,hits):
	r.get_node("Cinder").set_hits(hits)
func capture(r):
	var pose={}
	for child in r.get_children():pose[str(child.name)]=child.transform
	return pose
func restore(r,pose):
	for n in r.get_children():
		if pose.has(str(n.name)):n.transform=pose[str(n.name)]
	r.get_node("Cinder").sync()
func fall(game,body,vel):
	var r=body.model
	var wounds=body.wounds
	var cause=body.cause
	var valley=game.valley
	var rag=Fall.new()
	game.add_child(rag)
	if vel!=null:
		rag.setup(r,valley,vel)
		# Only the residual impulse survives into the fall. Delayed bleeding
		# must never replay an old shot.
		var momentum=Vector3.ZERO
		for w in wounds:
			if cause=="Blood loss" or w.age>=.16 or not w.has("contact"):continue
			var c=w.contact
			var impact=c[2]*(1.-w.age/.16)
			momentum+=impact
			rag.strike(c[0],c[1],impact)
		if cause!="Blood loss":rag.shove(momentum)
	else:rag.set_physics_process(false)
	body.rag=rag
func dispose_body(body):
	body.rag.queue_free()
func update_body(body,_dt):
	if body.rag.is_physics_processing():body.model.get_node("Cinder").sync()
func move_body(game,body,impacts):
	if body.rag.bodies.is_empty():body.rag.setup(body.model,game.valley,Vector3.ZERO)
	var momentum=Vector3.ZERO
	for contact in impacts:
		momentum+=contact[2]
		body.rag.strike(contact[0],contact[1],contact[2])
	body.rag.shove(momentum)

func animate(game,d,r,base,tilt,bank,slope,distance,dt):
	var valley=game.valley
	var elapsed=game.elapsed
	var cue_rng=game.cue_rng
	var playing=game.playing
	d.sneak=move_toward(d.sneak,1. if d.hunt.mode=="stalk" else 0.,dt*3.)
	gait.pose(d,r,base,tilt,lerpf(r.get_meta("gait_bank",r.rotation.z),bank,minf(1.,dt*11.)),valley,elapsed)
	if playing and (d.speed>.45 or d.cool>.71) and int(d.phase/PI)!=r.get_meta("stride",0):
		var contact=int(d.phase/PI)
		r.set_meta("stride",contact)
		if distance<(RUN_REACH if d.speed>=6. else 42.) and d.lunge<=0:
			var plant=r.get_node("FootL" if contact%2 else "FootR").global_position
			plant.y=maxf(d.p.y,valley.h(plant.x,plant.z))
			if d.speed>=6.:
				var gain=game.run_gain(distance)
				if not game.splash(plant,false,gain,cue_rng.randf_range(.78,.9),RUN_REACH,true,false,slope,1.5):
					game.sample_sound(RUN_STEPS[contact%3],plant,false,gain,cue_rng.randf_range(.94,1.06),RUN_REACH,true,true)
			else:
				# Bring close footfalls forward without extending their reach.
				var gain=-11. if d.hunt.mode=="stalk" else (-1. if d.speed<3 else 1.)
				var rate=cue_rng.randf_range(.72,.91)
				if not game.splash(plant,false,gain,rate,42.,false,false,slope,1.14):
					game.sample_sound(game.sounds.pick_random(),plant,false,gain,rate,42.,true)
	var skull=r.get_node("Skull")
	if playing:
		var chest=r.get_node("Core").global_transform*Vector3(0.,0.,-.65)
		d.chest_offset=(chest-base).rotated(UP,-d.a)
		d.eye_offset=(skull.global_transform*Vector3(0.,.03,-.16)-base).rotated(UP,-d.a)
	var jaw=r.get_node("Jaw")
	if not playing:
		skull.rotation.y=-.042+.075*sin(elapsed*1.45)
		skull.rotation.x=.072+sin(elapsed*2.)*.051
		jaw.position=skull.position+skull.basis*Vector3(0,-.1,-.15)
		jaw.basis=skull.basis*Basis(Vector3.RIGHT,-.08-.34*pow(.5+.5*cos(elapsed*1.72),3.))
		r.rotation.x+=.018*sin(elapsed*2.15)
		r.get_node("ArmL").rotation.x=.24
		r.get_node("ArmR").rotation.x=-.17
		r.get_node("Tail").rotation.x=-.22
		r.get_node("Tail").rotation.y=-.23+.10*sin(elapsed*1.1)
		r.get_node("ThighL").rotation.x=-.22
		r.get_node("ShinL").position=r.get_node("ThighL").position+Vector3(0,-.53,-.35).rotated(Vector3.RIGHT,-.22)
		r.get_node("FootL").position=r.get_node("ShinL").position+r.get_node("ShinL").basis*gait.CALF
	r.get_node("Cinder").sync()

func hear_alarm(d,source):
	if caller.calm(d):
		d.hunt.listen_at(d,source)
		d.hunt.investigate(d,source)

const CONTACT_RANGE=320.
enum {CONTACT,RUSH,POUNCE,BITE,WOUND,RUSTLE}
func play_call(game,at,kind,listener,take,pitch_scale):
	var own=listener==game.multiplayer.get_unique_id()
	match kind:
		CONTACT:contact_call(game,at,take,pitch_scale)
		RUSH:game.sample_sound(sounds.roar,at,false,-3.,randf_range(.96,1.09),112.,false,true)
		POUNCE,BITE:
			var clip=sounds.bites[take] if kind==BITE else sounds.pounce
			game.sample_sound(clip,at,own,-4.,randf_range(.94,1.06),45.,false,true)
		WOUND:game.sample_sound(sounds.roar,at,false,-8.,randf_range(.84,1.03),110.)
		RUSTLE:twig(game,at,take,pitch_scale)

func contact_call(game,origin:Vector3,take:int,pitch_scale:float):
	if DisplayServer.get_name()=="headless":return
	var listener=game.cam.global_position
	var distance=origin.distance_to(listener)
	if distance>=CONTACT_RANGE:return
	# Sample ridges only. Trees should not silence long-range calls.
	var gain=-6.-.021*distance
	for i in range(1,16):
		var point=origin.lerp(listener,i/16.)
		if game.valley.h(point.x,point.z)>point.y+2.:
			gain-=5.
			break
	await game.get_tree().create_timer(distance/game.SOUND_SPEED).timeout
	if is_instance_valid(game) and game.playing and not game.closing:
		game.sample_sound(sounds.contact[take],origin,false,gain,pitch_scale,CONTACT_RANGE,true,true)

func twig(game,p,index,tone):
	if DisplayServer.get_name()=="headless":return
	var dist=game.cam.global_position.distance_to(p)
	if dist>=76.:return
	# Retain positional panning but use one gain curve. Inverse distance
	# and the old short range fade used to attenuate the same snap twice.
	var sound=AudioStreamPlayer3D.new()
	sound.bus=&"World"
	game.add_child(sound)
	sound.position=p
	sound.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
	sound.stream=game.litter[index] if index==3 else (sounds.chuff if index==4 else sounds.huff)
	sound.pitch_scale=tone
	# Mix for stereo speakers. Let the individual transient and its tail
	# rise above the forest bed without flattening the direction cue.
	var gain=[.5,.5,.5,-1.8,-5.5,-5.5][index]
	sound.max_db=6.
	sound.volume_db=gain-.145*dist-29.*smoothstep(44.,76.,dist)
	sound.finished.connect(sound.queue_free)
	sound.play()

func ambient(game,d):
	var h=d.hunt
	if h.mode!="stalk" or d.lunge>0:return
	# Paused stalkers can breathe or shift in brush. Never fake a footfall.
	if h.timer>=h.next_breath and h.voice_gap<=0.:
		game.hunt_event(game.animal_call,d.id,h.eye(d),RUSTLE,0,game.cue_rng.randi_range(4,5),game.cue_rng.randf_range(.86,1.03))
		h.next_breath=h.timer+game.cue_rng.randf_range(11.,19.)
		h.voice_gap=game.cue_rng.randf_range(2.8,4.6)
		return
	if h.timer>=h.next_leaves and h.voice_gap<=0. and h.posture!=0 and game.valley.hidden(d.p):
		if d.p.y>20.05:
			game.hunt_event(game.animal_call,d.id,d.p+UP*.52,RUSTLE,0,3,game.cue_rng.randf_range(.78,1.07))
			h.voice_gap=game.cue_rng.randf_range(2.8,4.6)
		h.next_leaves=h.timer+game.cue_rng.randf_range(8.,15.)
		return

func encode_pose(d):
	if d.has("maul"):return 32.+d.maul
	if d.activity>0:return 12.+d.activity
	if d.hunt.mode=="stalk" and d.hunt.posture!=0:return 8.+d.hunt.posture
	if d.charge<=0:return 0.
	if d.attack==1:return -d.charge
	if d.check>0:return 2.+d.check
	return d.charge

func decode_pose(d,signal9):
	# Reuse the charge slot so pose cues do not increase packet size.
	d.attack=1 if signal9<0 else (2 if signal9>2. else 0)
	d.check=signal9-2. if signal9>2. else 0.
	d.charge=absf(signal9)
	d.hunt.posture=0
	d.activity=0
	d.erase("maul")
	if signal9>=32.:
		d.maul=signal9-32.
		d.charge=0.
		d.check=0.
	elif signal9>=13.:
		d.activity=roundi(signal9)-12
		d.attack=-1
		d.charge=0.
		d.check=0.
	elif signal9>=5.:
		d.hunt.posture=roundi(signal9)-8
		d.hunt.mode="stalk"
		d.attack=-1
		d.charge=0.
		d.check=0.
