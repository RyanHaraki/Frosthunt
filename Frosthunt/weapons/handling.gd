extends RefCounted
# Animation coordinates are in unscaled model space. A grip target is the
# contact point between thumb and index finger, relative to the moving part.
const FINISH=preload("res://weapons/finish.gdshader")
const GRAIN=preload("res://weapons/finish.png")
const FIELD=preload("res://weapons/field46.png")
const MANTA=preload("res://weapons/manta.png")
const PALETTE={
 "Manta56":"ffffff","Field46":"ffffff","brass":"d6a350","case":"b89156","bronzed":"826343","bronze":"655541"}
var materials={}
var arms=preload("res://scripts/hunters/arms.gd").new()
var w
var model
var bolt
var grip
var support
var mag
var round_mesh
var home
var running=0.
var cant=0.
var left_arm
var right_arm
var previous=0.
var first=true
var blend=0.
var start_ammo=-1
var pistol_grip=false
var recovery=0.
var interrupted_grip
var interrupted_bolt
var offset=Vector3.ZERO
var turn=Vector3.ZERO
func bind(view,profile,action):
	model=view
	left_arm=view.get_node_or_null("LeftArm")
	right_arm=view.get_node_or_null("RightArm")
	w=profile
	pistol_grip=w.pistol_grip
	bolt=action
	home=bolt.transform if bolt else Transform3D.IDENTITY
	grip=view.get_node_or_null("Grip")
	support=view.get_node_or_null("Hand")
	mag=view.get_node_or_null("Magazine")
	round_mesh=view.get_node_or_null("Round")
	if round_mesh:round_mesh.hide()
	reset()
	apply_finish(view)

func apply_finish(root):
	for part in root.get_children():
		if part==left_arm or part==right_arm:
			part.mesh=arms.forearm_mesh()
			part.material_override=arms.surface("sleeve")
			continue
		if not part is MeshInstance3D:continue
		for i in part.mesh.get_surface_count():
			var original=part.mesh.surface_get_material(i)
			if not original:continue
			var key=original.resource_name
			if part.name in ["Hand","Grip"] and key in arms.PARTS:
				part.set_surface_override_material(i,arms.surface(key))
				continue
			if not PALETTE.has(key):continue
			if not materials.has(key):
				var data=PALETTE[key]
				var m=ShaderMaterial.new()
				m.shader=FINISH
				m.set_shader_parameter("patina",GRAIN)
				m.set_shader_parameter("pigment",Color(data))
				m.set_shader_parameter("atlas",key in ["Field46","Manta56"])
				m.set_shader_parameter("arc_cell",key=="Manta56")
				m.set_shader_parameter("field",MANTA if key=="Manta56" else FIELD)
				materials[key]=m
			part.set_surface_override_material(i,materials[key])
func reset():
	previous=0.
	blend=0.
	start_ammo=-1
	recovery=0.
	running=0.
	cant=0.
func window(t,a,b,c,d):
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))
func move_action(slide,lift):
	if bolt:
		bolt.transform=home.translated_local(w.action_travel*slide)
		bolt.basis=home.basis*Basis.from_euler(w.action_rotation*lift)
