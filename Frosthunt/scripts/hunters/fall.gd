extends "res://scripts/world/wildlife_fall.gd"
# Use the same capsule, joint and sleep rules as wildlife. The pelvis drives
# the skeleton root, and every limb keeps the length of its skinned bone.

func start(hunter,land,motion,impact,lift):
	top_level=true
	global_transform=Transform3D.IDENTITY
	rig=hunter.sk
	# Each of the four hunters has a distinct outfit. Layers 3–18 (zero
	# based) already belong to wildlife. Isolate each body's terrain patch.
	floor_layer=1 << (20+hunter.skin_id)
	var feet=hunter.global_position
	feet.y-=lift
	support(land,feet)
	parts.resize(rig.get_bone_count())
	segment("Hips",Vector3.RIGHT*.16,.116,12.,0.)
	segment("Spine",UP*.36,.154,24.,.58)
	segment("Head",Vector3(0,.115,-.02),.118,5.,.65)
	for s in ["L","R"]:
		segment("Arm"+s,to_joint("Fore"+s),.066,2.5,1.35)
		segment("Fore"+s,to_joint("Hand"+s),.055,1.7,1.05)
		segment("Hand"+s,Vector3.DOWN*.10,.052,.75,.64)
		segment("Thigh"+s,to_joint("Shin"+s),.091,8.,1.05)
		segment("Shin"+s,to_joint("Foot"+s),.071,4.5,.79)
		segment("Foot"+s,Vector3(0,-.028,-.145),.067,1.35,.51)
	# Spread the launch across connected bones. Bias the chest to tip
	# the shoulders back while the feet drag. Blood loss has no shot kick.
	for body in parts:
		body.linear_velocity=motion.limit_length(5.)+impact*.84
	parts[hunter.bones.Spine].apply_impulse(impact*12.,UP*.14)

func support(land,p):
	var floor_body=StaticBody3D.new()
	floor_body.collision_layer=floor_layer
	floor_body.collision_mask=0
	add_child(floor_body)
	if not land:
		var flat=BoxShape3D.new()
		flat.size=Vector3(24.,.2,24.)
		collider(floor_body,flat,p-UP*.1)
		return
	# Keep the cave roof separate from its floor. Use terrain triangles
	# below elevated walkways so a body can tumble over the edge.
	var district=land.district
	var roof=district.cap_height(Vector2(p.x,p.z)) if district else -INF
	var above=is_finite(roof) and p.y>=roof-.35
	var faces=PackedVector3Array()
	var grid=Vector2(p.x,p.z)/land.CELL
	var verts=PackedVector3Array()
	for x in range(-4,6):
		for z in range(-4,6):
			var v=land.ground((floori(grid.x)+x)*land.CELL,(floori(grid.y)+z)*land.CELL)
			if above:v.y=maxf(v.y,district.cap_height(Vector2(v.x,v.z)))
			verts.append(v)
	for x in 9:
		for z in 9:
			for i in [0,10,1,10,11,1]:faces.append(verts[x*10+z+i])
	var surface=ConcavePolygonShape3D.new()
	surface.backface_collision=true
	surface.set_faces(faces)
	collider(floor_body,surface,Vector3.ZERO)
	obstacles(land,floor_body,p)
	if not district:return
	for d in district.decks:
		if not d[0].grow(8.).has_point(Vector2(p.x,p.z)):continue
		var mid=d[0].get_center()
		var slope=d[4] if d.size()>4 else 0.
		var deck=BoxShape3D.new()
		deck.size=Vector3(d[0].size.x*sqrt(1.+slope*slope),.10,d[0].size.y*sqrt(1.+d[2]*d[2]))
		var y=district.deck_height(d,mid)
		collider(floor_body,deck,Vector3(mid.x,y-.05,mid.y),Quaternion.from_euler(Vector3(-atan(d[2]),0,atan(slope))))
	var seen={}
	var lo=district.key(p-Vector3.ONE*8.)
	var hi=district.key(p+Vector3.ONE*8.)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for box in district.bins.get(Vector2i(x,z),[]):
				if seen.has(box) or not box.grow(8.).has_point(p):continue
				seen[box]=true
				var wall=BoxShape3D.new()
				wall.size=box.size
				collider(floor_body,wall,box.get_center())

func obstacles(land,floor_body,p):
	var lo=land.tile(p-Vector3.ONE*10.)
	var hi=land.tile(p+Vector3.ONE*10.)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var tile=Vector2i(x,z)
			for stone in land.stones(tile):
				if not stone.bounds.grow(6.).has_point(p):continue
				var hull=ConvexPolygonShape3D.new()
				hull.points=stone.frame*land.grove.meshes[stone.kind].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				collider(floor_body,hull,Vector3.ZERO)
			for t in land.trees(tile):
				if Vector2(t.x-p.x,t.z-p.z).length_squared()>36.:continue
				var trunk=CylinderShape3D.new()
				trunk.radius=.26*t.w
				trunk.height=11.*t.w
				collider(floor_body,trunk,Vector3(t.x,t.y+trunk.height*.5,t.z))

func _physics_process(dt):
	if parts.is_empty():return
	age+=dt
	var still=true
	rig.set_bone_pose_position(0,rig.to_local(parts[0].global_position))
	for i in parts.size():
		var body=parts[i]
		var parent=rig.get_bone_parent(i)
		var frame=parts[parent].global_basis if parent>=0 else rig.global_basis
		rig.set_bone_pose_rotation(i,(frame.inverse()*body.global_basis).orthonormalized().get_rotation_quaternion())
		if not body.sleeping and (body.linear_velocity.length_squared()>.004 or body.angular_velocity.length_squared()>.04):still=false
	quiet=quiet+dt if still else 0.
	if quiet>.38 or age>5.:freeze_pose()
