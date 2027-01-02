@abstract
extends Node3D
# Each rig supplies the anatomy. The hunt owns the body and its lifetime.
signal settled
var bodies={}
var offsets={}
var model
var age=0.
var water_world
var ground_body
var velocity

@abstract func setup(r,valley,motion)
@abstract func shove(momentum)
@abstract func strike(label,local_point,impulse)

func freeze_pose():
	set_physics_process(false)
	for child in get_children():child.queue_free()
	bodies.clear()
	offsets.clear()

func collider(parent,shape,at,axis=Vector3.UP):
	var c=CollisionShape3D.new()
	c.shape=shape
	c.position=at
	c.quaternion=Quaternion(Vector3.UP,axis.normalized())
	parent.add_child(c)

func terrain(valley,base,radius=11):
	water_world=valley if valley.has_method("water_level") else null
	ground_body=StaticBody3D.new()
	add_child(ground_body)
	ground_body.collision_layer=2
	var faces=PackedVector3Array()

	for x in range(-radius,radius):
		for z in range(-radius,radius):
			var a=valley.ground(base.x+x,base.z+z)
			var b=valley.ground(base.x+x+1,base.z+z)
			var c=valley.ground(base.x+x,base.z+z+1)
			var d=valley.ground(base.x+x+1,base.z+z+1)
			faces.append_array(PackedVector3Array([a,b,c,b,d,c]))
	var surface=ConcavePolygonShape3D.new()
	surface.backface_collision=true
	surface.set_faces(faces)
	collider(ground_body,surface,Vector3.ZERO)

# Keep knees in their plane of flexion. Leave torso contact enabled even
# on the first link. Trim colliders at embedded pivots instead of disabling them.
func hinge(parent,body,frame,lower,upper):
	var joint=HingeJoint3D.new()
	add_child(joint)
	joint.global_transform=frame.rotated_local(Vector3.UP,PI*.5)
	joint.exclude_nodes_from_collision=parent!=bodies.Core
	joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT,true)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER,lower)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER,upper)
	joint.node_a=joint.get_path_to(parent)
	joint.node_b=joint.get_path_to(body)

# Displace water per segment. The submerged parts slow first, letting the
# joints swing freely as the torso rolls and comes to rest at the surface.
func buoyancy():
	if not water_world:return
	for body in bodies.values():
		var p=body.global_position
		var depth=water_world.water_level(p)-p.y
		if depth<-.16:continue
		var wet=smoothstep(-.16,.4,depth)
		var lift=Vector3.UP*15.-body.linear_velocity*3.5
		body.apply_central_force(lift*wet*body.mass)
