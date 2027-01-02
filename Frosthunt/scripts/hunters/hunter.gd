extends Node3D
# One animation controller for all multiplayer skins. Model units are metres.
const MODELS=[
	preload("res://models/hunter/ranger.glb"),preload("res://models/hunter/scout.glb"),
	preload("res://models/hunter/veteran.glb"),preload("res://models/hunter/tracker.glb")]
const NAMES=["Ranger","Scout","Veteran","Tracker"]
const SHOULDER=[.215,.19565,.23435,.2064]
const OFFSET=Vector3(.108,1.289,-.064)
const UP=Vector3.UP
const RIGHT=Vector3.RIGHT
var skin_id:int
var sk:Skeleton3D
var bones={}
var voice_icon=Sprite3D.new()
var optics=Node3D.new()
var scanner=Node3D.new()
var caller
var handset
var radio_pose=0.
var call_pose=0.
var velocity=Vector3.ZERO
var previous=Vector3.ZERO
var clock=0.
var cycle=0.
var crouch=0.
var focus=0.
var look=0.
var gun_pose=0.
var bino_pose=0.
var scan_pose=0.
var recoil=0.
var reload_time=0.
var reload_duration=0.
var last_reload=0.
var rag
var posed=false
var model:Node3D
var tucked=0.
var held_bounds:AABB
var last_held_id=0

# World models carry a baked hand offset. Measure once per equipment change
# to fit the stock to the shoulder and check the actual muzzle for clearance.
func measure_held(held):
	last_held_id=held.get_instance_id()
	held_bounds=AABB(OFFSET,Vector3.ZERO)
	var local_space=held.global_transform.affine_inverse()
	for part in held.find_children("*","MeshInstance3D"):
		if part.mesh and part.owner==held:
			held_bounds=held_bounds.merge(local_space*part.global_transform*part.get_aabb())
	held_bounds.position-=OFFSET


func head_position():
	return sk.global_transform*sk.get_bone_global_pose(bones.Head).origin

func overhead_position():
	return head_position()+UP*.32

func show_voice(active,camera,land):
	# The billboard can clear a low wall even when the hunter is completely hidden.
	# Check the animated head first. Depth testing still masks the icon itself.
	if active:
		var eye=camera.global_position
		var head=head_position()
		active=land.clear_line(eye,head) and not land.screened(eye,head)
	voice_icon.visible=active
	if not active:return
	voice_icon.global_position=overhead_position()
	# Keep a 26 px icon at normal viewing distances. Let it shrink near the hearing limit.
	var depth=camera.global_basis.z.dot(camera.global_position-voice_icon.global_position)
	voice_icon.pixel_size=clampf(depth*tan(deg_to_rad(camera.fov*.5)),.01,20.)/360.*26./voice_icon.texture.get_height()

func setup(index):
	voice_icon.name="VoiceIcon"
	voice_icon.texture=preload("res://textures/ui/microphone.svg")
	voice_icon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	voice_icon.offset.y=voice_icon.texture.get_height()*.5
	# Write depth only inside the mic so distant foliage cannot draw over it.
	voice_icon.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
	voice_icon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	voice_icon.hide()
	add_child(voice_icon)
	skin_id=index
	model=MODELS[index].instantiate()
	add_child(model)
	sk=model.get_node("Hunter/Skeleton3D")
	for i in sk.get_bone_count():bones[sk.get_bone_name(i)]=i
	var mesh=sk.get_node("Outfit")
	var mat=mesh.mesh.surface_get_material(0).duplicate()
	mat.roughness=1.
	mat.metallic_specular=0.
	mesh.material_override=mat
	mesh.extra_cull_margin=1.2
	previous=position
	clock=index*1.96
	add_child(optics)
	add_child(scanner)
	for s in [-1,1]:
		for ring in [[.039,.13,-.04,"35382a"],[.046,.065,-.122,"171b16"],[.041,.008,-.158,"55888e"],[.029,.04,.042,"211b19"]]:
			var tube=CylinderMesh.new()
			tube.top_radius=ring[0]
			tube.bottom_radius=ring[0]
			tube.height=ring[1]
			tube.radial_segments=8
			tube.rings=0
			part(optics,tube,Vector3(.048*s,0,ring[2]),ring[3]).rotation.x=PI/2
	box(optics,Vector3(.067,.03,.05),Vector3.ZERO,"5d5033")
	box(scanner,Vector3(.13,.172,.055),Vector3.ZERO,"505136")
	box(scanner,Vector3(.105,.106,.009),Vector3(0,.016,.03),"9faf64")
	box(scanner,Vector3(.013,.09,.013),Vector3(.045,.12,0),"322f28")

