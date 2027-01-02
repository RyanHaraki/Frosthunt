extends "res://scripts/animals/wounds.gd"
# Ellipsoids use local coordinates of the moving bone. Rates are game units/s.
const ORGANS=[
 ["Brain","Skull",Vector3(0,.093,-.125),Vector3(.095,.082,.122),"e6b484",100,0.],
 ["Heart","Core",Vector3(0,-.14,-.78),Vector3(.128,.141,.145),"eb5146",18,24.],
 ["Left lung","Core",Vector3(-.155,.105,-.57),Vector3(.142,.175,.32),"db8d8a",14,4.5],
 ["Right lung","Core",Vector3(.155,.105,-.57),Vector3(.142,.175,.32),"db8d8a",14,4.5],
 ["Liver","Core",Vector3(0,-.116,-.397),Vector3(.226,.145,.201),"b36443",11,6.],
 ["Spine","Core",Vector3(0,.296,-.346),Vector3(.054,.05,.575),"dfce99",34,1.1],
 ["Gut","Core",Vector3(0,-.052,-.044),Vector3(.202,.176,.173),"ae9176",5,1.3]]
var trees={}
func _init():
	organs=ORGANS
func prepare(model):
	for part in model.get_children():
		# Hidden rigid parts remain the hit proxies for the skinned body and face.
		if not part is MeshInstance3D or part.name=="Face":continue
		var tree=TriangleMesh.new()
		tree.create_from_faces(part.mesh.get_faces())
		trees[str(part.name)]=tree
func trace(model,origin,dir,limit):
	var inv=model.global_transform.affine_inverse()
	var p=inv*origin
	var ray=inv.basis*dir
	var spans=[]
	var pose={}
	for node in model.get_children():
		var label=str(node.name)
		pose[label]=node.transform
		if not trees.has(label):continue
		var local=node.transform.affine_inverse()
		var o=local*p
		var v=local.basis*ray
		var tree=trees[label]
		var cursor=-.002
		# Use both crossings of each closed mesh, including separated limbs.
		for pair in 12:
			var a=tree.intersect_ray(o+v*cursor,v)
			if a.is_empty():break
			var start=(a.position-o).dot(v)
			var b=tree.intersect_ray(a.position+v*.00025,v)
			if b.is_empty():break
			var end=(b.position-o).dot(v)
			if end>start+.0005:spans.append([start,end,label])
			cursor=end+.00025
	if spans.is_empty():return {}
	spans.sort_custom(func(a,b):return a[0]<b[0])
	if spans[0][0]>limit:return {}
	return {start=spans[0][0],spans=spans,p=p,ray=ray,pose=pose}
