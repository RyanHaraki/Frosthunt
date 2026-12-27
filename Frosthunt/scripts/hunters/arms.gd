extends RefCounted
# Local materials only. Never modify the shared weapon or a teammate's skin.
const SHADER=preload("res://scripts/hunters/arms.gdshader")
const SHEETS=[
	preload("res://models/hunter/ranger_0.png"),preload("res://models/hunter/scout_0.png"),
	preload("res://models/hunter/veteran_0.png"),preload("res://models/hunter/tracker_0.png")]
const PARTS=["sleeve","glove","binding","stitch"]
var outfit=-1
var materials={}

func select(index):
	if outfit==index:return
	outfit=index
	for mat in materials.values():dress(mat)

func dress(mat):
	mat.set_shader_parameter("outfit",SHEETS[maxi(0,outfit)])
	mat.set_shader_parameter("bare",outfit<=0)

func surface(key,handheld=false):
	var id=key+("_scanner" if handheld else "")
	if not materials.has(id):
		var mat=ShaderMaterial.new()
		mat.shader=SHADER
		mat.set_shader_parameter("part",PARTS.find(key))
		mat.set_shader_parameter("handheld",handheld)
		dress(mat)
		materials[id]=mat
	return materials[id]

# One continuous forearm avoids the overlapping cloth folds on exposed skin.
# Keep the weapon rig's local +Z axis and its wrist and elbow anchors.
var forearm:ArrayMesh
func forearm_mesh():
	if forearm:return forearm
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings=[[-.045,.055],[.035,.064],[.061,.065],[.066,.059],[.19,.073],[.36,.084],[.62,.088]]
	const SIDES=10
	for ring in rings:
		for i in SIDES:
			var radial=Vector3(cos(TAU*i/SIDES),sin(TAU*i/SIDES),0)
			tool.set_normal(radial)
			tool.add_vertex(radial*ring[1]+Vector3.BACK*ring[0])
	for j in rings.size()-1:
		for i in SIDES:
			var a=j*SIDES+i
			var b=j*SIDES+(i+1)%SIDES
			for k in [a,a+SIDES,b,b,a+SIDES,b+SIDES]:tool.add_index(k)
	forearm=tool.commit()
	return forearm
