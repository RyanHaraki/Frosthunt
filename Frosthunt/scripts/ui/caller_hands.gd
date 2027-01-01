extends Node3D

const LEATHER = preload("res://models/materials/leather.png")
const CANVAS = preload("res://models/materials/canvas.png")
const SIDES = 10
var thumbs: Array[MeshInstance3D] = []

# Sweep elliptical cross sections along each grip. The last column darkens
# folds, seams and the edges that curl behind the housing.
func loft(rings, texture: Texture2D, side: int) -> MeshInstance3D:
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v = 0.0
	for i in rings.size():
		var p: Vector3 = rings[i][0]
		if i: v += p.distance_to(rings[i-1][0])
		var axis = (rings[mini(i+1,rings.size()-1)][0] - rings[maxi(i-1,0)][0]).normalized()
		var width = axis.cross(Vector3.BACK).normalized()
		var depth = width.cross(axis)
		for j in SIDES+1:
			var angle = TAU*j/SIDES
			var normal = width*cos(angle)+depth*sin(angle)
			var light = (.60+.48*normal.y+.42*normal.z-.22*side*normal.x)*rings[i][3]
			tool.set_color(Color(light,light,light))
			tool.set_uv(Vector2(float(j)/SIDES,v))
			var point = p+width*cos(angle)*rings[i][1]+depth*sin(angle)*rings[i][2]
			point.x *= side
			tool.add_vertex(point)
			if i and j:
				var a = (i-1)*(SIDES+1)+j-1
				var b = a+SIDES+1
				for k in [a,b,b+1,a,b+1,a+1]: tool.add_index(k)
	var mesh = MeshInstance3D.new()
	mesh.mesh = tool.commit()
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = texture
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh

func build():
	for side in [-1,1]:
		loft([
			[Vector3(2.18,-1.84,1.28),.42,.40,.73],
			[Vector3(1.47,-.85,.32),.32,.32,.95],
			[Vector3(1.38,-.72,.23),.32,.31,.69],
			[Vector3(1.36,-.67,.20),.28,.29,.97],
			[Vector3(1.32,-.62,.17),.30,.30,1.05],
			[Vector3(1.29,-.58,.14),.30,.29,.70],
			[Vector3(1.27,-.56,.12),.20,.20,.38]],CANVAS,side)
		loft([
			[Vector3(1.35,-.71,.23),.23,.24,.45],
			[Vector3(1.26,-.56,.12),.24,.23,.60],
			[Vector3(1.24,-.53,.10),.25,.25,1.12],
			[Vector3(1.19,-.46,.05),.24,.24,.75],
			[Vector3(1.18,-.44,.04),.21,.22,.47],
			[Vector3(1.16,-.38,-.01),.23,.24,1.12],
			[Vector3(1.15,-.24,-.065),.24,.32,1.25],
			[Vector3(1.16,-.02,-.14),.18,.29,1.13],
			[Vector3(1.16,.17,-.17),.135,.23,1.0],
			[Vector3(1.15,.25,-.19),.105,.15,1.15],
			[Vector3(1.14,.29,-.20),0,0,.8]],LEATHER,side)
		for j in 4:
			var y = .234-j*.181
			loft([
				[Vector3(1.19,y-.055,-.11),.10,.12,.73],
				[Vector3(1.15,y,-.26),.107,.126,1.26],
				[Vector3(1.05,y+.025,-.42),.10,.11,1.12],
				[Vector3(.89,y+.025,-.48),.091,.091,.83],
				[Vector3(.68,y,-.49),.078,.079,1.],
				[Vector3(.63,y,-.49),0,0,.72]],LEATHER,side)
		var thumb = loft([
			[Vector3(0,-.13,-.05),.07,.07,.80],
			[Vector3(0,.02,0),.15,.139,1.15],
			[Vector3(0,.17,.043),.13,.126,1.73],
			[Vector3(0,.22,.05),.114,.11,.54],
			[Vector3(0,.236,.05),.12,.111,1.42],
			[Vector3(0,.363,.016),.106,.096,1.33],
			[Vector3(0,.398,.007),.101,.09,.51],
			[Vector3(0,.408,.005),.10,.09,1.89],
			[Vector3(0,.455,0),.082,.074,1.29],
			[Vector3(0,.49,0),.045,.037,1.32],
			[Vector3(0,.50,0),0,0,1.02]],LEATHER,side)
		thumb.position = Vector3(1.124*side,-.20,.133)
		thumbs.append(thumb)
	pose(1,0,0)

func pose(direction: int, select_amount: float, press_amount: float):
	for i in 2:
		var side = 2*i-1
		var target_y = -.025 if i else (-.15 if direction>0 else .10)
		var amount = press_amount if i else select_amount
		var pad = Vector3(.953*side,.21,.171).lerp(Vector3(.71*side,target_y,.119),amount)
		pad.z += .079*sin(PI*amount)
		var axis = (pad-thumbs[i].position)/.43
		var width = axis.cross(Vector3.BACK).normalized()
		thumbs[i].basis = Basis(width,axis,width.cross(axis).normalized())
