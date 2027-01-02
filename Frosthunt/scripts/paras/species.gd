extends "res://scripts/animals/species.gd"
const Limbs=preload("res://scripts/paras/limbs.gd")
const FRONT_PRINT=128
const FRONT_SCALE=.54
const SURVEY_SPEED=1.64
const Entity=preload("res://scripts/animals/entity.gd")
const State=preload("res://scripts/animals/state.gd")
const Model=preload("res://scripts/paras/model.gd")
const Impact=preload("res://scripts/impact.gd")
const Anatomy=preload("res://scripts/paras/anatomy.gd")
var herd=preload("res://scripts/paras/herd.gd").new()

func _init():
	anatomy=Anatomy.new()
	body_radius=.85
	float_depth=2.05
	swim_speed=2.8
	max_grade_squared=.52
	vision_scale=.85
	survey_step=Limbs.stride(SURVEY_SPEED)*.5
	print_scale=1.68
	print_flags=64 # Broad pad, rounded toes
	trace_radius=6.3
	exam_distance=9.1
	exam_pivot=Vector3(0,1.67,.58)
	organs=Anatomy.VITALS
	caller_plate=preload("res://textures/caller/parasaurolophus.png")
	caller_sounds=herd.LURES
	caller_range=145.
	sounds={calls=herd.CALLS,steps=[preload("res://audio/movement/foot0.wav"),preload("res://audio/movement/foot1.wav"),preload("res://audio/movement/foot2.wav")]}

# Ease the chest down after a sudden stop. Keep the hind feet driven by
# actual speed and phase, so a stopped animal can plant them immediately.
func fore_speed(previous,speed,dt):
	return maxf(speed,minf(previous,5.8)-dt*(24. if speed<.34 else 9.))

# Each limb pair advances by one contact every half cycle. Keep counting
# the forelegs in the air so landing never replays the missing steps.
func contacts(phase,speed):
	return Vector2i(floori(phase/PI),floori((phase+Limbs.fore_phase(Limbs.run(speed)))/PI))

func plant_offset(speed,fore,step):
	var reach=Limbs.stride(speed)*Limbs.stance(Limbs.run(speed))*smoothstep(0.,.85,speed)*.5
	var x=(Limbs.FRONT if fore else Limbs.REAR)*(1. if step%2 else -1.)
	return Vector3(x,0.,(-1.30 if fore else .51)-reach)

func record_feet(trails,d,now):
	var step=contacts(d.phase,d.speed)
	var previous=Vector2i(d.print_step,d.herd.get("fore_step",step.y))
	d.print_step=step.x
	d.herd.fore_step=step.y
	if d.speed<.34 or previous==step:return
	var running=Limbs.biped(maxf(d.speed,d.herd.get("fore_speed",d.speed)))>=.5
	for i in (1 if running else 2):
		if step[i]<=previous[i]:continue
		var fore=i==1
		var p=d.p+plant_offset(d.speed,fore,step[i]).rotated(Vector3.UP,d.a)
		var surface=trails.sign_reader.soil(trails.land,p)
		if surface==2 and trails.rng.randf()<.34:continue
		var flags=(step[i]%2)|(FRONT_PRINT if fore else 0)
		trails.impression(d,p,d.a,flags,surface,2 if running else 0,print_width(d.id)*(FRONT_SCALE if fore else 1.),now)

func survey_feet(survey,reader,land,d,p,yaw,side):
	var sign_x=1. if side else -1.
	var hind=land.floor_at(p+Vector3(sign_x*Limbs.REAR,0.,0.).rotated(Vector3.UP,yaw))
	if hind.y>20.02 and land.accessible(hind):
		super.survey_feet(survey,reader,land,d,hind,yaw,side)
	# A walking forefoot leaves its smaller mark just ahead of the hind pad.
	var gap=1.81-2.*survey_step*(1.-Limbs.fore_phase(Limbs.run(SURVEY_SPEED))/TAU)
	var x=Limbs.FRONT*sign_x
	var at=land.floor_at(p+Vector3(x,0.,-gap).rotated(Vector3.UP,yaw))
	if at.y>20.02 and land.accessible(at):
		survey.impression(reader,land,d,at,yaw,side|FRONT_PRINT,print_width(d.id)*FRONT_SCALE)

func roll(game):
	return herd.roll_dens(game.valley,count)
func spawn(game,i):
	var d=Entity.create(i,self,Vector3.ZERO,State.new())
	herd.setup(d,first,game.valley,game.dens)
	return d
