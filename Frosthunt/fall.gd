extends Node3D
# Bones are rigid bodies with centres of mass between the joints.
# Scale the original bone proportions to a single gameplay mass.
const MASS_KG=350.
const ORIGINAL_TOTAL=111.6
var bodies={}
var offsets={}
var model
var age=0.
var ground_body
var velocity
var roll
func collider(parent,shape,at,axis=Vector3.UP):
	var c=CollisionShape3D.new()
	c.shape=shape
	c.position=at
	c.quaternion=Quaternion(Vector3.UP,axis.normalized())
	parent.add_child(c)
func bone(label,parent,start,end,radius,mass,angle):
	var part=model.get_node(label)
	var body=RigidBody3D.new()
	add_child(body)
	var centre=(start+end)*.5
	body.global_transform=part.global_transform.translated_local(centre)
	offsets[label]=Transform3D(Basis.IDENTITY,-centre)
	body.mass=mass*MASS_KG/ORIGINAL_TOTAL
	body.collision_layer=2
	body.collision_mask=2
	body.angular_damp=3.3
	body.linear_damp=1.35
	body.continuous_cd=true
	var capsule=CapsuleShape3D.new()
	capsule.radius=radius
	capsule.height=start.distance_to(end)+2.*radius
	collider(body,capsule,Vector3.ZERO,end-start)
	body.linear_velocity=velocity
	body.angular_velocity=roll
	bodies[label]=body
	if parent=="" :return
	var joint=ConeTwistJoint3D.new()
	add_child(joint)
	joint.global_transform=part.global_transform
	joint.swing_span=angle
	joint.twist_span=angle*.52
	joint.exclude_nodes_from_collision=true
	joint.node_a=joint.get_path_to(bodies[parent])
	joint.node_b=joint.get_path_to(body)
func setup(r,valley,motion):
	age=0.
	set_physics_process(true)
	model=r
	ground_body=StaticBody3D.new()
	add_child(ground_body)
	ground_body.collision_layer=2
	var faces=PackedVector3Array()
	var base=r.get_node("Core").global_position
	for x in range(-11,11):
		for z in range(-11,11):
			var a=valley.ground(base.x+x,base.z+z)
			var b=valley.ground(base.x+x+1,base.z+z)
			var c=valley.ground(base.x+x,base.z+z+1)
			var d=valley.ground(base.x+x+1,base.z+z+1)
			faces.append_array(PackedVector3Array([a,b,c,b,d,c]))
	var surface=ConcavePolygonShape3D.new()
	surface.backface_collision=true
	surface.set_faces(faces)
	collider(ground_body,surface,Vector3.ZERO)
	velocity=motion.limit_length(8.)
	roll=Vector3.ZERO
	bone("Core","",Vector3(0,0,.35),Vector3(0,0,-.89),.329,44.,0.)
	collider(bodies.Core,SphereShape3D.new(),Vector3(0,.31,-.9))
	bodies.Core.get_child(1).shape.radius=.19
	bone("Skull","Core",Vector3(0,.03,-.12),Vector3(0,0,-.73),.16,8.,.65)
	bone("Jaw","Skull",Vector3(0,-.05,-.04),Vector3(0,-.05,-.59),.063,2.6,.18)
	bone("Tail","Core",Vector3(0,0,.04),Vector3(0,.16,2.93),.119,14.,.52)
	for s in ["L","R"]:
		bone("Thigh"+s,"Core",Vector3.ZERO,Vector3(0,-.46,-.31),.158,11.,1.05)
		bone("Shin"+s,"Thigh"+s,Vector3.ZERO,Vector3(0,-.47,.54),.08,5.,.91)
		bone("Foot"+s,"Shin"+s,Vector3.ZERO,Vector3(0,-.4,-.46),.062,2.5,.75)
		bone("Arm"+s,"Core",Vector3.ZERO,Vector3(0,-.47,-.14),.084,3.,.95)
func strike(label,local_point,impulse):
	if not bodies.has(label):return
	var body=bodies[label]
	var offset=body.global_basis*(offsets[label]*local_point)
	body.sleeping=false
	body.apply_impulse(impulse,offset)
	age=0.
func _physics_process(dt):
	if not model or bodies.is_empty():return
	age+=dt
	for label in bodies:
		var body=bodies[label]
		model.get_node(label).global_transform=body.global_transform*offsets[label]
	if age>4.5:
		for child in get_children():child.queue_free()
		bodies.clear()
		set_physics_process(false)
