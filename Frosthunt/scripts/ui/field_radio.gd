extends Node3D

const Glove = preload("res://scripts/ui/caller_hands.gd")
var world_model := false
var lift := 0.
var dial: MeshInstance3D
var screen: MeshInstance3D
var turn := 0.
var power := 0.

# Stack bevelled rings around the vertical axis. Paint the light into the
# first-person view as the weapon viewport has no environment lighting.
func shell(rings, sides = 0):
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous = []
	for ring in rings:
		var y = ring[0]
		var w = ring[1]
		var d = ring[2]
		var cut = minf(w,d)*.32
		var outline = [Vector2(-w+cut,d),Vector2(w-cut,d),Vector2(w,d-cut),Vector2(w,-d+cut),
			Vector2(w-cut,-d),Vector2(-w+cut,-d),Vector2(-w,-d+cut),Vector2(-w,d-cut)]
		if sides:
			outline.clear()
			for i in sides:
				outline.append(Vector2.DOWN.rotated(-TAU*i/sides)*Vector2(w,d))
		var points = []
		for p in outline:points.append(Vector3(p.x,y,p.y))
		if previous:
			for i in points.size():
				var a = previous[i-1]
				var b = previous[i]
				var c = points[i]
				var e = points[i-1]
				var n = ((b-a).cross(e-a) if a!=b else (c-a).cross(e-a)).normalized()
				var shade = 1. if world_model else .62+.62*n.dot(Vector3(-.44,.70,.54))
				surface.set_normal(n)
				surface.set_color(Color(ring[3])*Color(shade,shade,shade))
				for pt in [a,c,b,a,e,c]:surface.add_vertex(pt)
		previous = points
	var mesh = MeshInstance3D.new()
	mesh.mesh = surface.commit()
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	if not world_model:mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	add_child(mesh)
	return mesh

func face():
	var art = Image.create(128,256,false,Image.FORMAT_RGB8)
	art.fill(Color("211f19"))
	for inset in 7:
		var color = ["1c1a17","c68c34","ebbf69","b57b2b","c68c34","c68c34","c68c34"][inset]
		art.fill_rect(Rect2i(inset,inset,128-2*inset,256-2*inset),Color(color))
	# Rubber bezel, speaker slots and recessed microphone.
	for panel in [Rect2i(10,16,108,59),Rect2i(10,115,108,113)]:
		art.fill_rect(panel.grow(2),Color("e6b25b"))
		art.fill_rect(panel.grow(1),Color("684117"))
		art.fill_rect(panel,Color("292b29"))
	for i in 10:
		var x = 18 + maxi(0,absi(2*i-9)-5)*4
		art.fill_rect(Rect2i(x,123+i*10,128-2*x,6),Color("555650"))
		art.fill_rect(Rect2i(x,122+i*10,128-2*x,5),Color("070809"))
	for i in 3:
		art.fill_rect(Rect2i(21+6*i,92,4,4),Color("39230e"))
	for x in [14,104]:
		art.fill_rect(Rect2i(x,237,10,10),Color("775428"))
		art.fill_rect(Rect2i(x+1,238,8,8),Color("383632"))
		art.fill_rect(Rect2i(x+2,241,6,2),Color("131310"))
	var rng = RandomNumberGenerator.new()
	rng.seed = 72
	for i in 6500:
		var x = rng.randi_range(0,127)
		var y = rng.randi_range(0,255)
		art.set_pixel(x,y,art.get_pixel(x,y)*rng.randf_range(.86,1.12))
	return art

func display():
	var art = Image.create(96,44,false,Image.FORMAT_RGB8)
	art.fill(Color("efae46"))
	art.fill_rect(Rect2i(0,0,96,3),Color("b87726"))
	art.fill_rect(Rect2i(0,41,96,3),Color("ffd16d"))
	for i in 4:
		art.fill_rect(Rect2i(7+6*i,34-5*i,4,5+5*i),Color("382a14"))
	for segment in [Rect2i(45,6,18,4),Rect2i(45,34,18,4),Rect2i(43,8,4,28),
			Rect2i(61,8,4,28),Rect2i(78,6,4,32)]:
		art.fill_rect(segment,Color("382a14"))
	return ImageTexture.create_from_image(art)

func panel(size, at, ink):
	var mesh = MeshInstance3D.new()
	mesh.mesh = QuadMesh.new()
	mesh.mesh.size = size
	mesh.position = at
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(ink)
	mesh.material_override = mat
	add_child(mesh)
	return mesh

