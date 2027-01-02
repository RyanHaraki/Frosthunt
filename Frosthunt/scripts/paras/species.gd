extends "res://scripts/animals/species.gd"
const Limbs=preload("res://scripts/paras/limbs.gd")
const FRONT_PRINT=128
const FRONT_SCALE=.54
const Entity=preload("res://scripts/animals/entity.gd")
const State=preload("res://scripts/animals/state.gd")
const Model=preload("res://scripts/paras/model.gd")
const Impact=preload("res://scripts/impact.gd")
const Anatomy=preload("res://scripts/paras/anatomy.gd")
var herd=preload("res://scripts/paras/herd.gd").new()

func _init():
	anatomy=Anatomy.new()
	body_radius=.85
	dry_ground=true
	vision_scale=.85
	survey_step=Limbs.stride(1.64)*.5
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

# Each foot plants once per cycle. Match the mesh and its foreleg phase,
# including simultaneous diagonal contacts during flight.
func record_feet(trails,d,now):
	var run=smoothstep(1.9,7.,d.speed)
	var lead=Limbs.fore_phase(run)
	var step=floori(d.phase/PI)
	var front=floori((d.phase+lead)/PI)
	var hind_changed=step!=d.print_step
	var fore_changed=front!=d.herd.get("fore_step",front)
	d.print_step=step
	d.herd.fore_step=front
	if d.speed<.34 or not (hind_changed or fore_changed):return
	var reach=Limbs.stride(d.speed)*Limbs.stance(run)*smoothstep(0.,.85,d.speed)*.5
	for fore in [false,true]:
		if not (fore_changed if fore else hind_changed):continue
		var side=(front if fore else step)%2
		var x=(Limbs.FRONT if fore else Limbs.REAR)*(1. if side else -1.)
		var z=(-1.30 if fore else .51)-reach
		var p=d.p+Vector3(x,0.,z).rotated(Vector3.UP,d.a)
		var surface=trails.sign_reader.soil(trails.land,p)
		if surface==2 and trails.rng.randf()<.34:continue
		var flags=side|(FRONT_PRINT if fore else 0)
		trails.impression(d,p,d.a,flags,surface,2 if d.speed>=6. else 0,print_width(d.id)*(FRONT_SCALE if fore else 1.),now)

func survey_feet(survey,reader,land,d,p,yaw,side):
	var sign_x=1. if side else -1.
	var hind=land.floor_at(p+Vector3(sign_x*Limbs.REAR,0.,0.).rotated(Vector3.UP,yaw))
	if hind.y>20.02 and land.accessible(hind):
		super.survey_feet(survey,reader,land,d,hind,yaw,side)
	# A walking forefoot leaves its smaller mark just ahead of the hind pad.
	var gap=1.81-2.*survey_step*(1.-Limbs.fore_phase(0.)/TAU)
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
		r.pose(pose.get("time",0.),pose.get("speed",0.),pose.get("raised",1.),pose.get("call",0.),pose.get("phase",0.),pose.get("yaw",0.))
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
	restore(r,{time=game.elapsed+d.id*3.7,speed=d.speed,raised=raised,call=call,phase=d.phase,yaw=d.hunt.head_yaw})
	d.eye_offset=(r.head.global_position-base).rotated(Vector3.UP,-d.a)
	d.chest_offset=(center(r)-base).rotated(Vector3.UP,-d.a)
	var step=int(d.phase/PI)
	if step==r.get_meta("stride",0):return
	r.set_meta("stride",step)
	if d.speed<.45 or distance>84.:return
	var gain=game.run_gain(distance)+(2. if d.speed>=6. else -5.)
	var rate=game.cue_rng.randf_range(.51,.66)
	if not game.splash(base,false,gain,rate,84.,true,false,slope,1.8):
		game.sample_sound(sounds.steps[step%3],base,false,gain,rate,84.,true,true)
