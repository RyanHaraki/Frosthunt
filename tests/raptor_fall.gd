extends SceneTree

class Ground:
	func ground(x,z):return Vector3(x,0,z)

func _initialize():
	run.call_deferred()

func run():
	var rags=[]
	var contacts={}
	var closest=INF
	var errors=[]
	for i in 6:
		var r=preload("res://models/raptor/cinder/model.glb").instantiate()
		root.add_child(r)
		r.position=Vector3(30*i,1.5,0)
		var rag=preload("res://scripts/raptors/fall.gd").new()
		root.add_child(rag)
		rag.setup(r,Ground.new(),Vector3.FORWARD*i)
		rags.append(rag)
		var arm=rag.bodies.ArmL
		arm.contact_monitor=true
		arm.max_contacts_reported=20
	for frame in 269:
		await physics_frame
		for rag in rags:
			# Drive both hands toward each other during free fall and on impact.
			if frame in [2,12,24,35]:
				for side in ["L","R"]:
					var dir=1 if side=="L" else -1
					rag.strike("Arm"+side,Vector3(-.1*dir,-.5,-.38),rag.bodies.Core.global_basis.x*dir*25.)
			if rag.bodies.ArmR in rag.bodies.ArmL.get_colliding_bodies():contacts[rag]=true
			var left=rag.model.get_node("ArmL").to_global(Vector3(-.1,-.51,-.37))
			var right=rag.model.get_node("ArmR").to_global(Vector3(.1,-.51,-.37))
			closest=minf(closest,left.distance_to(right))
	if closest<.10:errors.append("hands intersect")
	if contacts.size()!=rags.size():errors.append("missing contact")
	for frame in 48:await physics_frame
	for rag in rags:
		if rag.is_physics_processing() or not rag.bodies.is_empty():errors.append("cleanup")
		var height=rag.model.get_node("Core").global_position.y
		if not is_finite(height) or height<.2 or height>1.:errors.append(["settling",height])
	print("Raptor contacts ",contacts.size()," minimum hand distance ",closest," errors ",errors)
	quit(0 if errors.is_empty() else 1)