func _ready():
	shell([[-.49,0,0,"121211"],[-.49,.23,.14,"171818"],[-.45,.27,.17,"373634"],
		[.37,.27,.17,"282a29"],[.42,.27,.17,"191918"],[.47,.25,.15,"444544"],
		[.49,.235,.135,"222322"],[.49,0,0,"333331"]])
	shell([[.48,0,0,"121212"],[.48,.071,.071,"171817"],[.56,.071,.071,"333333"],
		[.57,.068,.068,"121211"],[.61,.059,.059,"333432"],[.63,.043,.043,"282727"],
		[1.15,.029,.029,"292a29"],[1.17,.022,.022,"373735"],[1.18,0,0,"2e2f2f"]],12).position.x = -.156
	dial = shell([[.49,.086,.086,"151515"],[.51,.086,.086,"161716"],[.515,.084,.084,"cd852a"],
		[.60,.084,.084,"343534"],[.615,.073,.073,"474845"],[.615,0,0,"292928"]],12)
	dial.position.x = .142
	var stripe = panel(Vector2(.018,.069),Vector3(0,.56,.085),"f0cc83")
	stripe.reparent(dial,false)
	if world_model:return
	var plate = panel(Vector2(.424,.82),Vector3(0,-.028,.171),"ffffff")
	plate.material_override.albedo_texture = ImageTexture.create_from_image(face())
	screen = panel(Vector2(.318,.142),Vector3(0,.236,.173),"ffffff")
	var lcd = ShaderMaterial.new()
	lcd.shader = preload("res://shaders/radio_lcd.gdshader")
	lcd.set_shader_parameter("display",display())
	screen.material_override = lcd
	var glove = Glove.new()
	add_child(glove)
	glove.loft([[Vector3(1.36,-1.68,1.04),.39,.37,.82],
		[Vector3(.59,-.67,.22),.31,.28,.98],[Vector3(.57,-.62,.19),.30,.28,.58],
		[Vector3(.54,-.59,.16),.30,.28,1.14],[Vector3(.49,-.53,.13),.28,.26,.74],
		[Vector3(.45,-.48,.11),.18,.18,.39]],Glove.CANVAS,1)
	glove.loft([[Vector3(.52,-.60,.15),.21,.19,.50],[Vector3(.48,-.50,.10),.23,.21,1.16],
		[Vector3(.44,-.46,.07),.21,.20,.60],[Vector3(.41,-.38,.04),.22,.23,1.1],
		[Vector3(.39,-.20,-.02),.22,.26,1.14],[Vector3(.38,.01,-.06),.18,.22,1.12],
		[Vector3(.36,.10,-.08),.12,.16,1.12],[Vector3(.34,.15,-.10),0,0,.74]],Glove.LEATHER,1)
	for i in 4:
		var y = .11-i*.16
		glove.loft([[Vector3(.42,y-.05,-.10),.08,.10,.8],[Vector3(.33,y,-.19),.09,.12,1.19],
			[Vector3(.16,y+.01,-.24),.087,.10,1.09],[Vector3(-.18,y,-.24),.079,.086,1.02],
			[Vector3(-.29,y,-.16),.077,.074,1.23],[Vector3(-.31,y-.01,.017),.078,.075,1.43],
			[Vector3(-.30,y-.012,.074),.069,.06,1.61],[Vector3(-.28,y-.018,.123),.044,.03,1.65],
			[Vector3(-.25,y-.021,.14),0,0,1.48]],Glove.LEATHER,1)
	glove.loft([[Vector3(.40,-.26,.12),.11,.12,.7],[Vector3(.34,-.13,.17),.13,.12,1.26],
		[Vector3(.29,-.05,.22),.11,.10,1.47],[Vector3(.25,.00,.24),.086,.08,.59],
		[Vector3(.23,.02,.25),.093,.097,1.38],[Vector3(.15,.064,.25),.092,.086,1.48],
		[Vector3(.104,.077,.25),.063,.070,1.33],[Vector3(.067,.08,.25),0,0,1.2]],Glove.LEATHER,1)

func advance(dt,now,stride,moving,equipped,active):
	lift = move_toward(lift,1. if equipped else 0.,dt*4.)
	turn = move_toward(turn,1. if active else 0.,dt*7.)
	dial.rotation.y = lerpf(-.53,.53,turn)
	# Only the power switch drives the LCD. Stowing leaves the display on.
	power = move_toward(power,1. if active else 0.,dt / (.24 if active else .15))
	screen.material_override.set_shader_parameter("power",power)
	position = Vector3(.93+.03*sin(stride*.5)*moving,-.57+.016*cos(stride)*moving+.009*sin(now*2.)-2.35*(1.-lift)**2,-2.03)
	rotation = Vector3(-.17-.30*(1.-lift),-.21,.13+.012*sin(now*1.6))