func box(root,size_,at,color):
	var cube=BoxMesh.new()
	cube.size=size_
	part(root,cube,at,color)

func part(root,mesh,at,color):
	var node=MeshInstance3D.new()
	node.mesh=mesh
	node.position=at
	node.material_override=StandardMaterial3D.new()
	node.material_override.albedo_color=Color(color)
	node.material_override.roughness=1.
	root.add_child(node)
	return node

# Solve a two-link limb in character space. The pole chooses the knee/elbow side.
func limb(upper,lower,end,start,target,pole,a,b,parent,tip):
	var delta=target-start
	var length=clampf(delta.length(),absf(a-b)+.002,a+b-.001)
	var axis=delta.normalized()
	var along=(length*length+a*a-b*b)/(2.*length)
	var joint=axis*along+pole.slide(axis).normalized()*sqrt(maxf(0.,a*a-along*along))
	var top=Quaternion(Vector3.DOWN,joint.normalized())
	var bottom=Quaternion(Vector3.DOWN,(axis*length-joint).normalized())
	sk.set_bone_pose_rotation(bones[upper],parent.inverse()*top)
	sk.set_bone_pose_rotation(bones[lower],top.inverse()*bottom)
	sk.set_bone_pose_rotation(bones[end],bottom.inverse()*tip)

var vaporized=false
var paddle=0.
func step_pose(dt,u,w,land=null,blocked=Callable(),plasma_fx=null):
	if u.hp<=0:
		var prop=get_node_or_null("Held")
		if prop:prop.hide()
		if rag or vaporized:return
		# Local deaths and peers who join late have no last animated pose.
		if not posed:
			crouch=float(u.low)
			gun_pose=float(u.gear==1)
			animate_pose(dt,u,w,land,blocked)
		optics.hide()
		scanner.hide()
		if caller:caller.hide()
		if handset:handset.hide()
		radio_pose=0.
		call_pose=0.
		if u.has("vapor"):
			vaporized=true
			hide()
			# A local player's skeleton first enters the tree on death.
			if not posed and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
			if vaporized:plasma_fx.disintegrate(model,u.vapor==2)
			return
		sk.get_node("Outfit").extra_cull_margin=12.
		rag=preload("res://scripts/hunters/fall.gd").new()
		add_child(rag)
		rag.start(self,land,velocity,u.get("death_impulse",Vector3.ZERO),u.get("lift",0.))
		return
	if vaporized:
		vaporized=false
		show()
	if rag:
		rag.queue_free()
		rag=null
		sk.reset_bone_poses()
		sk.get_node("Outfit").extra_cull_margin=1.2
		velocity=Vector3.ZERO
		previous=position
	posed=true
	animate_pose(dt,u,w,land,blocked)

