extends Node3D

# The flight deck faces +Z. Batch the fixed geometry of each moving part.
var heads: Array[Node3D] = []
var grips: Array[Node3D] = []
const Crew=preload("res://models/flight/crew.glb")
var visor=ShaderMaterial.new()
var face=ShaderMaterial.new()
var surface: SurfaceTool
var paint := ShaderMaterial.new()
const INK = "0b121e"
const STEEL = "45596b"
const ICE = "7ffff1"
const GOLD = "ffad48"

func begin_part():
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish_part(parent: Node3D, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = surface.commit()
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = at
	return part

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color):
	surface.set_color(tint)
	surface.set_normal((b-a).cross(c-a).normalized())
	for v in [a,b,c,a,c,d]:
		surface.add_vertex(v)

# Bake a cool skylight and warm panel bounce into each facet.
func shade(hex: String, normal: Vector3) -> Color:
	var col := Color(hex)
	var key := maxf(0.,normal.dot(Vector3(-.55,.78,.3)))
	var fill := maxf(0.,normal.dot(Vector3(.67,-.46,.58)))
	return col * Color(.45+.52*key+.55*fill,.53+.62*key+.29*fill,.63+.73*key+.1*fill)

func box(p: Vector3,size: Vector3,hex: String,rot:=Basis.IDENTITY):
	for i in 3:
		var u := rot[(i+1)%3]*size[(i+1)%3]*.5
		var v := rot[(i+2)%3]*size[(i+2)%3]*.5
		for signum in [-1.,1.]:
			var n: Vector3 = rot[i]*signum
			var q := p+n*size[i]*.5
			quad(q-u-v,q+u-v,q+u+v,q-u+v,shade(hex,n))

func beam(a: Vector3,b: Vector3,w: float,depth: float,hex: String):
	var y := (b-a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z)<.98 else Vector3.UP).normalized()
	box((a+b)*.5,Vector3(w,a.distance_to(b),depth),hex,Basis(x,y,x.cross(y)))

func ring_point(angle: float,lat: float) -> Vector3:
	return Vector3(sin(angle)*cos(lat),sin(lat),cos(angle)*cos(lat))

func oval(p: Vector3,r: Vector3,hex: String,steps:=20):
	for j in steps:
		var lat := (j-steps*.5)*PI/steps
		for i in steps*2:
			var angle := (i-.5)*PI/steps
			var a := ring_point(angle,lat)
			var b := ring_point(angle+PI/steps,lat)
			var c := ring_point(angle+PI/steps,lat+PI/steps)
			var d := ring_point(angle,lat+PI/steps)
			surface.set_color(Color(hex))
			for q in [a,b,c,a,c,d]:
				surface.set_normal((q/r).normalized())
				surface.add_vertex(p+q*r)

func pilot(side:float):
	var airman=Crew.instantiate()
	add_child(airman)
	airman.position=Vector3(side*.53,1.432,0)
	var head=Node3D.new()
	airman.add_child(head)
	heads.append(head)
	for part in airman.find_children("*","MeshInstance3D"):
		if part.name!="Suit":part.reparent(head,false)
		match part.name:
			"Glass":part.material_override=visor
			"Face":part.material_override=face
			_:part.material_override=paint
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# A monochrome 5x7 matrix, mapped onto the visor curvature with its own UVs.
func order_display() -> ImageTexture:
	var glyphs := {
		"N":[17,25,25,21,19,19,17], "E":[31,16,16,30,16,16,31],
		"W":[17,17,17,21,21,21,10], "O":[14,17,17,17,17,17,14],
		"R":[30,17,17,30,20,18,17], "D":[30,17,17,17,17,17,30],
		"S":[15,16,16,14,1,1,30]}
	var image := Image.create(66,13,false,Image.FORMAT_L8)
	var x := 5
	for ch in "NEW ORDERS":
		if ch==" ":
			x+=3
			continue
		for row in 7:
			for bit in 5:
				if glyphs[ch][row] & (16 >> bit):
					image.set_pixel(x+bit,row+3,Color.WHITE)
		x+=6
	for edge in [1,64]:
		for y in range(2,11):
			image.set_pixel(edge,y,Color.WHITE)
		for y in [2,10]:
			image.set_pixel(2 if edge==1 else 63,y,Color.WHITE)
	return ImageTexture.create_from_image(image)