func pose(gun,dt,remaining,ammo,progress,aim,run,strafe,step,moving,raised):
	var loading=remaining>0.
	if loading and previous<=0.:start_ammo=ammo
	first=ammo==start_ammo
	var duration=w.reload_next if w.single_load and not first else w.reload_first
	var t=clampf(1.-remaining/duration,0.,1.)
	var goal=window(t,0.,.24,.78,1.)
	if w.single_load:
		goal=(smoothstep(0.,.29,t) if first else 1.)*(1.-smoothstep(.60,1.,t) if ammo==w.capacity-1 else 1.)
	if not loading:goal=0.
	blend=move_toward(blend,goal,dt*8.5)
	var tilt=blend*(1.-aim)
	offset=Vector3.ZERO
	turn=Vector3.ZERO
	if support:support.transform=Transform3D.IDENTITY
	if previous>0. and not loading and round_mesh and ammo<w.capacity:
		recovery=1.
		interrupted_grip=grip.transform
		interrupted_bolt=bolt.transform
	if grip:
		grip.position=Vector3(.039,-.056,-.078)
		grip.rotation=Vector3.ZERO
	if w.break_action and bolt and grip:
		hinge(t,tilt,ammo)
	elif mag and grip:
		box_reload(t,tilt,progress)
	elif round_mesh and grip and bolt:
		internal(t,tilt,ammo,progress,loading)
		if recovery>0.:
			recovery=move_toward(recovery,0.,dt*6.5)
			grip.transform=grip.transform.interpolate_with(interrupted_grip,recovery)
			bolt.transform=bolt.transform.interpolate_with(interrupted_bolt,recovery)
	else:
		var slide=window(progress,.19,.48,.61,.88) if w.manual_action else sin(PI*minf(progress*1.85,1.))
		move_action(slide,minf(1.,slide*3.))
		turn.z=-.48*tilt
	previous=remaining
	# Bring the receiver closer at hip level. Preserve sight and reload alignment.
	var close_up=minf(.055,absf(w.rest_position.z)*.16)*(1.-aim)*(1.-blend)
	gun.position+=Vector3(-.26,.19,1.)*close_up
	var free=(1.-aim)*(1.-tilt)
	var ease=1.-exp(-dt*11./w.inertia())
	cant=lerpf(cant,strafe,ease)
	running=lerpf(running,moving if run else 0.,ease)
	var stride=running*free*(1.-window(progress,0.,.015,.26,.71))
	gun.position+=offset+Vector3(-.095,-.048,.048)*stride
	gun.rotation+=turn+Vector3(-.13,w.sprint_yaw,-.39)*stride
	gun.rotation.z-=cant*.042*free
	gun.rotation.z+=sin(step)*stride*.037+.47*(1.-smoothstep(.03,.94,raised))
func internal(t,k,ammo,p,loading):
	var wrist=window(p,.07,.24,.76,.99)
	var lift=window(p,.19,.32,.69,.79)
	var slide=window(p,.29,.49,.55,.72)
	var take=0.
	var feed=1.
	if loading:
		var last=ammo==w.capacity-1
		var open=smoothstep(.09,.26,t) if first else 1.
		var close=smoothstep(.71,.91,t) if last else 0.
		lift=open*(1.-close)
		slide=(smoothstep(.17,.31,t) if first else 1.)*(1.-smoothstep(.64,.82,t) if last else 1.)
		wrist=(smoothstep(0.,.13,t) if first else 1.)*(1.-smoothstep(.84,1.,t) if last else 1.)
		take=(smoothstep(.27,.43,t) if first else 1.)*(1.-smoothstep(.59,.72,t) if last else 1.)
		feed=smoothstep(.42 if first else .12,.62 if last else .72,t)
	move_action(slide,lift)
	var touch=bolt.transform*Vector3(.096,-.046,.062)
	var away=Vector3(.245,-.37,-.024)
	var seat=Vector3(.002,.046,-.237)
	var insert=away.lerp(seat,feed)+Vector3(-.042,.238,-.076)*sin(PI*feed)
	round_mesh.visible=loading and take>.96 and feed<.995
	round_mesh.position=insert
	round_mesh.rotation.z=(1.-feed)*.64
	var hand=insert+Vector3(.028,.027,-.036)
	if ammo!=w.capacity-1 and feed>=.995:
		var back=smoothstep(.72,1.,t)
		hand=hand.lerp(away+Vector3(.028,.027,-.036),back)+Vector3(.038,.145,-.074)*sin(PI*back)
	grip.position=grip.position.lerp(touch.lerp(hand,take),wrist)
	grip.rotation.z=wrist*(-lift*.21+.41*take)
	offset=Vector3(.009,.036,-.075)*k+Vector3(-.028,-.011,-.056)*window(p,.08,.29,.66,.98)
	turn=Vector3(-.042,.823,.195)*k+Vector3(-.025,.284,.17)*wrist*(1.-k)
	var seat_dip=window(feed,.76,.98,1.,1.02)*take*(1.-smoothstep(.72,.84,t))
	offset.y-=.011*seat_dip
	turn.x+=.032*slide-.021*seat_dip
	turn.z+=.041*slide
