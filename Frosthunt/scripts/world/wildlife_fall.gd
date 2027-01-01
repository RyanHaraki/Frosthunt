extends Node3D
# One capsule per animated bone. The skeleton keeps its rest lengths, even
# when the physics solver allows a small amount of joint separation.
const UP=Vector3.UP
const Z=Vector3.BACK
const FISH=2
const CORE=[Vector3(.024,.063,.023),Vector3(.079,.051,.09),Vector3(.057,.122,.16),
	Vector3(.138,.079,1.),Vector3(.078,.069,.32),Vector3(.061,.091,.36),Vector3(.105,.095,.56),
	Vector3(.086,.096,.65),Vector3(.109,.153,1.1),Vector3(.08,.12,.52),Vector3(.187,.253,5.4)] # radius, half shaft, mass
var model
var rig
var parts=[]
var floor_layer
var age=0.
var quiet=0.
var kind
var ttl=90.
var settled=false

func collider(body,shape,at,rotation=Quaternion.IDENTITY):
	var c=CollisionShape3D.new()
	c.shape=shape
	c.position=at
	c.quaternion=rotation
	body.add_child(c)

func floor_patch(land,p):
	var floor_body=StaticBody3D.new()
	floor_body.collision_layer=floor_layer
	floor_body.collision_mask=0
	add_child(floor_body)
	# Match the terrain triangulation. Keep water support just below the surface.
	var grid=Vector2(p.x,p.z)/land.CELL
	var vertices=PackedVector3Array()
	var district=land.district
	var roof=district.cap_height(Vector2(p.x,p.z))
	var above=is_finite(roof) and p.y>roof-.3
	for x in range(floori(grid.x)-5,floori(grid.x)+7):
		for z in range(floori(grid.y)-5,floori(grid.y)+7):
			var q=land.ground(x*land.CELL,z*land.CELL)
			if above:q.y=maxf(q.y,district.cap_height(Vector2(q.x,q.z)))
			vertices.append(q)
	var faces=PackedVector3Array()
	for x in 11:
		for z in 11:
			var i=x*12+z
			for j in [0,12,1,12,13,1]:faces.append(vertices[i+j])
	var surface=ConcavePolygonShape3D.new()
	surface.backface_collision=true
	surface.set_faces(faces)
	collider(floor_body,surface,Vector3.ZERO)
	var water=BoxShape3D.new()
	water.size=Vector3(16.,.2,16.)
	collider(floor_body,water,Vector3(p.x,19.9-CORE[kind].x*.8,p.z))
	for d in district.decks:
		if not d[0].grow(5.).has_point(Vector2(p.x,p.z)):continue
		var mid=d[0].get_center()
		var y=district.deck_height(d,mid)
		if y>p.y+.1:continue
		var plank=BoxShape3D.new()
		plank.size=Vector3(d[0].size.x,.1,d[0].size.y)
		var slope=d[4] if d.size()>4 else 0.
		collider(floor_body,plank,Vector3(mid.x,y-.05,mid.y),Quaternion.from_euler(Vector3(-atan(d[2]),0,atan(slope))))

func segment(label,axis,r,mass,limit):
	var i=rig.find_bone(label)
	var parent=rig.get_bone_parent(i)
	var start=rig.global_transform*rig.get_bone_global_pose(i)
	var body=RigidBody3D.new()
	add_child(body)
	parts[i]=body
	var center=axis*.5 if parent>=0 else Vector3.ZERO
	body.global_transform=start.translated_local(center)
	# Share this carcass's private layer with its floor and other bones.
	body.collision_layer=floor_layer
	body.collision_mask=floor_layer
	body.continuous_cd=true
	body.mass=mass
	body.angular_damp=3.4
	body.linear_damp=.82
	var shape=CapsuleShape3D.new()
	shape.radius=r
	shape.height=axis.length()+2.*r
	collider(body,shape,Vector3.ZERO,Quaternion(UP,axis.normalized()))
	if parent<0:return
	var joint=ConeTwistJoint3D.new()
	add_child(joint)
	joint.global_transform=start*Transform3D(Basis(Quaternion(Vector3.RIGHT,axis.normalized())),Vector3.ZERO)
	joint.swing_span=limit
	joint.twist_span=limit*.38
	# Only the two bones that share this pivot overlap by design.
	joint.exclude_nodes_from_collision=true
	joint.node_a=joint.get_path_to(parts[parent])
	joint.node_b=joint.get_path_to(body)

func to_joint(label):
	return rig.get_bone_rest(rig.find_bone(label)).origin

