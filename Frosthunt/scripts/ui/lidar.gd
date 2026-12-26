extends Node3D
# The reader only receives a snapshot of nearby ground marks. It has no
# access to animal positions, map pins, or the host's perception state.
const PRINT_LIFE=preload("res://scripts/world/trails.gd").LIFE
const RANGE=14.
const SWEEP=1.2
const LIFE=4.6
var age=LIFE
var lift=0.
var origin=Vector3.ZERO
var hits=[]
var visible_hits={}
var direction=null
var samples=0
var dismissed=false
var held=false
var screen
var chirp
var sounded=false
var display_clock=0.
var surface
var traces

func setup(land,trails):
	surface=land.earth
	traces=trails.multimesh.mesh.material
	hide()
	if DisplayServer.get_name()=="headless":return
	chirp=AudioStreamWAV.new()
	chirp.format=AudioStreamWAV.FORMAT_16_BITS
	chirp.mix_rate=22050
	var pcm=PackedByteArray()
	pcm.resize(6616)
	for i in 3308:
		var t=i/22050.
		var envelope=smoothstep(0.,.006,t)*exp(-25.*t)
		pcm.encode_s16(i*2,int(28000.*envelope*sin(TAU*(940.*t+800.*t*t))))
	chirp.data=pcm
	build()

func collect(land,marks,eye,now):
	hits.clear()
	visible_hits.clear()
	for e in marks:
		if e[4]!=0. or (is_finite(e[6]) and now-e[6]>PRINT_LIFE):continue
		var offset=Vector2(e[0]-origin.x,e[1]-origin.z)
		if offset.length_squared()>RANGE*RANGE:continue
		var ground=land.ground(e[0],e[1])
		if not land.clear_line(eye,ground+Vector3.UP*.07):continue
		hits.append([offset.length(),e])
		visible_hits[Vector2(e[0],e[1])]=true
	hits.sort_custom(func(a,b):return a[0]<b[0])

# Use the closest print as the lead. Do not average crossing trails.
func resolve(radius):
	direction=null
	samples=0
	var axis=Vector2.ZERO
	var lead=null
	for hit in hits:
		if hit[0]>radius:break
		var e=hit[1]
		if lead==null:lead=e
		if absf(e[3]-lead[3])>.001 or absf(angle_difference(lead[2],e[2]))>.72:continue
		axis+=Vector2.from_angle(e[2])
		samples+=1
		if samples==3:break
	if samples>0:direction=axis.angle()

func pulse(game):
	var t=game.tracking
	if t.reading!=null or t.candidate!=null or t.carcass!=null:
		game.overlay.notice=t.track(game.pos)
		game.overlay.timeout=game.elapsed+1.5
	dismissed=false
	held=true
	if age<SWEEP+.25:return
	origin=game.pos
	age=0.
	sounded=false
	collect(game.valley,game.trails.scan_marks,game.cam.global_position,game.elapsed)
	resolve(0.)
	game.trails.next_update=0.
	game.sample_sound(chirp,origin,true,-18.,.76)

func lower():
	held=false

func dismiss():
	held=false
	dismissed=true

func advance(game,live,dt):
	if age>=LIFE and lift<=0. and not held:return
	if not live or game.gear==2 or origin.distance_to(game.pos)>24.:
		held=false
		age=LIFE
	age=minf(LIFE,age+dt)
	var radius=RANGE*clampf((age-.18)/SWEEP,0.,1.)
	var reveal=1.-smoothstep(3.1,LIFE,age)
	if age<LIFE:
		resolve(radius)
		if samples>0 and not sounded:
			sounded=true
			game.sample_sound(chirp,origin,true,-20.,1.32)
	if age>=LIFE:visible_hits.clear()
	var sweep=Vector4(origin.x,origin.z,radius,reveal)
	surface.set_shader_parameter("sweep",sweep if age<SWEEP+.18 else Vector4.ZERO)
	traces.set_shader_parameter("sweep",sweep)
	if Input.is_mouse_button_pressed(2):dismiss()
	var up=live and not dismissed and game.gear!=2 and (held or age<2.35)
	lift=move_toward(lift,1. if up else 0.,dt*4.8)
	visible=lift>0. and live and game.gear!=2
	if not visible or screen==null:return
	var blend=smoothstep(0.,1.,lift)
	var bob=game.moving*.007*sin(game.step)
	position=Vector3(.266+bob,-.164+bob-.43*(1.-blend),-.49)
	rotation=Vector3(-.16-.34*(1.-blend),-.27,.058+.018*sin(game.elapsed*2.3))
	scale=Vector3.ONE*tan(deg_to_rad(game.cam.fov)*.5)/tan(deg_to_rad(37.))
	position*=scale.x
	display_clock-=dt
	if display_clock<=0.:
		display_clock=.04
		screen.yaw=game.yaw
		screen.radius=radius
		screen.queue_redraw()
		screen.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE

