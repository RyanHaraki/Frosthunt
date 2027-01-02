extends Skeleton3D
const WaterPose=preload("res://scripts/animals/water_pose.gd")
const Limbs=preload("res://scripts/spino/limbs.gd")
const HEAD=Vector3(0,2.82,-3.45)
const JAW=Vector3(0,2.56,-3.59)
const CENTER=Vector3(0,2.3,0)
const NECK=Vector3(0,2.37,-1.79)
static var mesh:ArrayMesh
static var skin:Skin
var land
var ground_samples=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
var head=Node3D.new()
var body_frame=Transform3D.IDENTITY
var coat=ShaderMaterial.new()
var hide_mesh=MeshInstance3D.new()

func _init():
	if mesh==null:
		mesh=preload("res://scripts/spino/shape.gd").new().build()
		skin=Skin.new()
		for i in 25:skin.add_bind(i,Transform3D.IDENTITY)
	for i in 25:add_bone("spino_%d"%i)
	head.name="Head"
	add_child(head)
	head.position=HEAD
	coat.shader=preload("res://scripts/spino/hide.gdshader")
	coat.set_shader_parameter("scales",preload("res://models/raptor/cinder/scales.res"))
	coat.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
	hide_mesh.name="Hide"
	hide_mesh.mesh=mesh
	hide_mesh.material_override=coat
	hide_mesh.skin=skin
	hide_mesh.skeleton=^".."
	hide_mesh.custom_aabb=AABB(Vector3(-4,-1,-6),Vector3(8,7,15))
	add_child(hide_mesh)

func _around(pivot:Vector3,turn:Basis)->Transform3D:
	return Transform3D(turn,pivot-turn*pivot)

func pose(time:float,speed:float,alert:float,calling:float,phase:=-1.,head_yaw:=0.,_fore_speed:=-1.,wade:=0.,swim:=0.,tail_lift:=0.,attack:=0.,claw:=0.,bank_pitch:=0.):
	var stride=Limbs.stride(speed)
	if phase<0.:phase=time*TAU*speed/stride
	var walk=smoothstep(0.,1.3,speed)
	var run=Limbs.run(speed)
	var breath=sin(1.57*time)
	var sway=sin(phase)*walk
	var bob=-(.066+.055*run)*walk*cos(2.*phase-TAU*Limbs.stance(run))
	bob=lerpf(bob,WaterPose.bob(phase),swim)
	var lift=Vector3(.086*sway,.021*breath+bob-(.30+.075*attack)*(1.-swim),0)
	var roll=lerpf(.035*sway,WaterPose.roll(phase),swim)
	var fish=(1.-alert)*(1.-walk)*(1.-calling)
	var pitch=lerpf(.012-.042*run-.075*fish-.044*attack,.087,swim)
	var hip=Vector3(0,2.4,.87)
	body_frame=_around(hip,Basis(Vector3.BACK,roll)*Basis(Vector3.UP,.043*sway)*Basis(Vector3.RIGHT,pitch))
	body_frame.origin+=lift
	set_bone_pose(0,body_frame)
	# Keep the upper jaw at the waterline when biting a swimmer.
	var dip=attack*(1.-.82*swim)
	var neck_pitch=bank_pitch+.033*breath+.041*walk*cos(2.*phase)-fish*lerpf(.421,.3,swim)+.19*calling-.21*dip
	var yaw=head_yaw+.056*sin(.8*time)
	var neck=_around(NECK,Basis(Vector3.UP,yaw*.57)*Basis(Vector3.RIGHT,neck_pitch))
	var gaze=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,bank_pitch-.055+.023*breath-.427*fish+.24*calling-.15*dip-pitch+.093*swim)
	var skull=body_frame*Transform3D(gaze,neck*HEAD-gaze*HEAD)
	set_bone_pose(1,body_frame*_around(NECK,Basis(Vector3.UP,yaw*.22)*Basis(Vector3.RIGHT,neck_pitch*.66)))
	set_bone_pose(2,body_frame*neck)
	set_bone_pose(3,skull)
	head.transform=skull.translated_local(HEAD)
	var gape=.022+.016*breath+maxf(.44*calling,maxf(.39*attack,.16*fish))
	set_bone_pose(4,skull*_around(JAW,Basis(Vector3.RIGHT,-gape)))
	eyelids(skull,1.-smoothstep(.009,.111,absf(fposmod(time+sin(.65*time)*.45,5.1)-4.5)))
	# Propagate a lateral wave to the paddle. The sail only flexes at its base.
	var sweep=lerpf(.043*sin(.87*time)+.085*walk*sin(phase-.92),WaterPose.sweep(phase),swim)
	var flick=lerpf(.13*sin(.87*time-.85)+.12*walk*sin(phase-2.1),WaterPose.sweep(phase-1.36)*1.76,swim)
	var base=body_frame*_around(Vector3(0,2.34,1.5),Basis(Vector3.UP,sweep)*Basis(Vector3.RIGHT,-pitch-tail_lift-.04*swim))
	set_bone_pose(5,base)
	set_bone_pose(6,base*_around(Vector3(0,2.2,4.15),Basis(Vector3.UP,flick)*Basis(Vector3.RIGHT,.045*sin(time+phase))))
	for s in [-1.,1.]:
		var ph=phase+(PI if s>0. else 0.)
		_leg(7 if s<0. else 11,s,ph,walk,run,stride,wade,swim,true,0.)
		_leg(15 if s<0. else 19,s,ph+Limbs.fore_phase(run),walk,run,stride,wade,swim,false,claw if s<0. else 0.)