func animate_pose(dt,u,w,land,blocked):
	var shift=position-previous
	previous=position
	shift.y=0.
	if shift.length()>2.:
		velocity=Vector3.ZERO
		shift=Vector3.ZERO
	velocity=velocity.lerp(shift/maxf(dt,.001),1.-exp(-dt*14.))
	var speed=velocity.length()
	var moving=smoothstep(.04,1.5,speed)
	var run=smoothstep(4.4,7.,speed)
	var local=transform.basis.inverse()*velocity.normalized()
	local.x*=.30
	clock+=dt
	crouch=move_toward(crouch,float(u.low),dt*4.2)
	var swimming=land and land.hunter_swimming(u.p)
	paddle=1. if u.has("drag") else move_toward(paddle,float(swimming),dt*5.)
	var calling=u.get("calling",false) and u.hp>0 and not swimming
	var radio=u.get("radio_held",false) and u.hp>0 and not swimming
	radio_pose=move_toward(radio_pose,float(radio),dt*4.)
	var scan=u.get("scanning",false) and not calling and not swimming
	call_pose=move_toward(call_pose,float(calling),dt*4.)
	var equipped=u.gear==1 and not scan and not calling and not swimming
	var aiming=u.get("aiming",false) and equipped
	look=lerpf(look,clampf(u.get("pitch",0.),-1.,1.),1.-exp(-dt*17.))
	focus=move_toward(focus,float(aiming),dt*5.)
	gun_pose=move_toward(gun_pose,float(equipped),dt/w.draw_time())
	bino_pose=move_toward(bino_pose,float(u.gear==2 and not scan and not calling and not swimming),dt*4.)
	scan_pose=move_toward(scan_pose,float(scan),dt*5.)
	# The caller takes both hands. Finish putting away even a heavy rifle before it rises.
	var other_pose=1.-smoothstep(0.,.32,maxf(call_pose,radio_pose))
	gun_pose=minf(gun_pose,minf(other_pose,1.-paddle))
	bino_pose=minf(bino_pose,other_pose)
	scan_pose=minf(scan_pose,other_pose)
	if u.reload>last_reload+.001:
		reload_duration=u.reload if last_reload>0. else w.reload_first
	reload_time=clampf(1.-u.reload/maxf(.01,reload_duration),0.,1.)
	last_reload=u.reload
	var load_blend=sin(PI*reload_time)
	var dead=u.hp<=0
	recoil=move_toward(recoil,0.,dt*5.4)
	cycle=fmod(cycle+shift.length()*PI/lerpf(1.35+run*.65,.94,crouch),TAU)
	var swing=sin(cycle)*moving
	var breath=sin(clock*2.55)*.006
	var drop=crouch*.46
	var hips=Vector3(.03*swing,.93-drop-.07*moving-.03*run+.034*absf(swing),crouch*.145)
	hips=hips.lerp(Vector3(.028*swing,.97+.025*sin(clock*3.),.19*moving),paddle)
	var twist=-.42*gun_pose+.13*swing*(1.-gun_pose)
	var lean=-.055-.49*crouch-.27*run+.36*look
	lean=lerpf(lean,-.09-.37*moving,paddle)
	var spine=Quaternion(UP,twist)*Quaternion(RIGHT,lean)
	var head=Quaternion(RIGHT,clampf(look-.075*scan_pose-.22*call_pose,lean-.60,lean+.82))*Quaternion(UP,.11*sin(clock*.87)*(1.-maxf(gun_pose,bino_pose)))
	sk.set_bone_pose_rotation(bones.Hips,Quaternion.IDENTITY)
	sk.set_bone_pose_position(bones.Hips,hips)
	sk.set_bone_pose_rotation(bones.Spine,spine)
	sk.set_bone_pose_rotation(bones.Head,spine.inverse()*head)
	var waist=hips+UP*.085
	var neck=waist+spine*Vector3(0,.55,-.014)
	var eye=neck+head*Vector3(0,.055,-.106)
	optics.visible=bino_pose>.02 and not dead
	optics.quaternion=head
	optics.position=(waist+Vector3(0,.07,-.26)).lerp(eye+head*Vector3(0,0,-.071),bino_pose)
	scanner.visible=scan_pose>.02 and not dead
	scanner.position=waist+Vector3(-.06,.01+.31*scan_pose,-.32)
	scanner.rotation.x=-.55
	if radio and not handset:
		handset=preload("res://scripts/ui/field_radio.gd").new()
		handset.world_model=true
		handset.scale=Vector3.ONE*.17
		add_child(handset)
	if handset:
		handset.visible=radio_pose>=.5 and not dead
		handset.position=waist+spine*Vector3(.19,.38,0)+Quaternion(RIGHT,look*.5)*Vector3(0,breath-.48*(1.-radio_pose),-.34)
		handset.rotation=Vector3(-.25+.5*look,-.2,.1)
	if calling and not caller:
		caller=preload("res://scripts/ui/field_caller.gd").new()
		caller.world_model=true
		caller.scale=Vector3.ONE*.129
		add_child(caller)
	var grip_pose=smoothstep(.25,.5,call_pose)
	if caller:
		caller.visible=call_pose>=.5 and not dead
		caller.power=move_toward(caller.power,float(call_pose>.63),dt*5.)
		caller.screen.material_override.set_shader_parameter("power",caller.power)
		caller.position=waist+spine*Vector3(0,.355,0)+Quaternion(RIGHT,look*.5)*Vector3(0,-.075+breath-.50*(1.-call_pose),-.4)
		caller.rotation.x=-.64+.5*look
	var sidearm=w.energy_bolt or w.resource_path.ends_with("pistol.tres")
	var held=get_node_or_null("Held")
	if held and held.get_instance_id()!=last_held_id:measure_held(held)
	var size=.79 if sidearm else (.68 if w.scoped else .74)
	var stock=held_bounds.end.z*size
	# Keep the butt beside the cheek as the torso bends in a crouch.
	var shoulder=waist+spine*Vector3(0,.40,0)
	var tilt=Quaternion(RIGHT,look*.85)
	var distance_to_grip=.432 if sidearm else .09+stock
	var grip=Vector3(.096 if sidearm else .121,-.14+breath,-distance_to_grip)
	var sight=Vector3(.078 if sidearm else .121,.036 if w.scoped else .089,-distance_to_grip)
	grip=grip.lerp(sight,focus)
	grip+=Vector3(.02*load_blend,-.085*load_blend,.075*load_blend)
	grip.y-=.23*(1.-gun_pose)+run*.106
	var base=shoulder+tilt*grip
	var angles=Vector3(look*.85-.32*(1.-focus)-run*.38+.16*recoil+.46*load_blend,.43*(1.-focus)+.22*run,-.47*load_blend)
	var rotation_=Basis.from_euler(angles)
	base+=rotation_*Vector3(0,.018*recoil,.06*recoil)
	if held:
		held.visible=gun_pose>.12 and not dead
		var obstructed=false
		if held.visible and blocked.is_valid():
			var muzzle=base+rotation_*Vector3(0,.015,size*held_bounds.position.z-.055)
			obstructed=blocked.call(to_global(shoulder),to_global(muzzle))
		# Pull in immediately, then ease back out. The hands follow the grip.
		tucked=1. if obstructed else move_toward(tucked,0.,dt*5.)
		if tucked>0.:
			base=base.lerp(waist+Vector3(.22,.295+.129*crouch,-.183),tucked)
			rotation_=rotation_.slerp(Basis.from_euler(Vector3(-1.551,.21,0)),tucked)
		var scaled=rotation_.scaled(Vector3.ONE*size)
		held.transform=Transform3D(scaled,base-scaled*OFFSET)
	for s in [-1,1]:
		var k="R" if s==1 else "L"
		var phase=cycle+(PI if s==-1 else 0.)
		var stride=sin(phase)*moving
		var lift=maxf(0.,cos(phase))*moving
		var foot=Vector3(.148*s,.09,.054*s)+local*stride*(.336+.086*run-.117*crouch)
		if u.get("lift",0.)>.01:
			foot+=Vector3(0,.12+.05*s,.13*s)*smoothstep(0.,.45,u.lift)
		elif land:
			var sample=transform*foot
			foot.y+=clampf(land.h(sample.x,sample.z)-position.y,-.16,.16)
		foot.y+=lift*(.154+.125*run-.057*crouch)
		var kick=sin(phase+clock*1.8)
		foot=foot.lerp(hips+Vector3(.18*s,-.69+.24*moving+.09*kick,.18+.32*moving-.10*kick),paddle)
		var ankle=Quaternion(RIGHT,.34*lift*sin(phase)-.69*paddle)*Quaternion(UP,-s*.1)
		limb("Thigh"+k,"Shin"+k,"Foot"+k,hips+Vector3(s*.103,-.025,0),foot,Vector3(.33*s,0,-1),.42,.42,Quaternion.IDENTITY,ankle)
		var root=waist+spine*Vector3(SHOULDER[skin_id]*s,.355,0)
		var idle=root+Vector3(.083*s,-.555+.112*run+.07*crouch,.23*stride-.086-.14*run)
		var wrist=Vector3(.028,-.054,.036) if s==1 else Vector3(-.032,-.058,-.228*size)
		if sidearm and s<0:wrist=Vector3(-.055,-.068,-.023)
		if w.resource_path.ends_with("thompson.tres") and s<0:wrist.z=-.244*size
		var target=base+rotation_*wrist
		if s<0 and not sidearm and tucked>0.:
			target=target.lerp(waist+Vector3(.042,.18,-.236),tucked)
		if s<0 and u.reload>0:
			var reach=sin(PI*smoothstep(.06,.69,reload_time))
			target=target.lerp(waist+Vector3(-.18,.023,-.15),reach)
			target=target.lerp(base+rotation_*Vector3(-.038,-.104,-.106),sin(PI*smoothstep(.52,1.,reload_time)))
		target=idle.lerp(target,gun_pose)
		target=target.lerp(optics.position+head*Vector3(s*.105,-.018,.016),bino_pose)
		target=target.lerp(scanner.position+Vector3(.085*s,-.037,0),scan_pose)
		var palm=Quaternion(RIGHT,1.36+look*.75)
		if equipped:
			palm=rotation_.get_rotation_quaternion()*Quaternion(RIGHT,1.36)
			if s<0 and not sidearm:palm=palm.slerp(Quaternion(UP,-1.38)*Quaternion(RIGHT,1.47),tucked)
		if call_pose>0.:
			var grip_angle=caller.quaternion
			target=target.lerp(caller.position+grip_angle*Vector3(.145*s,-.078,.014),grip_pose)
			palm=palm.slerp(grip_angle*Quaternion(RIGHT,2.96),grip_pose)
		var amount=maxf(maxf(gun_pose,grip_pose),maxf(bino_pose,scan_pose))
		if radio_pose>0. and s>0:
			var hand_grip=smoothstep(.1,.5,radio_pose)
			target=target.lerp(handset.position+handset.quaternion*Vector3(.044,-.044,.01),hand_grip)
			palm=palm.slerp(handset.quaternion*Quaternion(RIGHT,2.96),hand_grip)
			amount=maxf(amount,hand_grip)
		var tip=Quaternion(RIGHT,.24-.41*stride).slerp(palm,amount)
		if paddle>0.:
			var stroke=phase+clock*1.8*(1.-moving)
			var reach=Vector3(s*(.225+.12*sin(stroke)),-.07+.12*cos(stroke),-.17-.27*cos(stroke))
			if u.has("drag"):
				reach=Vector3(-s*.19,.05,-.53) if s>0 else Vector3(-.24,.15+.27*sin(u.drag*11.),-.28)
			target=target.lerp(root+reach,paddle)
			tip=tip.slerp(Quaternion(RIGHT,.96),paddle)
		limb("Arm"+k,"Fore"+k,"Hand"+k,root,target,Vector3(s*.74,-1.,.36),.30,.28,spine,tip)

