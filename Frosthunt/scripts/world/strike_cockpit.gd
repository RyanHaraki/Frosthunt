extends Node3D

# The flight deck faces +Z. Batch the fixed geometry of each moving part.
var heads: Array[Node3D] = []
var grips: Array[Node3D] = []
var masks: Array[Node3D] = []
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

func visor_point(angle: float,h: float) -> Vector3:
	return Vector3(.198*sin(angle),h*(1.-.27*pow(sin(angle),2))-.003+.011*cos(2.*angle)+.032*exp(-14.*angle*angle)*smoothstep(.0,.07,-h),(.231-2.6*h*h)*cos(angle)+.012)

# Curved respirator shell, contoured to the nose bridge and cheek pads.
func respirator():
	var profile := [
		Vector4(-.093,.029,.001,.028), Vector4(-.073,.066,.005,.05),
		Vector4(-.03,.094,.003,.066), Vector4(.015,.101,-.002,.071),
		Vector4(.041,.077,.006,.064), Vector4(.065,.04,.021,.041),
		Vector4(.096,.021,.023,.023), Vector4(.105,.004,.025,.007)]
	for j in profile.size()-1:
		for i in 32:
			surface.set_color(Color("303a36" if j!=0 else INK))
			for d in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.ZERO,Vector2i.ONE,Vector2i.DOWN]:
				var a:float = (i+d.x)*TAU/32.
				var row:Vector4=profile[j+d.y]
				var tangent:Vector4=profile[mini(j+d.y+1,profile.size()-1)]-profile[maxi(j+d.y-1,0)]
				var axis := Vector3(sin(a)*tangent.y,tangent.x,tangent.z+cos(a)*tangent.w)
				surface.set_normal(Vector3(cos(a)*row.y,0,-sin(a)*row.w).cross(axis).normalized())
				surface.add_vertex(Vector3(sin(a)*row.y,row.x,row.z+cos(a)*row.w))
	# Exhalation valve, knurled locking ring and dark grille.
	for k in 4:
		var radius := [.045,.039,.035,.031]
		oval(Vector3(0,-.008,.06+k*.006),Vector3(radius[k],radius[k],.011),[INK,"65665f","373c38",INK][k],12)
	for k in range(-4,5):
		box(Vector3(0,-.008+.006*k,.089),Vector3(.059-.0014*k*k,.002,.003),"505652")
	for k in 16:
		var a := TAU*k/16.
		box(Vector3(.04*cos(a),-.008+.04*sin(a),.071),Vector3(.005,.003,.006),"595e56",Basis(Vector3.BACK,a))
	for side in [-1.,1.]:
		beam(Vector3(.019*side,.077,.051),Vector3(.05*side,.023,.057),.006,.006,"697168")
		oval(Vector3(.061*side,-.003,.054),Vector3(.011,.011,.004),INK,6)
		oval(Vector3(.061*side,-.003,.058),Vector3(.006,.006,.003),"90938a",6)
		beam(Vector3(.032*side,-.055,.05),Vector3(.067*side,-.025,.042),.005,.007,"565c54")
	oval(Vector3(0,-.065,.024),Vector3(.042,.034,.041),"1c2224",10)