func material(color,grain=false):
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	mat.roughness=.72
	if grain:
		mat.albedo_texture=preload("res://textures/terrain/grain.png")
		mat.albedo_color*=1.35
	return mat

func part(mesh,where,mat):
	var piece=MeshInstance3D.new()
	piece.mesh=mesh
	piece.material_override=mat
	piece.position=where
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece

func block(where,size,mat):
	var box=BoxMesh.new()
	box.size=size
	return part(box,where,mat)

func rounded(where,size,mat):
	var mesh=SphereMesh.new()
	mesh.radial_segments=10
	mesh.rings=5
	var piece=part(mesh,where,mat)
	piece.scale=size
	return piece

func build():
	var rubber=material("252621")
	var glove=material("37332b",true)
	var steel=material("8d8972")
	var field=material("636648",true)
	var cloth=material("61543e",true)
	var amber=material("e69936")
	amber.emission_enabled=true
	amber.emission=Color("c47c18")
	# Rubber corners, recessed CRT, machined fasteners and a ribbed grip.
	block(Vector3.ZERO,Vector3(.205,.257,.06),rubber)
	block(Vector3(0,0,.012),Vector3(.197,.241,.057),field)
	block(Vector3(0,.012,.042),Vector3(.18,.151,.014),steel)
	block(Vector3(0,.012,.049),Vector3(.175,.146,.012),rubber)
	for side in [-1,1]:
		for end in [-1,1]:
			block(Vector3(.094*side,.108*end,0),Vector3(.028,.049,.084),rubber)
			var bolt=rounded(Vector3(.074*side,.104*end,.041),Vector3(.012,.012,.005),steel)
			block(bolt.position+Vector3(0,0,.003),Vector3(.008,.002,.001),rubber).rotation.z=.72*side
	for j in 7:
		block(Vector3(-.043+j*.01,-.088,.042),Vector3(.004,.026,.004),rubber).rotation.z=-.24
	block(Vector3(.049,-.087,.043),Vector3(.031,.021,.011),rubber)
	block(Vector3(.049,-.087,.05),Vector3(.021,.011,.006),amber)
	block(Vector3(-.024,.126,-.006),Vector3(.105,.025,.04),rubber)
	for j in 4:
		block(Vector3(-.056+.014*j,.103,.042),Vector3(.009,.006,.003),amber)
	for j in 9:
		block(Vector3(-.103,-.069+j*.015,0),Vector3(.011,.007,.072),rubber)
	var aerial=CylinderMesh.new()
	aerial.top_radius=.009
	aerial.bottom_radius=.012
	aerial.height=.087
	aerial.radial_segments=8
	part(aerial,Vector3(.072,.158,-.008),rubber)
	block(Vector3(.072,.141,-.008),Vector3(.024,.006,.024),steel)
	# The right hand wraps the housing. Carry the sleeve past the frame.
	rounded(Vector3(.126,-.041,-.014),Vector3(.123,.186,.145),cloth)
	rounded(Vector3(.183,-.21,-.018),Vector3(.154,.37,.165),field).rotation.z=.34
	rounded(Vector3(.142,-.125,-.002),Vector3(.14,.085,.153),rubber).rotation.z=.34
	for j in 3:
		rounded(Vector3(.12,.04-j*.032,.025),Vector3(.059,.041,.069),glove)
	rounded(Vector3(.103,-.04,.068),Vector3(.053,.117,.048),cloth).rotation.z=.52
	rounded(Vector3(.083,-.003,.071),Vector3(.051,.058,.044),glove).rotation.z=.52
	for i in 3:
		block(Vector3(.098+i*.004,-.024-i*.007,.092),Vector3(.026,.003,.002),glove).rotation.z=.52
	var vp=SubViewport.new()
	vp.size=Vector2i(320,260)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(vp)
	screen=preload("res://scripts/ui/lidar_screen.gd").new()
	screen.reader=self
	vp.add_child(screen)
	var glass=material("ffffff")
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture=vp.get_texture()
	glass.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var panel=QuadMesh.new()
	panel.size=Vector2(.164,.133)
	part(panel,Vector3(0,.012,.056),glass)
