extends "res://scripts/animals/ragdoll.gd"
const Limbs=preload("res://scripts/paras/limbs.gd")
const BONES=preload("res://scripts/paras/anatomy.gd").BONES
const MASS_KG=2500.
const MAX_GAPE=.25
var spin:Vector3

# Skin vertices and shot coordinates share bind space. Offset each rigid
# body to its centre of mass and invert that offset when updating the skin.
func segment(i,parent,pivot,end,radius,mass,angle):
	var label=BONES[i]
	var mid=(pivot+end)*.5
	var frame=model.global_transform*model.get_bone_pose(i)
	var body=RigidBody3D.new()
	body.mass=mass
	body.angular_damp=2.6
	body.linear_damp=1.1
	body.collision_layer=2
	body.collision_mask=2
	add_child(body)
	body.global_transform=frame.translated_local(mid)
	body.linear_velocity=velocity+spin.cross(body.global_position-model.global_transform*(model.body_frame*model.CENTER))
	body.angular_velocity=spin
	# Leave only the embedded end of the hip and shoulder clear.
	var start=pivot.lerp(end,.85) if i in [7,11,15,19] else pivot
	var shape=CapsuleShape3D.new()
	shape.radius=radius
	shape.height=start.distance_to(end)+2.*radius
	collider(body,shape,(start-pivot)*.5,end-start)
	bodies[label]=body
	offsets[label]=Transform3D(Basis.IDENTITY,-mid)
	if parent<0:return
	if i==4:
		# Limits are relative to the jaw angle at impact, even mid-call.
		var opening=(model.get_bone_pose(3).basis.inverse()*model.get_bone_pose(4).basis).get_euler().x
		hinge(bodies.Skull,body,frame.translated_local(pivot),-angle-opening,-opening)
		return
	if i>=7:
		hinge(bodies[BONES[parent]],body,frame.translated_local(pivot),-angle,angle)
		return
	var joint=ConeTwistJoint3D.new()
	add_child(joint)
	joint.global_transform=frame*Transform3D(Basis(Quaternion(Vector3.RIGHT,(end-pivot).normalized())),pivot)
	joint.swing_span=angle
	joint.twist_span=angle*.42
	joint.node_a=joint.get_path_to(bodies[BONES[parent]])
	joint.node_b=joint.get_path_to(body)
	return

func setup(r,valley,motion):
	model=r
	age=0.
	set_physics_process(true)
	terrain(valley,r.global_transform*(r.body_frame*r.CENTER),16)
	velocity=motion.limit_length(9.)
	spin=Vector3.ZERO
	if not r.has_meta("ragdoll"):
		var side=1. if sin(r.get_meta("pose",{}).get("time",0.))>0. else -1.
		spin=r.global_basis.z*side*2.25
	r.set_meta("ragdoll",true)
	r.hide_mesh.extra_cull_margin=16.
	segment(0,-1,Limbs.CHEST,Limbs.HIP,Limbs.RADIUS,1190.,0.)
	var throat=Vector3(0,2.21,-2.)
	segment(1,0,r.NECK,throat,.38,150.,.6)
	segment(2,1,throat,r.HEAD,.28,95.,.68)
	segment(3,2,r.HEAD,Vector3(0,2.59,-3.53),.215,85.,.71)
	var crest=CapsuleShape3D.new()
	crest.radius=.097
	var tip=Vector3(0,3.34,-1.72)
	crest.height=tip.distance_to(r.HEAD)+.194
	collider(bodies.Skull,crest,offsets.Skull*((tip+r.HEAD)*.5),tip-r.HEAD)
	segment(4,3,r.JAW,Vector3(0,2.45,-3.62),.074,16.,MAX_GAPE)
	var tail=Vector3(0,1.704,2.86)
	segment(5,0,Vector3(0,2.,1.27),tail,.33,285.,.45)
	segment(6,5,tail,Vector3(0,1.59,5.1),.126,85.,.62)
	for s in [-1.,1.]:
		var i=7 if s<0 else 11
		var x=s*Limbs.REAR
		var knee=Vector3(x,1.177,.23)
		var ankle=Vector3(x,.57,.94)
		var heel=Vector3(x,.158,.724)
		segment(i,0,Vector3(x,1.96,.7),knee,.218,130.,1.08)
		segment(i+1,i,knee,ankle,.17,56.,.98)
		segment(i+2,i+1,ankle,heel,.124,28.,.73)
		segment(i+3,i+2,heel,Vector3(x,.125,.41),.133,21.,.63)
		i+=8
		x=s*Limbs.FRONT
		knee=Vector3(x,.91,-.83)
		ankle=Vector3(x,.247,-1.18)
		heel=Vector3(x,.121,-1.193)
		segment(i,0,Vector3(x,1.7,-1.069),knee,.151,44.,1.14)
		segment(i+1,i,knee,ankle,.124,24.,1.04)
		segment(i+2,i+1,ankle,heel,.096,12.,.49)
		segment(i+3,i+2,heel,Vector3(x,.106,-1.32),.1,9.,.37)

func shove(momentum):
	var push=WeaponProfile.knockback(momentum,MASS_KG).limit_length(3.)
	for body in bodies.values():
		body.sleeping=false
		body.apply_central_impulse(push*body.mass)

func strike(label,local_point,impulse):
	if not bodies.has(label):return
	var body=bodies[label]
	var offset=body.global_basis*(offsets[label]*local_point)
	body.sleeping=false
	body.apply_impulse(impulse,offset.limit_length(.65))
	age=0.

func _physics_process(dt):
	if bodies.is_empty():return
	age+=dt
	buoyancy()
	var inv=model.global_transform.affine_inverse()
	for i in BONES.size():
		var label=BONES[i]
		var pose=inv*bodies[label].global_transform*offsets[label]
		# The solver tolerates small gaps under load. Keep the skin attached
		# to the anatomical pivot, retaining each simulated rotation.
		if i==3 or i==4:
			var pivot=model.HEAD if i==3 else model.JAW
			var parent=model.get_bone_pose(i-1)
			if i==4:
				var angle=(parent.basis.inverse()*pose.basis).get_euler().x
				pose.basis=parent.basis*Basis(Vector3.RIGHT,clampf(angle,-MAX_GAPE,0.))
			pose.origin=parent*pivot-pose.basis*pivot
		model.set_bone_pose(i,pose)
	model.body_frame=model.get_bone_pose(0)
	var skull=model.get_bone_pose(3)
	model.head.transform=skull.translated_local(model.HEAD)
	model.eyelids(skull,1.)
	if age>5.:
		freeze_pose()
		settled.emit()
