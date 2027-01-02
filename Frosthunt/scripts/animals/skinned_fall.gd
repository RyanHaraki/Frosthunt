@abstract
extends "res://scripts/animals/ragdoll.gd"
# Skinned rigs use bind-space endpoints. The first five bones are the torso,
# two neck links, skull and jaw. Each species supplies its own dimensions.
var labels
var total_mass:float
var max_gape:float
var spin:Vector3
var parents=[]
var pivots=[]

# Skin vertices and shot coordinates share bind space. Offset each rigid
# body to its centre of mass and invert that offset when updating the skin.
func segment(i,parent,pivot,end,radius,mass,angle):
	var label=labels[i]
	parents[i]=parent
	pivots[i]=pivot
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
	var start=pivot.lerp(end,.85) if parent==0 and i>=7 else pivot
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
		hinge(bodies[labels[parent]],body,frame.translated_local(pivot),-angle,angle)
		return
	var joint=ConeTwistJoint3D.new()
	add_child(joint)
	joint.global_transform=frame*Transform3D(Basis(Quaternion(Vector3.RIGHT,(end-pivot).normalized())),pivot)
	joint.swing_span=angle
	joint.twist_span=angle*.42
	joint.node_a=joint.get_path_to(bodies[labels[parent]])
	joint.node_b=joint.get_path_to(body)
	return

func begin(r,valley,motion,names,mass,gape,reach=16,roll=2.25):
	labels=names
	total_mass=mass
	max_gape=gape
	parents.resize(labels.size())
	pivots.resize(labels.size())
	model=r
	age=0.
	set_physics_process(true)
	terrain(valley,r.global_transform*(r.body_frame*r.CENTER),reach)
	velocity=motion.limit_length(9.)
	spin=Vector3.ZERO
	if not r.has_meta("ragdoll"):
		var side=1. if sin(r.get_meta("pose",{}).get("time",0.))>0. else -1.
		spin=r.global_basis.z*side*roll
	r.set_meta("ragdoll",true)
	r.hide_mesh.extra_cull_margin=reach

func shove(momentum):
	var push=WeaponProfile.knockback(momentum,total_mass).limit_length(3.)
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

func limb_pose(_i,pose):
	return pose

func _physics_process(dt):
	if bodies.is_empty():return
	age+=dt
	buoyancy()
	var inv=model.global_transform.affine_inverse()
	for i in labels.size():
		var label=labels[i]
		var pose=inv*bodies[label].global_transform*offsets[label]
		# The solver tolerates small gaps under load. Keep the skin attached
		# to the anatomical pivot, retaining each simulated rotation.
		if i==3 or i==4:
			var pivot=pivots[i]
			var parent=model.get_bone_pose(parents[i])
			if i==4:
				var angle=(parent.basis.inverse()*pose.basis).get_euler().x
				pose.basis=parent.basis*Basis(Vector3.RIGHT,clampf(angle,-max_gape,0.))
			pose.origin=parent*pivot-pose.basis*pivot
		elif i>=7:pose=limb_pose(i,pose)
		model.set_bone_pose(i,pose)
	model.body_frame=model.get_bone_pose(0)
	var skull=model.get_bone_pose(3)
	model.head.transform=skull.translated_local(model.HEAD)
	model.eyelids(skull,1.)
	if age>5.:
		freeze_pose()
		settled.emit()
