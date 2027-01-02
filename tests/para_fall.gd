extends SceneTree
class Ground:
	func ground(x,z):return Vector3(x,z*.18 if x>60. else 0.,z)

func _initialize():run.call_deferred()
# Follow shared triangle edges from the upper bill to the crest and the
# torso. Merely overlapping three closed shells must fail this check.
func connected_head(mesh):
	var arrays=mesh.surface_get_arrays(0)
	var vertices=arrays[Mesh.ARRAY_VERTEX]
	var indices=arrays[Mesh.ARRAY_INDEX]
	var edges=[]
	var tip=0
	for i in vertices.size():
		edges.append([])
		if vertices[i].z<vertices[tip].z:tip=i
	for i in range(0,indices.size(),3):
		for j in 3:
			var a=indices[i+j]
			var b=indices[i+(j+1)%3]
			edges[a].append(b)
			edges[b].append(a)
	var stack=[tip]
	var seen={}
	var crest=false
	var back=false
	while stack:
		var v=stack.pop_back()
		if seen.has(v):continue
		seen[v]=true
		crest=crest or vertices[v].y>3.3
		back=back or vertices[v].z>1.
		if crest and back:return true
		stack.append_array(edges[v])
	return false

func run():
	var rigs=[]
	var failed=false
	for i in 4:
		var animal=load("res://scripts/paras/model.gd").new()
		root.add_child(animal)
		if i==0 and not connected_head(animal.mesh):
			push_error("Disconnected bill, crest or neck")
			failed=true
		animal.position=Vector3(i*40.,0,0)
		var pace=8. if i%2 else 0.
		animal.pose(i+1.,pace,float(i%2),0.)
		var rig=load("res://scripts/paras/fall.gd").new()
		root.add_child(rig)
		rig.setup(animal,Ground.new(),Vector3.FORWARD*pace)
		rigs.append(rig)
	for tick in 310:
		await physics_frame
		for rig in rigs:
			var r=rig.model
			for bone in [3,4]:
				var joint=r.HEAD if bone==3 else r.JAW
				if (r.get_bone_pose(bone)*joint).distance_to(r.get_bone_pose(bone-1)*joint)>.001:failed=true
			var jaw=(r.get_bone_pose(3).basis.inverse()*r.get_bone_pose(4).basis).get_euler()
			if jaw.x>.001 or jaw.x<-.251 or absf(jaw.y)+absf(jaw.z)>.001:failed=true
			var chest=r.global_transform*(r.body_frame*r.CENTER)
			var height=chest.y-Ground.new().ground(chest.x,chest.z).y
			if not chest.is_finite() or height<.47 or height>2.6:failed=true
			if tick==309:
				var head=r.head.global_position
				var clearance=head.y-Ground.new().ground(head.x,head.z).y
				print("Herd fall ",chest," height ",height," head ",clearance," roll ",r.body_frame.basis.y)
				if height>1.32 or clearance<.04 or clearance>1.35 or rig.bodies.size():failed=true
				if r.position.x>0 and int(r.position.x/40)%2 and chest.z>-.6:failed=true
				if head.distance_to(chest)>3.65:failed=true
	quit(int(failed))