# Solve in a frame facing the attacker. Keep the hunter's own yaw intact,
# so a death here can start the ragdoll from the last struggle pose.
func pin(elapsed:float,facing:float,recovery:float):
	var fall=smoothstep(0.,.29,elapsed)
	var rise=smoothstep(.29,1.,recovery)
	var weight=fall*(1.-rise)
	if weight<=0.:return
	for prop in [get_node_or_null("Held"),optics,scanner,caller,handset]:
		if prop:prop.hide()
	var sit=smoothstep(0.,.54,recovery)
	var brace=sin(PI*smoothstep(0.,.82,recovery))
	var struggle=1.-sit
	var beat=TAU*(elapsed-.4)/.75
	var bite=pow(maxf(0.,cos(beat)),6.)*struggle
	var heave=sin(beat)*struggle
	var turn=Quaternion(UP,wrapf(facing+PI-rotation.y,-PI,PI)*smoothstep(0.,.23,elapsed)*(1.-smoothstep(.5,1.,recovery)))
	var upright=sk.get_bone_pose_position(bones.Hips)
	var hips=upright.lerp(Vector3(.03*heave,.174+.027*bite,.12+.08*brace),weight)
	var pelvis=Quaternion(RIGHT,.91*weight*(1.-sit))
	var spine=Quaternion(RIGHT,(1.42+.068*heave+.086*bite)*weight*(1.-sit)-.44*brace)
	spine*=Quaternion(UP,.15*heave*weight-.27*brace)
	var waist=hips+pelvis*(UP*.085)
	sk.set_bone_pose_position(bones.Hips,turn*hips)
	sk.set_bone_pose_rotation(bones.Hips,turn*pelvis)
	sk.set_bone_pose_rotation(bones.Spine,pelvis.inverse()*spine)
	sk.set_bone_pose_rotation(bones.Head,Quaternion(RIGHT,(-.33+.24*bite)*weight)*Quaternion(UP,.36*heave*weight))
	for s in [-1,1]:
		var k="R" if s==1 else "L"
		var kick=.5+.5*sin(elapsed*11.+s*1.67)
		var foot=Vector3(.16*s,.09,.055*s)
		foot=foot.lerp(Vector3(.25*s,.102+.11*kick,-.665+.22*kick),weight*struggle)
		foot+=Vector3(.07*s,0.,.13*s-.14)*brace
		var ankle=Quaternion(RIGHT,(.72-.41*kick)*weight*struggle)
		limb("Thigh"+k,"Shin"+k,"Foot"+k,hips+pelvis*Vector3(s*.103,-.025,0),foot,Vector3(.4*s,weight,-1.),.42,.42,pelvis,ankle)
		var root=waist+spine*Vector3(SHOULDER[skin_id]*s,.355,0)
		var push=Vector3(s*(.21+.065*heave),.72+.12*sin(beat+s)-.155*bite,.21+.095*s*heave)
		var plant=Vector3(.39*s,.085,.24) if s<0 else root+Vector3(.11,-.16,-.46)
		var hand=(root+Vector3(.08*s,-.55,-.09)).lerp(push,weight)
		hand=hand.lerp(plant,brace)
		var palm=Quaternion(RIGHT,(2.62*struggle+1.22*brace)*weight)
		limb("Arm"+k,"Fore"+k,"Hand"+k,root,hand,Vector3(s,-.28,.35),.30,.28,spine,palm)

const IMPACT=preload("res://scripts/impact.gd")
var skin_hits=[]
func set_hits(hits):
	skin_hits=hits
	var outfit=sk.get_node("Outfit")
	IMPACT.overlay(outfit,hits,sk)
	if hits.is_empty():
		if sk.skeleton_updated.is_connected(update_hits):sk.skeleton_updated.disconnect(update_hits)
	else:
		if not sk.skeleton_updated.is_connected(update_hits):sk.skeleton_updated.connect(update_hits)

func update_hits():
	IMPACT.upload(sk.get_node("Outfit").material_overlay,skin_hits,sk)
