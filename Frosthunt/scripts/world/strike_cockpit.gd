extends Node3D

# The flight deck faces +Z. Batch the fixed geometry of each moving part.
var heads: Array[Node3D] = []
var grips: Array[Node3D] = []
var masks: Array[Node3D] = []
var surface: SurfaceTool
var paint := StandardMaterial3D.new()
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

func oval(p: Vector3,r: Vector3,hex: String):
	for j in 8:
		var lat := (j-4)*PI/8.
		for i in 14:
			var angle := (i-.5)*TAU/14.
			var a := ring_point(angle,lat)
			var b := ring_point(angle+TAU/14.,lat)
			var c := ring_point(angle+TAU/14.,lat+PI/8.)
			var d := ring_point(angle,lat+PI/8.)
			quad(p+a*r,p+b*r,p+c*r,p+d*r,shade(hex,((a+b+c+d)/r).normalized()))

func visor_point(angle: float,h: float) -> Vector3:
	return Vector3(.198*sin(angle),h+.026*absf(sin(angle)),(.233-3.*h*h)*cos(angle)+.008)

func helmet(p: Vector3,accent: String):
	begin_part()
	oval(Vector3.ZERO,Vector3(.19,.216,.202),"93a4ad")
	oval(Vector3(0,-.055,.029),Vector3(.176,.17,.188),INK)
	for s in [-1.,1.]:
		oval(Vector3(.18*s,-.022,-.008),Vector3(.044,.096,.084),INK)
		oval(Vector3(.204*s,-.022,-.008),Vector3(.025,.075,.065),STEEL)
		box(Vector3(.228*s,-.017,-.006),Vector3(.009,.018,.081),accent)
		beam(Vector3(.2*s,-.05,.04),Vector3(.081*s,-.123,.21),.035,.027,"78868d")
		beam(Vector3(.109*s,.173,.055),Vector3(.091*s,.105,.168),.031,.018,accent)
	# Faceted mirror with a sharp horizon and instrument reflections.
	var heights := [-.071,-.06,-.037,-.014,-.009,.031,.044,.076,.095]
	var tones := [INK,"102438","173c51","74cde2","396983","477d98","244358",INK]
	for i in 12:
		var a := (i-6)*.22
		for j in 8:
			var color := Color(tones[j]).darkened(absf(a+.31)*.29)
			quad(visor_point(a,heights[j]),visor_point(a+.22,heights[j]),visor_point(a+.22,heights[j+1]),visor_point(a,heights[j+1]),color)
	for k in 5:
		var x := -.12+k*.026
		box(Vector3(x,-.032,.241-2.98*x*x),Vector3(.016,.007,.008),ICE)
	var head := finish_part(self,p)
	heads.append(head)
	begin_part()
	oval(Vector3.ZERO,Vector3(.102,.093,.076),"36454a")
	beam(Vector3(0,.083,.016),Vector3(0,-.015,.069),.051,.032,"637175")
	for k in 4:
		box(Vector3(0,-.004-.011*k,.075),Vector3(.079-.008*k,.006,.01),INK)
	for k in 13:
		var t := k/12.
		oval(Vector3(.115*sin(t*PI*.7),-.059-.268*t,.024+.042*sin(t*PI)),Vector3(.042,.032,.043),INK if k%2 else "49595c")
	masks.append(finish_part(head,Vector3(0,-.107,.196)))

func pilot(side: float,accent: String):
	var x := side*.53
	box(Vector3(x,1.04,-.24),Vector3(.62,1.16,.18),INK)
	box(Vector3(x,1.43,-.15),Vector3(.4,.41,.11),STEEL)
	oval(Vector3(x, .86,0),Vector3(.324,.486,.224),"52655e")
	oval(Vector3(x,1.225,0),Vector3(.198,.104,.177),INK)
	for s in [-1.,1.]:
		var shoulder := Vector3(x+.277*s,1.088,0)
		oval(shoulder,Vector3(.139,.152,.159),"597069")
		beam(shoulder,shoulder+Vector3(s*.108,-.33,.193),.173,.192,"41514c")
		beam(Vector3(x+s*.203,1.227,.145),Vector3(x+s*.093,.707,.264),.086,.047,"242c33")
		box(Vector3(x+s*.165,1.026,.218),Vector3(.105,.081,.042),"859497")
		box(Vector3(x+s*.165,1.026,.243),Vector3(.078,.045,.012),INK)
		box(Vector3(x+s*.165,1.026,.252),Vector3(.054,.013,.01),accent)

func setup():
	global_position = Vector3(0,1500,0)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.disable_fog = true
	begin_part()
	box(Vector3(0,1,-.84),Vector3(3.4,2.4,.09),"182634")
	box(Vector3(0,2.04,0),Vector3(3.4,.09,3.),INK)
	for side in [-1.,1.]:
		pilot(side,GOLD if side<0 else ICE)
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
		helmet(Vector3(s*.53,1.432,0),GOLD if s<0 else ICE)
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
	var cut := t>=1.65
	var local := t-1.65 if cut else t
	var s := 1. if cut else -1.
	var turn := smoothstep(.14,.49,t)-smoothstep(1.15,1.58,t)
	var lean := smoothstep(1.65,2.07,t)-smoothstep(3.22,3.58,t)
	var punch := smoothstep(2.56,2.84,t)-smoothstep(3.01,3.46,t)
	heads[0].rotation = Vector3(.05+.097*turn,.08+.49*turn,-.082*turn)
	heads[1].rotation = Vector3(.04+.11*lean+.16*punch,-.51+.43*lean,.083*lean)
	heads[1].position.z = .072*lean+.043*punch
	grips[1].rotation.x = .42*punch
	for i in 2:
		var speech := 1. if (cut==(i==1) and local<1.51) else 0.
		var movement := speech*absf(sin(local*14.7)*cos(local*5.2))
		masks[i].position.y = -.107-.009*movement
		heads[i].rotation.x += .038*movement+.008*sin(t*9.+i)
	var focus := Vector3(s*.487,1.328+.003*sin(t*19.),.04)
	cam.global_position = global_position+Vector3(s*.085,1.27+.042*local,1.115-.066*local)
	cam.look_at(global_position+focus,Vector3.UP)
	cam.fov = 43. if cut else 45.
