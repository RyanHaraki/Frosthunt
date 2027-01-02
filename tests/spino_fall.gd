extends SceneTree

const Model=preload("res://scripts/spino/model.gd")
const Anatomy=preload("res://scripts/spino/anatomy.gd")
const Fall=preload("res://scripts/spino/fall.gd")
var errors=[]

class Ground:
	func ground(x,z):
		return Vector3(x,-5.4 if x>130. else (z*.16 if x>60. else 0.),z)
	func water_level(p):
		return 0. if p.x>130. else -INF

func _initialize():run.call_deferred()
func check(valid,reason):
	if not valid and not errors.has(reason):errors.append(reason)

func shots(r):
	var anatomy=Anatomy.new()
	for point in [[0,Vector3(0,4.,.75),"Sail"],[3,Anatomy.VITALS[0][2],"Skull"],[6,Vector3(0,2.14,5.18),"Tail tip"]]:
		var frame=r.global_transform*r.get_bone_pose(point[0])
		for side in [-1.,1.]:
			var start=frame*(point[1]+Vector3.RIGHT*side*2.)
			var ray=-frame.basis.x*side
			var trace=anatomy.trace(r,start,ray,4.)
			check(trace and trace.spans[0][2]==point[2],"missed "+point[2])
			if not trace:continue
			var shot=anatomy.wound(trace,15.,1,preload("res://weapons/carbine.tres"))
			if point[2]=="Sail":
				check(shot.exit and shot.organs.is_empty() and shot.depth<.17,"sail struck organs")
			if point[2]=="Skull":
				check("Brain" in shot.organs and shot.damage==100,"skull missed brain")
	var axis=r.global_transform*r.body_frame
	check(anatomy.trace(r,axis*Vector3(2,5.2,1.),-axis.basis.x,6.).is_empty(),"phantom sail hit")

func run():
	var rigs=[]
	for i in 5:
		var r=Model.new()
		root.add_child(r)
		var pace=8. if i%2 else 0.
		r.position=Vector3(i*40.,-2.65 if i==4 else 0.,0.)
		r.pose(i+1.,pace,1.,float(i%2),i*PI*.5,.08,-1.,float(i==4),float(i==4))
		r.set_meta("pose",{time=1. if i%2 else -1.})
		shots(r)
		var rag=Fall.new()
		root.add_child(rag)
		rag.setup(r,Ground.new(),Vector3.FORWARD*pace)
		rag.strike("Sail",Vector3(0,4.,.75),Vector3.RIGHT*22.)
		rigs.append(rag)
	for frame in 310:
		await physics_frame
		for rag in rigs:
			var r=rag.model
			for j in [3,4,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22]:
				var pivot=rag.pivots[j]
				var parent=r.get_bone_pose(rag.parents[j])
				check((parent*pivot).distance_to(r.get_bone_pose(j)*pivot)<.002,"joint gap "+str(j))
			var jaw=(r.get_bone_pose(3).basis.inverse()*r.get_bone_pose(4).basis).get_euler()
			check(jaw.x<.001 and jaw.x>=-Fall.MAX_GAPE-.001 and absf(jaw.y)+absf(jaw.z)<.001,"jaw detached")
			var body=r.global_transform*(r.body_frame*r.CENTER)
			var floor_y=Ground.new().ground(body.x,body.z).y
			check(body.is_finite() and body.y-floor_y>.5,"body below ground")
			if frame!=309:continue
			var head=r.head.global_position
			var height=head.y-Ground.new().ground(head.x,head.z).y
			var top=INF
			for pt in r.Limbs.SAIL:
				var p=r.global_transform*(r.body_frame*Vector3(0,pt.y,pt.x))
				top=minf(top,p.y-Ground.new().ground(p.x,p.z).y)
			print("Spinosaurus ",body," clearance ",body.y-floor_y," skull ",height," sail ",top," up ",r.body_frame.basis.y)
			check(rag.bodies.is_empty(),"unsettled ragdoll")
			if body.x>130.:
				check(absf(body.y)<.85,"body sank")
			else:
				check(height>.07 and height<1.75,"head height")
				check(body.y-floor_y<1.82,"upright")
				check(top>-.08,"sail buried")
	print("Spinosaurus fall checks ",errors)
	quit(0 if errors.is_empty() else 1)
