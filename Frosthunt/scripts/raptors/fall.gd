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
# A single shoulder-to-wrist capsule leaves the bent elbow and claws exposed.
# Split across the bend and keep complete triangles on either side so the
# shapes overlap at the joint. All coats use the same rigid limb geometry.
static var torso_shape:ConvexPolygonShape3D
static var limb_shapes={}
func limb_colliders(body,part,centre):
	var label=String(part.name)
	if not limb_shapes.has(label):
		var sections=[PackedVector3Array(),PackedVector3Array()]
		var vertices=part.mesh.get_faces()
		for i in range(0,vertices.size(),3):
			var mid=(vertices[i]+vertices[i+1]+vertices[i+2])/3.
			var distal=(label.begins_with("Arm") and mid.y<-.31) or (label.begins_with("Foot") and mid.z<-.21)
			for j in 3:
				# The shoulder pivot is inside the rib cage. Leave the embedded
				# joint clear so contact at the elbow can oppose inward motion.
				if label.begins_with("Arm") and vertices[i+j].y>-.22:continue
				sections[int(distal)].append(vertices[i+j])
		var shapes=[]
		for points in sections:
			if points.is_empty():continue
			var hull=ConvexPolygonShape3D.new()
			hull.points=points
			shapes.append(hull)
		limb_shapes[label]=shapes
	for shape in limb_shapes[label]:collider(body,shape,-centre)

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
	if label=="Core":
		# Use the actual chest and belly profile. A narrow capsule leaves
		# room for the elbow to sink into the visible skin.
		if not torso_shape:torso_shape=part.mesh.create_convex_shape(true,true)
		collider(body,torso_shape,-centre)
	elif radius==0.:
		limb_colliders(body,part,centre)
	else:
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
	joint.exclude_nodes_from_collision=not label.begins_with("Arm")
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
	bone("Core","",Vector3(0,0,.35),Vector3(0,0,-.89),0.,44.,0.)
	bone("Skull","Core",Vector3(0,.03,-.12),Vector3(0,0,-.73),.16,8.,.65)
	bone("Jaw","Skull",Vector3(0,-.05,-.04),Vector3(0,-.05,-.59),.063,2.6,.18)
	bone("Tail","Core",Vector3(0,0,.04),Vector3(0,.16,2.93),.119,14.,.52)
	for s in ["L","R"]:
		bone("Thigh"+s,"Core",Vector3.ZERO,Vector3(0,-.46,-.31),0.,11.,1.05)
		bone("Shin"+s,"Thigh"+s,Vector3.ZERO,Vector3(0,-.47,.54),0.,5.,.91)
		bone("Foot"+s,"Shin"+s,Vector3.ZERO,Vector3(0,-.4,-.46),0.,2.5,.75)
		bone("Arm"+s,"Core",Vector3.ZERO,Vector3(0,-.47,-.14),0.,3.,.95)
func shove(momentum):
	var push=WeaponProfile.knockback(momentum,MASS_KG).limit_length(4.5)
	for body in bodies.values():
		body.sleeping=false
		body.apply_central_impulse(push*body.mass)

func strike(label,local_point,impulse):
	if not bodies.has(label):return
	var body=bodies[label]
	var offset=body.global_basis*(offsets[label]*local_point)
	# A hit at a claw can spin the hand through the opposite arm in one
	# physics tick. Keep the full linear impulse but limit its lever arm.
	if String(label).begins_with("Arm"):
		offset=offset.limit_length(1.4/maxf(.001,impulse.length()))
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
