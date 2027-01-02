extends SceneTree
class Ground:
	func ground(x,z):return Vector3(x,z*.18 if x>60. else 0.,z)

func _initialize():run.call_deferred()
func run():
	var rigs=[]
	var failed=false
	for i in 4:
		var animal=load("res://scripts/paras/model.gd").new()
		root.add_child(animal)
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
