extends SceneTree
# Check posed joints relative to the rib cage, independently of the physics
# collision filters. Ignore the attachment inside the hip or shoulder.
const Catalog=preload("res://scripts/animals/catalog.gd")
const Limbs=preload("res://scripts/paras/limbs.gd")
var failures=[]
var seen={}
class Flat:
	func ground(x,z):return Vector3(x,0,z)

func check_pose(key,r):
	var points={}
	var a:Vector3
	var b:Vector3
	var radius:float
	match key:
		&"parasaurolophus":
			a=Limbs.CHEST
			b=Limbs.HIP
			radius=Limbs.RADIUS
			var inv=r.body_frame.affine_inverse()
			for s in [-1.,1.]:
				var i=7 if s<0 else 11
				var x=s*Limbs.REAR
				points[i]=[inv*(r.get_bone_pose(i)*Vector3(x,1.177,.23)),.218]
				points[i+1]=[inv*(r.get_bone_pose(i+1)*Vector3(x,.57,.94)),.17]
				points[i+3]=[inv*(r.get_bone_pose(i+3)*Vector3(x,.125,.41)),.13]
				i+=8
				x=s*Limbs.FRONT
				points[i]=[inv*(r.get_bone_pose(i)*Vector3(x,.91,-.83)),.151]
				points[i+1]=[inv*(r.get_bone_pose(i+1)*Vector3(x,.247,-1.18)),.12]
				points[i+3]=[inv*(r.get_bone_pose(i+3)*Vector3(x,.106,-1.32)),.1]
		&"utahraptor":
			a=Vector3(0,0,-.89)
			b=Vector3(0,0,.35)
			radius=.31
			var inv=r.get_node("Core").transform.affine_inverse()
			for s in ["L","R"]:
				for limb in ["Shin","Foot","Arm"]:
					var p=inv*r.get_node(limb+s).transform
					points[limb+s]=[p*Vector3(0,-.47,-.14) if limb=="Arm" else p.origin,.06]
		_:
			failures.append("Missing limb checks for "+str(key))
			return
	for id in points:
		var p=points[id][0]
		var gap=p.distance_to(Geometry3D.get_closest_point_to_segment(p,a,b))-radius-points[id][1]
		var label=str(key)+"/"+str(id)
		if not p.is_finite() or gap<-.05:
			if not failures.has(label):print(label," clearance ",gap," at ",p);failures.append(label)

func _initialize():run.call_deferred()
func run():
	for entry in Catalog.ENTRIES:
		var game=load("res://hunt.tscn").instantiate()
		root.add_child(game)
		current_scene=game
		await process_frame
		seed(8317)
		game.start(0,entry.counts.keys()[0],entry.bit)
		game.set_physics_process(false)
		var d=game.pack[0]
		var r=game.models[0]
		for speed in [0.,2.,8.]:
			d.speed=speed
			for i in 32:
				d.phase=TAU*(i+int(speed)*3)/32.
				game.elapsed+=1./30.
				d.kind.animate(game,d,r,d.p,0.,0.,Vector3.FORWARD,120.,1./30.)
				check_pose(entry.key,r)
				if failures:quit(1);return
			var rig=d.kind.new_ragdoll()
			game.add_child(rig)
			var copy=d.kind.model(game,game.valley.reserve,false)
			copy.transform=r.transform
			copy.position-=d.p
			d.kind.restore(copy,d.kind.capture(r))
			rig.setup(copy,Flat.new(),Vector3.FORWARD*speed)
			for i in 310:
				await physics_frame
				check_pose(entry.key,copy)
			rig.queue_free()
			copy.queue_free()
		seen[entry.key]=true
		game.queue_free()
		await process_frame
	print("Limb clearance ",seen.keys()," failures ",failures)
	quit(int(not failures.is_empty() or seen.size()!=Catalog.ENTRIES.size()))
