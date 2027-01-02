extends "res://scripts/animals/skinned_species.gd"

const Entity=preload("res://scripts/animals/entity.gd")
const Model=preload("res://scripts/spino/model.gd")
const Anatomy=preload("res://scripts/spino/anatomy.gd")
const Behavior=preload("res://scripts/spino/behavior.gd")
const River=preload("res://scripts/spino/river.gd")
const Fishing=preload("res://scripts/spino/fishing.gd")
const Voice=preload("res://scripts/spino/voice.gd")
const Limbs=preload("res://scripts/spino/limbs.gd")
const UP=Vector3.UP

func _init():
	anatomy=Anatomy.new()
	organs=Anatomy.VITALS
	predator=true
	sniff_pitch=.74
	body_radius=1.22
	float_depth=2.65
	swim_speed=5.1
	vision_scale=.78
	print_scale=2.04
	survey_step=Limbs.stride(2.1)*.5
	trace_radius=9.
	exam_distance=13.8
	exam_pivot=Vector3(0,2.34,1.08)
	caller_plate=Voice.PLATE
	caller_sounds=Voice.LURES
	caller_range=245.
	sounds={calls=Voice.CALLS,steps=Voice.STEPS}

func roll(game):
	return River.roll(game.valley)

func setup_sites(game,anchors):
	super.setup_sites(game,anchors)
	for at in anchors:River.feeding_site(game.valley,at)

func spawn(game,i):
	var at=game.dens[i]
	var h=Behavior.new()
	var d=Entity.create(i,self,game.valley.ground(at.x,at.y),h)
	d.river=River.habitat(game.valley,at)
	d.eye_offset=Model.HEAD
	d.chest_offset=Model.CENTER
	d.a=atan2(d.p.x-d.river.route[0].p.x,d.p.z-d.river.route[0].p.z)
	h.patrol(d)
	Fishing.stock(game,d)
	return d

func think(game,d,dt):
	d.hunt.think(game,d,dt)

func startled(game,d,_id,_incoming,_shot,wounded):
	if wounded:
		Voice.emit(game,d,Voice.PAIN)
		d.hunt.retreat(game,d)
	elif d.activity in [Behavior.FISH,Behavior.BASK,Behavior.PATROL,Behavior.BANK,Behavior.REST]:
		d.hunt.retreat(game,d)

func play_call(game,at,kind,listener,take,pitch):
	Voice.play(game,at,kind,take,pitch,game.pack[listener])
func hear_caller(game,d,source):
	d.hunt.hear_caller(game,d,source)

func model(parent,_reserve,live):
	var r=Model.new()
	parent.add_child(r)
	if live:
		var fish=preload("res://models/fauna/Fish.glb").instantiate()
		fish.name="Catch"
		r.add_child(fish)
		fish.hide()
	restore(r,{})
	return r

func new_ragdoll():
	return preload("res://scripts/spino/fall.gd").new()

func impact_joint(label):
	return 0 if label=="Sail" else super.impact_joint(label)

func apply_pose(r,p):
	if p.has("ground"):r.ground_samples=p.ground
	r.pose(p.get("time",0.),p.get("speed",0.),p.get("raised",1.),p.get("call",0.),p.get("phase",0.),p.get("yaw",0.),0.,p.get("wade",0.),p.get("swim",0.),p.get("tail_lift",0.),p.get("attack",0.),p.get("claw",0.),p.get("bank_pitch",0.))
	if r.land:p.ground=r.ground_samples.duplicate()

# Reserve the fractional part of the feeding pose for jaw timing.
# Guests that join mid-meal see the next tug at the same time.
func encode_pose(d):
	if d.activity==Behavior.FEED:return d.activity+maxf(d.hunt.timer,0.)/16.
	return float(d.activity)

func decode_pose(d,value):
	d.activity=roundi(value)
	if d.activity==Behavior.FEED:d.hunt.timer=(value-d.activity)*16.

