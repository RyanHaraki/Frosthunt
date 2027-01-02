extends Skeleton3D
const WaterPose=preload("res://scripts/animals/water_pose.gd")
const Limbs=preload("res://scripts/paras/limbs.gd")

# Limb order: thigh, shank, hock, foot for each hind leg, then both forelegs.
const HEAD := Vector3(0,2.75,-2.85)
const JAW := Vector3(0,2.563,-2.914)
const NECK := Vector3(0,1.91,-1.315)
const CENTER := Vector3(0,1.85,0)
static var mesh: ArrayMesh
static var skin: Skin
var head := Node3D.new()
var body_frame := Transform3D.IDENTITY
var coat := ShaderMaterial.new()
var hide_mesh := MeshInstance3D.new()

func _init() -> void:
	if mesh == null:
		mesh = preload("res://scripts/paras/shape.gd").new().build()
		skin = Skin.new()
		for i in 25:
			skin.add_bind(i,Transform3D.IDENTITY)
	for i in 25:
		add_bone("para_%d" % i)
	head.name = "Head"
	add_child(head)
	head.position = HEAD
	coat.shader = preload("res://scripts/paras/hide.gdshader")
	coat.set_shader_parameter(&"scales",preload("res://models/raptor/cinder/scales.res"))
	coat.set_shader_parameter(&"atlas",preload("res://models/paras/hide.png"))
	hide_mesh.name = "Hide"
	hide_mesh.mesh = mesh
	hide_mesh.material_override = coat
	hide_mesh.skin = skin
	hide_mesh.skeleton = ^".."
	hide_mesh.custom_aabb = AABB(Vector3(-2.5,-.5,-4.25),Vector3(5.,4.75,9.65))
	add_child(hide_mesh)

func _around(pivot:Vector3, turn:Basis) -> Transform3D:
	return Transform3D(turn,pivot-turn*pivot)

func pose(time: float, speed: float, alert: float, calling: float, phase := -1., head_yaw := 0., fore_speed := -1., wade := 0., swim := 0., tail_lift := 0., sniff := 0.) -> void:
	var stride := Limbs.stride(speed)
	if phase < 0.:
		phase = time*TAU*speed/stride
	var walk := smoothstep(0.,.85,speed)
	var run := Limbs.run(speed)
	var upright := Limbs.biped(speed if fore_speed < 0. else fore_speed)*(1.-swim)
	var breath := sin(2.1*time)
	var bob := (.049+.068*run)*walk*sin(phase*2.0-.86)
	var swaying := walk*sin(phase)
	# The pelvis sinks under the loaded leg and rises between contacts.
	bob = lerpf(bob,-.096*cos(2.*phase-TAU*Limbs.stance(run)),upright*walk)
	bob = lerpf(bob,WaterPose.bob(phase),swim)
	var height := 1.85 + bob + .017*breath
	var rotation_basis := Basis(Vector3.BACK,lerpf(.029*swaying,WaterPose.roll(phase),swim))*Basis(Vector3.UP,.036*swaying)
	body_frame = Transform3D(rotation_basis,Vector3(.058*swaying,height,0)-rotation_basis*CENTER)
	var pitch := .205*smoothstep(.38,1.,upright) + .04*alert*(1.-walk)*(1.-upright)
	pitch = lerpf(pitch,.048,swim)
	body_frame *= _around(Vector3(0,1.96,.7),Basis(Vector3.RIGHT,pitch))
	set_bone_pose(0,body_frame)
	var raised := maxf(wade,maxf(maxf(alert,calling),walk*.89))
	var bend := lerpf(-1.075 + .038*sin(3.*time),.038+.17*calling,raised)
	bend += .105*sniff+.021*breath+.054*walk*cos(2.*phase)-.12*upright
	var yaw := (head_yaw+.076*sin(.85*time))
	var neck := _around(NECK,Basis(Vector3.UP,yaw*.51)*Basis(Vector3.RIGHT,bend))
	var pivot := neck*HEAD
	var tilt := lerpf(-.904,-.055,raised)+.2*sniff+.32*calling+.043*breath
	var gaze := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt-pitch)
	var skull := Transform3D(gaze,pivot-gaze*HEAD)
	set_bone_pose(1,body_frame*_around(NECK,Basis(Vector3.UP,yaw*.195)*Basis(Vector3.RIGHT,bend*.79)))
	set_bone_pose(2,body_frame*neck)
	set_bone_pose(3,body_frame*skull)
	head.transform = body_frame*Transform3D(gaze,pivot)
	var chewing := (1.-raised)*.049*(.5+.5*cos(7.*time))
	var gape := (chewing+.242*calling)
	set_bone_pose(4,body_frame*skull*_around(JAW,Basis(Vector3.RIGHT,-gape)))
	# Short blink, with the lids shut after a fall.
	var blink := 1.-smoothstep(.012,.128,absf(fposmod(time+sin(.7*time)*.47,4.83)-3.82))
	eyelids(body_frame*skull,blink)
	var tail := lerpf(.085*sin(1.14*time)+.12*walk*sin(phase-.83),WaterPose.sweep(phase),swim)
	# Counter the chest rotation at the root of the tail.
	var base := body_frame*_around(Vector3(0,2.,1.27),Basis(Vector3.UP,tail)*Basis(Vector3.RIGHT,-pitch-.065*upright-tail_lift))
	set_bone_pose(5,base)
	set_bone_pose(6,base*_around(Vector3(0,1.704,2.86),Basis(Vector3.UP,.15*sin(time*1.14-.93))*Basis(Vector3.RIGHT,.08*walk*sin(phase*2.-1.))))
	for side in [-1.,1.]:
		var ph := phase+(PI if side>0. else 0.)
		_leg(7 if side<0. else 11,side,true,ph,walk,run,stride,upright,wade,swim)
		_leg(15 if side<0. else 19,side,false,ph+Limbs.fore_phase(run),walk,run,stride,upright,wade,swim)