func model(parent,_reserve,_live):
	var r=Model.new()
	parent.add_child(r)
	restore(r,{})
	return r
func think(game,d,dt):
	herd.think(game,d,dt)
	d.herd.fore_speed=fore_speed(d.herd.get("fore_speed",d.speed),d.speed,dt)
func startled(game,d,_id,incoming,_shot,_wounded):
	herd.alarm(game,d,d.p-incoming.normalized()*10.)
func after_hit(game,d,source):
	herd.alarm(game,d,source)
func play_call(game,at,kind,_listener,take,pitch):
	herd.play_call(game,at,kind,take,pitch)
func hear_caller(game,d,source):
	herd.hear_caller(game,d,source)

func landmarks(r):
	return [center(r),r.head.global_position]
func center(r):
	return r.global_transform*(r.body_frame*Model.CENTER)
func marks(r,hits):
	r.set_meta("hits",hits)
	upload(r,hits)
func upload(r,hits):
	var mapped=[]
	for hit in hits:
		var joint=Anatomy.BONES.find(hit[0])
		if joint>=0:mapped.append([r.get_bone_name(joint),hit[1],hit[2],hit[3]])
	Impact.upload(r.coat,mapped,r)

func new_ragdoll():
	return preload("res://scripts/paras/fall.gd").new()

func capture(r):
	if not r.has_meta("ragdoll"):return r.get_meta("pose",{})
	var bones=[]
	for i in r.get_bone_count():bones.append(r.get_bone_pose(i))
	return {bones=bones}

func restore(r,pose):
	if pose.has("bones"):
		for i in pose.bones.size():r.set_bone_pose(i,pose.bones[i])
		r.set_meta("ragdoll",true)
		r.hide_mesh.extra_cull_margin=16.
		r.body_frame=pose.bones[0]
		r.head.transform=pose.bones[3].translated_local(Model.HEAD)
	else:
		r.set_meta("pose",pose)
		r.pose(pose.get("time",0.),pose.get("speed",0.),pose.get("raised",1.),pose.get("call",0.),pose.get("phase",0.),pose.get("yaw",0.),pose.get("fore_speed",-1.),pose.get("wade",0.),pose.get("swim",0.),pose.get("tail_lift",0.))
	if r.has_meta("hits"):upload(r,r.get_meta("hits"))

func update_body(body,_dt):
	if body.rag.is_physics_processing() and body.marks:upload(body.model,body.marks)

func animate(game,d,r,base,tilt,bank,slope,distance,dt):
	r.position=base
	r.rotation=Vector3(tilt,d.a,bank*.45)
	r.set_meta("gait_base",base)
	var prev=capture(r)
	var raised=move_toward(prev.get("raised",1.),0. if d.activity==herd.GRAZE else 1.,dt*1.65)
	var call=move_toward(prev.get("call",0.),float(d.activity==herd.CALL),dt*4.)
	var front=fore_speed(prev.get("fore_speed",d.speed),d.speed,dt)
	var wade=d.get("wade",0.)
	var tail_lift=Model.WaterPose.tail_lift(game.valley,base,d.a,wade,5.1)
	restore(r,{time=game.elapsed+d.id*3.7,speed=d.speed,fore_speed=front,raised=raised,call=call,phase=d.phase,yaw=d.hunt.head_yaw,
		wade=wade,swim=d.get("swim",0.),tail_lift=tail_lift})
	d.eye_offset=(r.head.global_position-base).rotated(Vector3.UP,-d.a)
	d.chest_offset=(center(r)-base).rotated(Vector3.UP,-d.a)
	# Clients get phase from the pose snapshot. Play each contact only once,
	# even when several render frames use the same snapshot.
	var step=contacts(d.phase,d.speed)
	var previous=r.get_meta("foot_contacts",step)
	r.set_meta("foot_contacts",step)
	if d.get("swim",0.)>=.5 or step==previous or d.speed<.34 or distance>84.:return
	var running=Limbs.biped(front)>=.5
	for i in (1 if running else 2):
		if step[i]<=previous[i]:continue
		var fore=i==1
		var plant=game.valley.floor_at(base+plant_offset(d.speed,fore,step[i]).rotated(Vector3.UP,d.a))
		var gain=game.run_gain(distance)+(-12. if fore else (2. if running else -5.))
		var rate=game.cue_rng.randf_range(.51,.66)*(1.25 if fore else 1.)
		if not game.splash(plant,false,gain,rate,84.,true,false,slope,.8 if fore else 1.8):
			game.sample_sound(sounds.steps[(step[i]+i)%3],plant,false,gain,rate,84.,true,true)
