extends Node3D

var plates = [preload("res://textures/caller/raptor.png")]
var selected := 0
var world_model := false
var hands: Node3D
var keys := []
var screen: MeshInstance3D
var direction := 1
var scroll_time := 0.
var press_time := 0.
var lift := 0.
var power := 0.
var powering_up := false
var cue: AudioStreamPlayer
const POWER_ON = preload("res://audio/lcd_pixels_on.wav")
const POWER_OFF = preload("res://audio/lcd_pixels_off.wav")

# Extrude the face outline. The front texture carries all shallow detail.
func part(size: Vector2, depth: float, at: Vector3, ink: Color, texture = null, round_key := false):
	var outline = PackedVector2Array()
	if round_key:
		for i in 20:
			outline.append(Vector2.RIGHT.rotated(i*TAU/20.)*size*.5)
	else:
		var cut = size.y*.18
		var x = size.x*.5
		var y = size.y*.5
		outline = PackedVector2Array([Vector2(x-cut,y),Vector2(-x+cut,y),Vector2(-x,y-cut),
			Vector2(-x,-y+cut),Vector2(-x+cut,-y),Vector2(x-cut,-y),Vector2(x,-y+cut),Vector2(x,y-cut)])
	var body = MeshInstance3D.new()
	body.mesh = ArrayMesh.new()
	for front in [false,true]:
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in outline.size():
			var a = outline[i]
			var b = outline[(i+1)%outline.size()]
			var edge = (b-a).normalized()
			var shade = .58-.27*edge.x-.10*edge.y
			if world_model and not front:
				# Observers see the back of the case and shoulder pads.
				for p in [Vector2.ZERO,a,b]:
					st.set_uv(p*Vector2(1,-1)/size+Vector2(.5,.5))
					st.set_color(Color.WHITE)
					st.add_vertex(Vector3(p.x,p.y,-depth))
			var points = [Vector2.ZERO,a,b] if front else [a,b,b,b,a,a]
			for j in points.size():
				var p = points[j]
				st.set_uv(p*Vector2(1,-1)/size+Vector2(.5,.5))
				st.set_color(Color.WHITE if front else Color(shade,shade,shade))
				st.add_vertex(Vector3(p.x,p.y,0 if front or j in [0,1,5] else -depth))
		var mat = StandardMaterial3D.new()
		if world_model:
			st.generate_normals()
			mat.roughness = .84
		else:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = (Color.WHITE if texture else ink) if front else ink
		if front: mat.albedo_texture = texture
		st.set_material(mat)
		st.commit(body.mesh)
	add_child(body)
	body.position = at
	return body

func _ready():
	part(Vector2(2.04,1.04),.31,Vector3(0,0,-.07),Color("423b34"))
	part(Vector2(2,1),.08,Vector3.ZERO,Color("b65320"),preload("res://art_caller.png"))
	for side in [-1,1]:
		var cap = part(Vector2(.49,.47),.22,Vector3(.66*side,.50,-.11),Color("463e39"))
		cap.rotation.x = -.39
		for i in 2:
			part(Vector2(.50,.035),.205,Vector3(.66*side,.556+.09*i,-.10-.035*i),Color("211f1d"))
		var key = part(Vector2(.248,.185),.05,Vector3(-.70,.10 if side<0 else -.15,.05),
			Color("3b3531"),preload("res://textures/caller/arrow.png"))
		if side>0: key.rotation.z = PI
		keys.append(key)
	keys.append(part(Vector2(.372,.372),.06,Vector3(.70,-.025,.06),Color("a34114"),
		preload("res://textures/caller/call.png"),true))
	screen = MeshInstance3D.new()
	screen.mesh = QuadMesh.new()
	screen.mesh.size = Vector2(.884,.504)
	screen.position = Vector3(0,-.035,.004)
	var lcd = ShaderMaterial.new()
	lcd.shader = preload("res://shaders/caller_lcd.gdshader")
	lcd.set_shader_parameter("display", plates[selected])
	screen.material_override = lcd
	add_child(screen)
	if world_model:
		var rear = part(Vector2(1.12,.64),.035,Vector3(0,-.03,-.38),Color("262421"))
		rear.rotation.y = PI
		rear.position.z -= .035
		for i in 4:
			part(Vector2(.69,.043),.015,Vector3(0,.11-.094*i,-.422),Color("100e0d"))
		return
	cue = AudioStreamPlayer.new()
	cue.volume_db = -17.
	cue.bus=&"World"
	add_child(cue)
	hands = preload("res://scripts/ui/caller_hands.gd").new()
	add_child(hands)
	hands.build()

func configure(choices):
	plates=choices
	selected=0
	if screen:screen.material_override.set_shader_parameter("display",plates[0])

func cycle(step: int):
	direction = step
	selected = posmod(selected+step,plates.size())
	screen.material_override.set_shader_parameter("display", plates[selected])
	scroll_time = .28

func reset_screen():
	lift = 0.
	power = 0.
	powering_up = false
	cue.stop()

func animate_screen(dt, equipped):
	# Delay startup until the glass clears the bottom of the frame.
	var active = equipped and lift >= .64
	if powering_up != active:
		powering_up = active
		cue.stream = POWER_ON if active else POWER_OFF
		cue.play()
	power = move_toward(power,1. if active else 0.,dt / (.24 if active else .15))
	screen.material_override.set_shader_parameter("power",power)

func advance(dt,now,stride,moving,equipped):
	lift = move_toward(lift,1. if equipped else 0.,dt*4.)
	animate_screen(dt,equipped)
	position = Vector3(.46+.035*sin(stride*.5)*moving,-.62+.018*cos(stride)*moving+.009*sin(now*2.)-1.8*(1.-lift)**2,-2.21)
	rotation = Vector3(-.17-.38*(1.-lift),-.14,.025+.009*sin(now*1.6))
	scroll_time = maxf(0.,scroll_time-dt)
	press_time = maxf(0.,press_time-dt)
	var scroll = sin(PI*scroll_time/.28)
	var press = sin(PI*press_time/.34)
	hands.pose(direction,scroll,press)
	keys[0].position.z = .05-(.028*scroll**4 if direction<0 else 0.)
	keys[1].position.z = .05-(.028*scroll**4 if direction>0 else 0.)
	keys[2].position.z = .06-.035*press**4
	screen.material_override.set_shader_parameter("dim",1.-.19*scroll)