func _leg(b:int,s:float,rear:bool,phase:float,walk:float,run:float,stride:float,upright:float,wade:float,swim:float) -> void:
	var x := s*(Limbs.REAR if rear else Limbs.FRONT)
	var hip := Vector3(x,1.96,.7) if rear else Vector3(x,1.7,-1.069)
	var knee := Vector3(x,1.177,.23) if rear else Vector3(x,.91,-.83)
	var ankle := Vector3(x,.57,.94) if rear else Vector3(x,.247,-1.18)
	var heel := Vector3(x,.158,.724) if rear else Vector3(x,.121,-1.193)
	var cycle := fposmod(phase/TAU,1.)
	var stance := Limbs.stance(run)
	var swing := maxf(0.,(cycle-stance)/(1.-stance))
	var step_size := walk*stride*stance
	var reach := step_size*(minf(cycle/stance,1.)-.5-smoothstep(0.,1.,swing))
	var lift := walk*(.212+.206*run+.10*wade)*sin(PI*swing)
	var target := heel+Vector3(0,lift,reach)
	# Draw the forearms up against the chest. Once airborne, the wrists
	# move with the shoulder and swing slightly opposite the hind leg.
	var carry := 0.
	if not rear:
		carry = smoothstep(.45,1.,upright)
		var wrist := Vector3(s*(Limbs.FRONT+.10),.49,-1.49-.105*cos(phase-.5))
		target = target.lerp(body_frame*wrist,carry)
	if swim>0.:
		# Keep the recovering hock outside the rib cage.
		target = target.lerp(heel+Vector3(.18*s,0.,0.)+WaterPose.paddle(phase,1.85 if rear else 1.52),swim)
	var foot := Transform3D(Basis.IDENTITY,target-heel)
	var flex := (-.38*lift-.34*reach) if rear else .3*lift
	flex = lerpf(flex,-.54,carry)
	if swim>0.:flex = lerpf(flex,-.36-.18*sin(phase),swim)
	var hock := foot*_around(heel,Basis(Vector3.RIGHT,flex))
	# Solve the moving knee in the sagittal plane. Keep the knee stable when fully extended.
	var start := body_frame*hip
	# The shoulder glides with the foot while the forelimb bears weight.
	if not rear:start.z+=reach*.28*(1.-carry)*(1.-swim)
	var end := hock*ankle
	var a := knee.distance_to(hip)
	var b_len := ankle.distance_to(knee)
	if not rear:start=start.move_toward(end,maxf(0.,start.distance_to(end)-a-b_len+.005))
	var axis := end-start
	var distance := clampf(axis.length(),absf(a-b_len)+.001,a+b_len-.001)
	axis = axis.normalized()
	var offset := (a*a-b_len*b_len+distance*distance)/(2.*distance)
	var bow := sqrt(maxf(.0,a*a-offset*offset))
	var bend_axis := Vector3.RIGHT.cross(axis).normalized()*(1. if rear else -1.)
	# Rotate the bend plane outward as the knee approaches the ribs.
	# This preserves both segment lengths and the planted foot.
	var middle := start+axis*offset+bend_axis*bow
	var local := body_frame.affine_inverse()*middle
	var rib := Geometry3D.get_closest_point_to_segment(local,Limbs.CHEST,Limbs.HIP)
	var clearance := Limbs.RADIUS+(.218 if rear else .151)
	var span := sqrt(maxf(0.,clearance*clearance-pow(local.y-rib.y,2.)-pow(local.z-rib.z,2.)))
	var outward := clampf((span-absf(local.x))/maxf(.001,bow),0.,.84)
	middle = start+axis*offset+bend_axis.rotated(axis,asin(outward)*s*(1. if rear else -1.))*bow
	var upper := Basis(Quaternion((knee-hip).normalized(),(middle-start).normalized()))
	var lower := Basis(Quaternion((ankle-knee).normalized(),(end-middle).normalized()))
	var thigh := Transform3D(upper,start-upper*hip)
	var shank := Transform3D(lower,middle-lower*knee)
	var toes := lerpf(-lift*(1.-.36*run),-.94+.075*sin(phase),carry)
	foot = foot*_around(heel,Basis(Vector3.RIGHT,lerpf(toes,flex,swim)))
	set_bone_pose(b,thigh)
	set_bone_pose(b+1,shank)
	set_bone_pose(b+2,hock)
	set_bone_pose(b+3,foot)

func eyelids(skull:Transform3D,blink:float):
	for i in 2:
		var side := 1. if i else -1.
		var lid := Vector3(.212*side,2.795,-3.006)
		var close := Basis.from_scale(Vector3(1.-.74*blink,1.-.97*blink,1.))
		set_bone_pose(23+i,skull*_around(lid,close))