func setup(a,land,motion,shot,offset,slot):
	# Isolate each temporary terrain patch, especially above and below the cave.
	floor_layer=1 << (slot+3)
	model=a.node
	rig=a.rig
	kind=a.k
	if kind==FISH:model.position.y=maxf(model.position.y,20.015)
	floor_patch(land,model.position)
	parts.resize(rig.get_bone_count())

	var size=CORE[kind]
	segment("Body",Z*size.y*2.,size.x,size.z,0.)
	match kind:
		0,4:
			if kind==4:segment("Head",Vector3(0,.01,-.29),.037,.085,.83)
			for s in [-1,1]:
				var big=kind==4
				segment("Wing"+str(s),Vector3.RIGHT*s*(.72 if big else .19),.019 if big else .008,.09 if big else .009,1.35)
		1:
			segment("Head",-Z*.072,.048,.05,.42)
			for s in [-1,1]:segment("Leg"+str(s),Vector3(.051*s,-.045,.072),.033,.044,1.1)
		2:
			segment("Tail",Z*.185,.036,.073,.65)
			segment("Tip",Z*.099,.017,.032,.72)
		3:
			segment("Neck",Vector3(0,.171,-.174),.053,.27,.96)
			segment("Head",Vector3(0,0,-.176),.049,.18,.87)
			segment("Tail",Vector3(0,.028,.37),.048,.29,.72)
			segment("Tip",Z*.32,.021,.105,.72)
			for s in ["-1","1"]:
				segment("Hip"+s,Vector3(0,-.131,-.104),.061,.32,1.21)
				segment("Knee"+s,Vector3(0,-.154,.112),.03,.15,1.08)
				segment("Foot"+s,Vector3(0,-.135,-.09),.019,.066,1.05)
		5:
			segment("Head",-Z*.13,.045,.085,.68)
			segment("Tail",Z*.25,.031,.094,.85)
			segment("Tip",Z*.29,.016,.045,1.)
			for s in [-1,1]:
				for part in ["Leg","Arm"]:segment(part+str(s),Vector3(.1*s,-.07,0),.02,.04,1.2)
		6:
			segment("Head",Vector3(0,.14,-.16),.061,.132,.89)
			for s in [-1,1]:
				segment("Leg"+str(s),Vector3(.014*s,-.244,-.012),.017,.059,1.29)
				segment("Wing"+str(s),Z*.34,.04,.085,1.44)
		7,8,10:
			var hare=kind==7
			var fox=kind==8
			var r=size.x
			var m=size.z
			# Use each rig's offsets to preserve different foreleg and hock proportions.
			segment("Neck",to_joint("Head"),r*.58,m*.2,.9)
			segment("Head",Vector3(0,-.2,-1.)*(.10 if hare else .15 if fox else .23),r*.48,m*.16,.76)
			var tail=Vector3(0,-.14,.39) if fox else Z*(.05 if hare else .14)
			segment("Tail",tail,r*(.58 if fox else .29),m*.065,.99)
			for s in ["-1","1"]:
				segment("Ear"+s,UP*(.13 if hare else .07),r*.12,m*.021,.66)
				segment("Arm"+s,to_joint("Wrist"+s),r*.29,m*.14,1.19)
				segment("Wrist"+s,Vector3(0,-1.,-.25)*(.058 if hare else .123 if fox else .29),r*.18,m*.064,1.11)
				segment("Hip"+s,to_joint("Knee"+s),r*.4,m*.16,1.2)
				segment("Knee"+s,to_joint("Foot"+s),r*.24,m*.09,1.02)
				var foot=Vector3(0,-.014,-.128) if hare else Vector3(0,-1.,-.32)*(.08 if fox else .25)
				segment("Foot"+s,foot,r*.16,m*.055,.85)
		9:
			segment("Head",-Z*.12,.048,.11,.87)
			segment("Tail",Z*.17,.032,.061,.79)
			for side in [-1,1]:
				var s=str(side)
				segment("Leg"+s,Vector3(0,-.046,.09),.014,.044,.92)
				segment("Wing"+s,to_joint("Wrist"+s),.033,.12,1.43)
				segment("Wrist"+s,Vector3.RIGHT*side*.31,.022,.069,1.13)
	var mass=0.
	for body in parts:mass+=body.mass
	var push=WeaponProfile.knockback(shot*.6,mass)
	var local_hit=model.basis.inverse()*shot.normalized()
	var spin=model.basis*Vector3(local_hit.z*2.,0.,-local_hit.x*4.)
	for body in parts:
		body.linear_velocity=motion.limit_length(3.)+push
		body.angular_velocity=spin*minf(push.length()*.35,2.)
	var core=parts[rig.find_bone("Body")]
	core.apply_impulse(push.limit_length(4.)*size.z*.24,offset.limit_length(size.x))

func _physics_process(dt):
	age+=dt
	var core=parts[rig.find_bone("Body")]
	model.global_position=core.global_position
	var still=true
	for i in parts.size():
		var body=parts[i]
		var parent=rig.get_bone_parent(i)
		var frame=parts[parent].global_basis if parent>=0 else rig.global_basis
		rig.set_bone_pose_rotation(i,(frame.inverse()*body.global_basis).orthonormalized().get_rotation_quaternion())
		if not body.sleeping and (body.linear_velocity.length_squared()>.004 or body.angular_velocity.length_squared()>.04):still=false
	quiet=quiet+dt if still else 0.
	if quiet>.38 or age>5.:freeze_pose()

func freeze_pose():
	set_physics_process(false)
	settled=true
	for child in get_children():child.queue_free()
	parts.clear()