func animate(game,d,r,base,tilt,bank,slope,distance,dt):
	r.land=game.valley
	var old=capture(r)
	var action=d.activity
	var fishing=action==Behavior.FISH
	var catching=action==Behavior.CATCH
	var call=Voice.call_pose(d,game.elapsed)
	if action==Behavior.DISPLAY:call=.74+.18*sin(game.elapsed*TAU*4.)
	if action in [Behavior.CHARGE,Behavior.SWIPE,Behavior.BITE,Behavior.DRAG,Behavior.STALK,Behavior.DIVE]:call=0.
	# Aim the snout at the surface as the riverbed slopes away.
	var dip=clampf(.56+(game.water_level(d.p)-d.p.y-.85)*.58,.1,.92) if fishing else 1.
	var raised=move_toward(old.get("raised",1.),dip,dt*(1.7 if catching else .85))
	var held=old.get("held",0.)+dt if catching else 0.
	var swallow=smoothstep(.82,1.5,held)
	# Toss the head to turn the fish lengthwise before swallowing it.
	var toss=.55*sin(swallow*PI)
	var roar=move_toward(old.get("call",0.),maxf(call,toss) if not fishing else 0.,dt*3.2)
	var bite=action in [Behavior.BITE,Behavior.MAUL]
	if action==Behavior.FEED:
		var cycle=fposmod(Behavior.Predation.FIRST_BITE-d.hunt.timer,Behavior.Predation.INTERVAL)
		bite=cycle>Behavior.Predation.INTERVAL-.38 and d.hunt.timer>1.
		var tug=sin(PI*minf(1.,cycle/.75))
		raised=move_toward(old.get("raised",1.),lerpf(.08,.78,d.swim)+.21*tug,dt*2.3)
		roar=.17*tug
	var attack=move_toward(old.get("attack",0.),.31 if action==Behavior.DRAG else float(bite),dt*6.)
	if catching:attack=maxf(attack,.2*(1.-swallow))
	var claw=move_toward(old.get("claw",0.),float(action==Behavior.SWIPE),dt*3.4)
	var tail=Model.WaterPose.tail_lift(game.valley,base,d.a,d.wade,7.6)
	r.position=base
	r.rotation=Vector3(tilt*(1.-.75*d.wade),d.a,bank*.4)
	r.set_meta("gait_base",base)
	# The torso can still float while the snout is already over a bank.
	# Bend the neck only for the slope the body has not already followed.
	var aim=.18*d.hunt.observe.lift
	if action in [Behavior.CHARGE,Behavior.BITE] and d.wade>.05:
		var shelf=game.valley.floor_at(base+slope*4.85)
		var target=shelf.y+1.3
		if shelf.y>game.water_level(shelf)-.55:
			var snout=base.y+lerpf(1.35,2.75,d.swim)+4.85*sin(r.rotation.x)
			aim=clampf((target-snout)/3.,0.,.57)
	var bank_pitch=move_toward(old.get("bank_pitch",0.),aim,dt*3.1)
	restore(r,{time=game.elapsed,speed=d.speed,raised=raised,call=roar,phase=d.phase,yaw=d.hunt.head_yaw,
		wade=d.wade,swim=d.swim,tail_lift=tail,attack=attack,claw=claw,bank_pitch=bank_pitch})
	d.eye_offset=(r.head.global_position-base).rotated(UP,-d.a)
	d.chest_offset=(center(r)-base).rotated(UP,-d.a)
	var fish=r.get_node("Catch")
	fish.visible=catching
	if catching:
		var mount=r.get_bone_pose(3).translated_local(Vector3(.08*(1.-swallow),2.52+.10*swallow,-4.63+1.46*swallow))
		var twist=Basis(UP,lerpf(1.11,PI,swallow))*Basis(Vector3.FORWARD,.32*sin(game.elapsed*22.))
		fish.transform=mount*Transform3D(twist,Vector3.ZERO)
		if old.get("held",0.)==0. and distance<64.:
			game.splash(fish.global_position,false,-3.,.69,64.,true,false,slope,2.)
	r.get_meta("pose").held=held
	var steps=Limbs.contacts(d.phase,d.speed)
	var previous=r.get_meta("steps",steps)
	r.set_meta("steps",steps)
	if d.speed<.3 or distance>105. or d.swim>=.5:return
	for i in 2:
		if steps[i]<=previous[i]:continue
		var fore=i==1
		var point=game.valley.floor_at(base+plant(d,steps[i],fore))
		if game.valley.district and game.valley.district.on_deck(base):point.y=base.y
		var gain=(-2. if d.speed>6. else -6.)-(5. if fore else 0.)
		if not game.splash(point,false,gain,.74 if fore else .58,105.,true,false,slope,1.3 if fore else 2.1):
			var pitch=game.cue_rng.randf_range(.94,1.03)*(1.17 if fore else 1.)
			game.sample_sound(Voice.STEPS[(steps[i]+2*i)%4],point,false,gain,pitch,105.,true,true)

const KNUCKLE=128
const FORE_SCALE=.46

func plant(d,step,fore):
	var reach=Limbs.stride(d.speed)*Limbs.stance(Limbs.run(d.speed))*.5*smoothstep(0.,1.3,d.speed)
	var x=Limbs.FRONT if fore else Limbs.REAR
	return Vector3(x*(1. if step%2 else -1.),0.,(-1.925 if fore else .32)-reach).rotated(UP,d.a)

func record_feet(trails,d,now):
	var steps=Limbs.contacts(d.phase,d.speed)
	var previous=d.get("contacts",Vector2i.ZERO)
	d.contacts=steps
	if d.speed<.3:return
	for i in 2:
		if steps[i]<=previous[i]:continue
		var fore=i==1
		var p=trails.land.floor_at(d.p+plant(d,steps[i],fore))
		var surface=trails.sign_reader.soil(trails.land,p)
		var flags=steps[i]%2|(KNUCKLE if fore else 0)
		trails.impression(d,p,d.a,flags,surface,2 if d.speed>6. else 0,print_width(d.id)*(FORE_SCALE if fore else 1.),now)

func survey_feet(survey,reader,land,d,p,yaw,side):
	var x=1. if side else -1.
	var hind=land.floor_at(p+Vector3.RIGHT.rotated(UP,yaw)*Limbs.REAR*x)
	if hind.y>land.water_level(hind):super.survey_feet(survey,reader,land,d,hind,yaw,side)
	# Pair each hand with the preceding contact of the same hind foot.
	var gap=2.245-survey_step*Limbs.fore_phase(Limbs.run(2.1))/PI
	var fore=land.floor_at(p+Vector3(x*Limbs.FRONT,0.,-gap).rotated(UP,yaw))
	if fore.y>land.water_level(fore):
		survey.impression(reader,land,d,fore,yaw,side|KNUCKLE,print_width(d.id)*FORE_SCALE)