# Sample the bed in local space, including the tilt of the entire rig.
func _bed(point:Vector3)->float:
	var sample=global_transform*point
	return (global_transform.affine_inverse()*land.floor_at(sample)).y

func _leg(b:int,s:float,phase:float,walk:float,run:float,stride:float,wade:float,swim:float,rear:bool,claw:float):
	var hip=Limbs.joint(0,s,rear)
	var knee=Limbs.joint(1,s,rear)
	var ankle=Limbs.joint(2,s,rear)
	var heel=Limbs.joint(3,s,rear)
	var cycle=fposmod(phase/TAU,1.)
	var stance=Limbs.stance(run)
	var swing=maxf(0.,(cycle-stance)/(1.-stance))
	var reach=walk*stride*stance*(minf(cycle/stance,1.)-.5-smoothstep(0.,1.,swing))
	var lift=walk*(.28+.29*run+.16*wade)*sin(PI*swing)
	var target=Vector3(heel.x,.185 if rear else .119,heel.z+reach)
	var slot=(b-7)>>2
	if land:
		var sample=Vector2.ZERO
		if swim<1. and not (land.district and land.district.on_deck(global_position)):
			var back=_bed(target)
			var width=.72 if rear else .18
			var front=_bed(target+Vector3.FORWARD*width)
			sample=Vector2(clampf(back,-.53,.53),clampf(atan2(front-back,width),-.5,.5))
		ground_samples[slot]=sample
	var slope=ground_samples[slot].y
	target.y+=ground_samples[slot].x*(1.-swim)
	if rear:target.x+=s*.205*lift
	target.y+=lift
	target=target.lerp(heel+Vector3(.22*s,0,0)+WaterPose.paddle(phase,2.3 if rear else 1.28),swim)
	var flex=-.37*lift-.38*reach if rear else .4*lift-.30*reach
	flex=lerpf(flex,-.52-.17*sin(phase) if rear else .32*sin(phase),swim)
	# A swipe frees only one arm. The opposite knuckle stays planted.
	if claw>0.:
		target=target.lerp(body_frame*Vector3(1.26*s,1.57,-3.02),claw)
		target.y+=.48*sin(claw*PI)
		flex=lerpf(flex,1.04,claw)
	var foot=Transform3D(Basis.IDENTITY,target-heel)
	var hock=foot*_around(heel,Basis(Vector3.RIGHT,flex))
	var start=body_frame*hip
	var end=hock*ankle
	# Both limb chains use two-link inverse kinematics. Move the shoulder
	# blade slightly at full extension, keeping the planted hand fixed.
	var a=knee.distance_to(hip)
	var length=ankle.distance_to(knee)
	start=start.move_toward(end,maxf(0.,start.distance_to(end)-a-length+.004))
	var axis=end-start
	var distance=clampf(axis.length(),absf(a-length)+.001,a+length-.001)
	axis=axis.normalized()
	var offset=(a*a-length*length+distance*distance)/(2.*distance)
	var bow=sqrt(maxf(0.,a*a-offset*offset))
	var direction=1. if rear else -1.
	var bend=Vector3.RIGHT.cross(axis).normalized()*direction
	var middle=start+axis*offset+bend*bow
	var local=body_frame.affine_inverse()*middle
	var rib=Geometry3D.get_closest_point_to_segment(local,Limbs.CHEST,Limbs.HIP)
	var min_x=sqrt(maxf(0.,pow(Limbs.RADIUS+(.29 if rear else .225),2.)-pow(local.y-rib.y,2.)-pow(local.z-rib.z,2.)))
	var outward=clampf((min_x-absf(local.x))/maxf(.001,bow),0.,.83)
	if not rear:
		# When the elbow and knee approach during opposite strokes, turn
		# the elbow outward until their skin envelopes clear each other.
		var other=get_bone_pose(b-8)*Limbs.joint(1,s,true)
		var gap=middle.distance_to(other)
		outward=maxf(outward,.86*(1.-smoothstep(.18,1.24,gap)))
	middle=start+axis*offset+bend.rotated(axis,asin(outward)*s*direction)*bow
	var thigh=Basis(Quaternion((knee-hip).normalized(),(middle-start).normalized()))
	var shank=Basis(Quaternion((ankle-knee).normalized(),(end-middle).normalized()))
	set_bone_pose(b,Transform3D(thigh,start-thigh*hip))
	set_bone_pose(b+1,Transform3D(shank,middle-shank*knee))
	set_bone_pose(b+2,hock)
	# Roll onto the knuckle pad. Fold the fingers back to keep the
	# pointed tips off the ground, opening them for a slash or stroke.
	var toes=slope-.69*lift if rear else slope-1.66+.23*lift
	toes=lerpf(toes,flex,maxf(swim,claw))
	set_bone_pose(b+3,foot*_around(heel,Basis(Vector3.RIGHT,toes)))

func eyelids(skull:Transform3D,blink:float):
	for i in 2:
		var lid=Vector3(.273*(1. if i else -1.),2.891,-3.706)
		set_bone_pose(23+i,skull*_around(lid,Basis.from_scale(Vector3(1.-.84*blink,1.-.97*blink,1.))))