func box_reload(t,k,p):
	var reach=window(t,.07,.25,.72,.91)
	var out=window(t,.26,.43,.5,.705)
	var press=window(t,.66,.707,.71,.755)
	var clear_mag=smoothstep(.27,1.,out) if pistol_grip else out
	mag.position=Vector3(.102*clear_mag*clear_mag,-.58*out+.011*press,.075*clear_mag)
	mag.rotation.z=.11*clear_mag
	support.position=Vector3(-.004,-.116,.335)*reach+mag.position+Vector3(-.125,-.095,0.)*sin(PI*reach)
	var rack=window(t,.75,.815,.82,.89) if start_ammo==0 else 0.
	move_action(sin(PI*minf(p*1.85,1.))+rack,0.)
	var touch=window(t,.67,.76,.87,.98) if start_ammo==0 else 0.
	if pistol_grip:
		# Brace the shooting hand and feed the short magazine through the grip.
		grip.position=w.grip_offset
		var brace=w.brace_offset
		var seat=Vector3(.03,-.16,.573)
		support.position=brace.lerp(seat,reach)+mag.position+Vector3(-.086,-.048,0.)*sin(PI*reach)
		var rack_hand=w.rack_offset+w.action_travel*rack
		support.position=support.position.lerp(rack_hand,touch)+Vector3(-.095,0.,0.)*sin(PI*touch)
	else:
		grip.position=grip.position.lerp(bolt.position+Vector3(.073,0.,.002),touch)
	offset=Vector3(.029,.172,-.046)*k+Vector3(0.,-.018,.009)*press
	turn=Vector3(-.045,.853,-.73)*k+Vector3(-.04,0.,-.048)*press
	turn+=Vector3(-.045,.024,.06)*out
	offset+=Vector3(.009,-.018,-.012)*out
	if pistol_grip:
		offset+=Vector3(-.036,-.09,.03)*k
		turn+=Vector3(.125,-.26,.21)*k
func hinge(t,k,ammo):
	var open=window(t,.085,.265,.73,.903)
	move_action(0.,open)
	support.transform=bolt.transform*home.affine_inverse()
	var reach=window(t,.15,.37,.69,.885)
	var feed=smoothstep(.37,.675,t)
	var path=Vector3(.218,-.445,.108).lerp(bolt.basis.z*.004,feed)+Vector3(.047,.226,.036)*sin(PI*feed)
	for i in range(2):
		var hull=model.get_node("HullL" if i==0 else "HullR")
		var spent=i<w.capacity-ammo
		hull.transform=bolt.transform
		hull.visible=open>.12 and (not spent or t<.25 or t>=.37)
		if spent and t>=.37 and feed<1.:hull.position+=path
	var contact=bolt.transform*Vector3(-.023 if ammo==1 else .0,.055,.067)
	grip.position=grip.position.lerp(contact+path,reach)
	grip.rotation.z=.32*reach
	offset=Vector3(-.036,.018,-.096)*k+Vector3(0.,-.027,0.)*open
	turn=Vector3(.194,.59,-.21)*k+Vector3(.08,0.,0.)*open

	var snap=window(t,.82,.9,.91,.995)
	offset.y+=snap*.015
	turn.x+=snap*.06

# Elbows stay below the frustum. Each sleeve fits the current wrist, including
# the hinge, recoil, sprint and shoulder transitions. Never expose an end cap.
func fit_sleeves():
	if not left_arm or not right_arm:return
	var camera_to_model=(model.get_parent().transform*model.transform).affine_inverse()
	sleeve(left_arm,support.transform*Vector3(-.14,-.15,-.453),camera_to_model*Vector3(-.34,-.54,-.082))
	sleeve(right_arm,grip.transform*Vector3(.164,-.103,.13),camera_to_model*Vector3(.42,-.52,-.06))
func sleeve(arm,wrist,elbow):
	var axis=elbow-wrist
	var direction=axis.normalized()
	var up=Vector3.UP if absf(direction.y)<.985 else Vector3.RIGHT
	var frame=Basis.looking_at(-direction,up)
	frame.z*=maxf(.72,axis.length()/.56)
	arm.transform=Transform3D(frame,wrist)