func setup():
	global_position = Vector3(0,1500,0)
	paint.shader=preload("res://shaders/flight_deck.gdshader")
	visor.shader=preload("res://shaders/crew_glass.gdshader")
	face.shader=preload("res://shaders/crew_face.gdshader")
	face.set_shader_parameter("crew",preload("res://textures/flight_crew.png"))
	visor.set_shader_parameter("orders",order_display())
	paint.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
	begin_part()
	box(Vector3(0,1,-.84),Vector3(3.4,2.4,.09),"182634")
	box(Vector3(0,2.04,0),Vector3(3.4,.09,3.),INK)
	for side in [-1.,1.]:
		box(Vector3(.53*side,1.17,-.24),Vector3(.59,1.09,.16),INK)
		box(Vector3(1.56*side,1.3,0),Vector3(.04,1.9,3.),"759bbc")
		box(Vector3(1.42*side,.61,0),Vector3(.34,.91,3.),INK)
		box(Vector3(1.42*side,1.068,0),Vector3(.38,.046,3.),STEEL)
		for k in 5:
			var z := -.75+k*.33
			box(Vector3(1.24*side,.913,z),Vector3(.047,.241,.312),STEEL)
			box(Vector3(1.21*side,.913,z),Vector3(.028,.206,.279),INK)
			for j in 6:
				var h := .044+.012*((k+j*3)%7)
				box(Vector3(1.19*side,.848+h*.5,z+.037*j-.096),Vector3(.012,h,.022),GOLD if j==k else ICE)
		for z in [-.69,-.13,.64]:
			beam(Vector3(1.49*side,.98,z),Vector3(.91*side,2.06,z),.117,.135,STEEL)
			beam(Vector3(1.433*side,.98,z),Vector3(.853*side,2.06,z),.047,.144,INK)
		box(Vector3(1.165*side,1.827,0),Vector3(.105,.142,3.),INK)
		box(Vector3(.573*side,1.841,-.702),Vector3(.72,.024,.02),ICE)
		for j in 7:
			var q := Vector3(.34*side,1.36+j*.057,-.68)
			box(q,Vector3(.239,.052,.06),"343f46")
			box(q+Vector3(0,0,.034),Vector3(.209,.041,.015),INK)
			for k in 6:
				box(q+Vector3(.03*k-.075,.007,.05),Vector3(.017,.006,.008),GOLD if (j*7+k)%8==0 else "8ba4ac")
				box(q+Vector3(.03*k-.075,-.005,.054),Vector3(.008,.012,.01),"515b62")
		for row in 3:
			var p := Vector3(side*1.037,.896+row*.229,-.638)
			box(p,Vector3(.324,.21,.08),STEEL)
			box(p+Vector3(0,0,.045),Vector3(.295,.18,.01),INK)
			for k in 6:
				box(p+Vector3(.037*k-.093,.046,.059),Vector3(.023,.01,.01),GOLD if k==row else ICE)
				box(p+Vector3(.037*k-.093,-.033,.059),Vector3(.02,.051,.024),STEEL)
	box(Vector3(0,1.167,-.692),Vector3(.306,1.44,.088),INK)
	for k in 10:
		box(Vector3(0,1.23+k*.049,-.632),Vector3(.21,.024,.027),STEEL)
	finish_part(self,Vector3.ZERO)
	for s in [-1.,1.]:
		pilot(s)
		begin_part()
		beam(Vector3.ZERO,Vector3(0,.352,0),.061,.068,INK)
		box(Vector3(0,.351,0),Vector3(.104,.075,.101),STEEL)
		box(Vector3(0,.394,0),Vector3(.04,.018,.049),"ff5934")
		oval(Vector3(0,.261,0),Vector3(.098,.105,.101),"263437")
		for j in 4:
			box(Vector3(0,.197+.038*j,.079),Vector3(.122,.031,.036),"495854")
		beam(Vector3(0,.258,-.028),Vector3(-.169,.12,-.326),.14,.141,"41514c")
		grips.append(finish_part(self,Vector3(s*.53-.219,.684,.493)))

func advance(t: float,cam: Camera3D):
	for mat in [paint,visor,face]:mat.set_shader_parameter("clock",t)
	var cut := t>=3.
	var local := t-3. if cut else t
	var side := 1. if cut else -1.
	var turn := smoothstep(.65,1.45,t)-smoothstep(2.7,3.4,t)
	var check := smoothstep(2.9,3.45,t)-smoothstep(4.,4.78,t)
	heads[0].rotation = Vector3(.16-.15*turn,.12+.55*turn,-.095*turn)
	heads[1].rotation = Vector3(.06+.24*check,-.59+.51*check,.038*check)
	heads[1].position.z = .048*check
	grips[1].rotation.x = .26*smoothstep(5.,5.85,t)
	for i in 2:
		var breath := .002*sin(t*4.+i)
		heads[i].position.y=breath
		heads[i].rotation.x+=.013*sin(t*8.+i)
	var focus := Vector3(side*.51,1.355+.002*sin(t*19.),.04)
	cam.global_position = global_position+Vector3(side*(.093+local*.041),1.339+.015*local,1.06-.032*local)
	cam.look_at(global_position+focus,Vector3.UP)
	cam.fov = 39. if cut else 41.