func helmet(p: Vector3,accent: String):
	begin_part()
	oval(Vector3.ZERO,Vector3(.19,.216,.202),"66685d")
	oval(Vector3(0,-.055,.029),Vector3(.176,.17,.188),INK)
	for s in [-1.,1.]:
		oval(Vector3(.18*s,-.022,-.008),Vector3(.044,.096,.084),INK)
		oval(Vector3(.204*s,-.022,-.008),Vector3(.025,.075,.065),STEEL)
		box(Vector3(.228*s,-.017,-.006),Vector3(.009,.018,.081),accent)
		var strap := Vector3(.199*s,-.036,.053)
		var clip := Vector3(.144*s,-.084,.163)
		beam(strap,clip,.032,.013,"434748")
		beam(clip,Vector3(.068*s,-.115,.219),.028,.012,"222729")
		beam(clip,clip.lerp(strap,.34),.039,.019,"7f8480")
		beam(clip.lerp(strap,.08),clip.lerp(strap,.26),.025,.022,INK)
		oval(clip,Vector3(.009,.009,.01),"a6a39b",6)
		for k in 14:
			var a := .46+k*.103
			var tape := Vector3(.19,.216,.202)*1.009
			quad(tape*ring_point((a-.16)*s,.39+k*.063),tape*ring_point(a*s,.39+k*.063),tape*ring_point((a+.103)*s,.453+k*.063),tape*ring_point((a-.057)*s,.453+k*.063),Color(accent).lerp(Color("646959"),.66))
	# Curved coated visor with a rubber gasket.
	for i in 64:
		for j in 18:
			surface.set_color(Color(.04,.05,.06,.3 if j>0 and j<17 else 1.))
			for offset in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var angle=(i+offset.x-32.)*.041
				var h=(j+offset.y-8.)*.0096
				surface.set_normal(Vector3(sin(angle),6.*h,cos(angle)).normalized())
				surface.add_vertex(visor_point(angle,h))
	for sign_ in [-1.,1.]:
		for k in 3:
			var latch := visor_point(sign_*1.17,.039-.034*k)
			oval(latch,Vector3(.009,.009,.009),INK,6)
			oval(latch*1.022,Vector3(.006,.006,.006),"8a8c84",6)
	var head := finish_part(self,p)
	heads.append(head)
	begin_part()
	respirator()
	for k in 33:
		var t := k/32.
		oval(Vector3(.115*sin(t*PI*.7),-.059-.268*t,.024+.042*sin(t*PI)),Vector3(.034,.013,.036),INK if k%2 else "343733",8)
	masks.append(finish_part(head,Vector3(0,-.107,.196)))

func pilot(side: float,accent: String):
	var x := side*.53
	box(Vector3(x,1.04,-.24),Vector3(.62,1.16,.18),INK)
	box(Vector3(x,1.43,-.15),Vector3(.4,.41,.11),STEEL)
	oval(Vector3(x, .86,0),Vector3(.324,.486,.224),"52655e")
	oval(Vector3(x,1.225,0),Vector3(.198,.104,.177),INK)
	for s in [-1.,1.]:
		var anchor:=Vector3(x+.202*s,1.214,.144)
		var buckle:=Vector3(x+.179*s,1.124,.175)
		beam(anchor,buckle,.078,.036,"313738")
		beam(anchor+Vector3(.028,0,.019),buckle+Vector3(.028,0,.019),.004,.003,"858779")
		beam(anchor-Vector3(.028,0,-.019),buckle-Vector3(.028,0,-.019),.004,.003,"858779")
		box(buckle,Vector3(.091,.058,.04),"757b78")
		box(buckle+Vector3(0,0,.021),Vector3(.077,.042,.004),INK)
		box(buckle+Vector3(0,0,.025),Vector3(.069,.026,.006),"4a514b")
		oval(Vector3(x+.223*s,1.185,-.132),Vector3(.061,.154,.184),"272e32",12)
		var shoulder := Vector3(x+.277*s,1.088,0)
		oval(shoulder,Vector3(.139,.152,.159),"597069")
		beam(shoulder,shoulder+Vector3(s*.108,-.33,.193),.173,.192,"41514c")
		beam(Vector3(x+s*.203,1.227,.145),Vector3(x+s*.093,.707,.264),.086,.047,"242c33")
		box(Vector3(x+s*.165,1.026,.218),Vector3(.105,.081,.042),"859497")
		box(Vector3(x+s*.165,1.026,.243),Vector3(.078,.045,.012),INK)
		box(Vector3(x+s*.165,1.026,.252),Vector3(.054,.013,.01),accent)

func setup():
	global_position = Vector3(0,1500,0)
	paint.shader=preload("res://shaders/flight_deck.gdshader")
	paint.set_shader_parameter("field",preload("res://textures/terrain/turbulence.png"))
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
	paint.set_shader_parameter("clock",t)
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
		masks[i].position.y=-.107+breath
		heads[i].rotation.x+=.013*sin(t*8.+i)
	var focus := Vector3(side*.51,1.411+.002*sin(t*19.),.04)
	cam.global_position = global_position+Vector3(side*(.093+local*.041),1.339+.015*local,1.06-.032*local)
	cam.look_at(global_position+focus,Vector3.UP)
	cam.fov = 33. if cut else 35.
