extends Node3D
# The host supplies one position per detected animal. Never follow it live.
# Keys are Vector2i(0, raptor slot) or Vector2i(1, wildlife ID).
var contacts={}
signal contact_added
var ping_audio:AudioStreamPlayer
var pending_pings=[]
var ping_busy=false

func add_contact(key,at:Vector3):
	if contacts.has(key):return
	contacts[key]=at
	contact_added.emit()
	if ping_audio:
		pending_pings.append(key)
		if not ping_busy:play_next_ping()

# Separate simultaneous returns so a batch never stacks into a loud chord.
func play_next_ping():
	ping_busy=false
	while not pending_pings.is_empty():
		if contacts.has(pending_pings.pop_front()):
			ping_busy=true
			ping_audio.play()
			return

func contact_tone():
	var tone=AudioStreamWAV.new()
	tone.format=AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate=22050
	var pcm=PackedByteArray()
	pcm.resize(2*1764)
	for i in 1764:
		var t=i/22050.
		var env=smoothstep(0.,.003,t)*exp(-44.*t)*(1.-smoothstep(.06,.08,t))
		var phase=TAU*(820.*t-450.*t*t)
		pcm.encode_s16(i*2,int(26000.*env*(sin(phase)+.15*sin(2.*phase))))
	tone.data=pcm
	return tone

const PRINT_LIFE=preload("res://scripts/world/trails.gd").LIFE
const RANGE=120.
const COOLDOWN=10.
var ready_at=0.
const SWEEP=2.4
const LIFE=6.
var age=LIFE
var lift=0.
var origin=Vector3.ZERO
var hits=[]
# All live trails can glow. Only unobstructed live trails supply a bearing.
var visible_hits=[]
var direction=null
var samples=0
var dismissed=false
var held=false
var screen
var chirp
const BURSTS=[
	preload("res://audio/scanner/burst1.wav"),
	preload("res://audio/scanner/burst2.wav"),
	preload("res://audio/scanner/burst3.wav"),
	preload("res://audio/scanner/burst4.wav"),
]
var burst_bag=[]
var last_burst=-1
var sweep_audio:AudioStreamPlayer
var sounded=false
var display_clock=0.
var cloud=MeshInstance3D.new()
var traces
var records

func setup(_land,trails):
	# Draw before transparent footprints, after opaque terrain and foliage.
	cloud.mesh=QuadMesh.new()
	cloud.mesh.size=Vector2(2,2)
	cloud.extra_cull_margin=1024
	cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.material_override=ShaderMaterial.new()
	cloud.material_override.shader=preload("res://shaders/lidar.gdshader")
	cloud.material_override.render_priority=-120
	cloud.hide()
	get_parent().add_child(cloud)
	records=trails
	traces=trails.multimesh.mesh.material
	hide()
	if DisplayServer.get_name()=="headless":return
	# One local voice per reader. A rapid second sweep replaces the echo.
	sweep_audio=AudioStreamPlayer.new()
	sweep_audio.bus=&"World"
	add_child(sweep_audio)
	sweep_audio.volume_db=-9.
	ping_audio=AudioStreamPlayer.new()
	ping_audio.bus=&"World"
	add_child(ping_audio)
	ping_audio.stream=contact_tone()
	ping_audio.volume_db=-15.
	ping_audio.finished.connect(play_next_ping)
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
	# Compile the handheld and depth pass during startup. The first trigger
	# otherwise stalls on both shader variants on macOS OpenGL.
	cloud.show() # strength defaults to zero
	scale=Vector3.ONE*.0001
	position=Vector3(0.,0.,-.5)
	show()
	RenderingServer.frame_post_draw.connect(finish_warmup,CONNECT_ONE_SHOT)

func finish_warmup():
	if age>=LIFE:
		hide()
		cloud.hide()

var pending=[]
var scan_eye
func collect(land,marks,eye,now):
	scan_eye=eye
	pending.clear()
	hits.clear()
	visible_hits.clear()
	for e in marks:
		if e[4]!=0. or not records.active(e) or (is_finite(e[6]) and now-e[6]>=PRINT_LIFE):continue
		var offset=Vector2(e[0]-origin.x,e[1]-origin.z)
		if offset.length_squared()>RANGE*RANGE:continue
		var ground=land.ground(e[0],e[1])
		if ground.distance_to(origin)>RANGE:continue
		visible_hits.append(e)
		pending.append([ground.distance_to(origin),e,ground])
	pending.sort_custom(func(a,b):return a[0]>b[0])
	check_returns(land)

func forget_retired():
	visible_hits=visible_hits.filter(func(e):return records.active(e))
	pending=pending.filter(func(hit):return records.active(hit[1]))
	hits=hits.filter(func(hit):return records.active(hit[1]))
	resolve(sweep_radius())

func sweep_radius(seconds=age):
	var progress=clampf((seconds-.18)/SWEEP,0.,1.)
	return RANGE*progress*(.22+.78*progress)

# Process closest first during the lift and sweep. Limit line tests per
# frame even when a pack has left hundreds of tracks in the same valley.
func check_returns(land):
	var deadline=Time.get_ticks_usec()+650
	while not pending.is_empty():
		var hit=pending.pop_back()
		if land.clear_line(scan_eye,hit[2]+Vector3.UP*.07):
			hits.append(hit)
		if Time.get_ticks_usec()>=deadline:break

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

func next_burst():
	if burst_bag.is_empty():
		burst_bag=range(BURSTS.size())
		burst_bag.shuffle()
		if burst_bag.back()==last_burst:
			burst_bag.push_front(burst_bag.pop_back())
	last_burst=burst_bag.pop_back()
	return BURSTS[last_burst]

func pulse(game):
	var t=game.tracking
	if t.reading!=null or t.candidate!=null or t.carcass!=null:
		game.overlay.notice=t.track(game.pos)
		game.overlay.timeout=game.elapsed+1.5
	dismissed=false
	held=true
	if game.elapsed<ready_at:return false
	contacts.clear()
	ready_at=game.elapsed+COOLDOWN
	origin=game.pos
	cloud.material_override.set_shader_parameter("source",origin)
	cloud.material_override.set_shader_parameter("eye_height",game.cam.global_position.y-origin.y)
	age=0.
	traces.set_shader_parameter("sweep_height",origin.y)
	sounded=false
	collect(game.valley,game.trails.marks_in_area(origin,game.elapsed,RANGE),game.cam.global_position,game.elapsed)
	resolve(0.)
	game.trails.next_update=0.
	var burst=next_burst()
	if sweep_audio:
		sweep_audio.stream=burst
		sweep_audio.play()
	return true

func lower():
	held=false

func dismiss():
	held=false
	dismissed=true

func advance(game,live,dt):
	if game.elapsed>=ready_at:contacts.clear()
	if age>=LIFE and lift<=0. and not held:return
	if not live or origin.distance_to(game.pos)>24.:
		pending_pings.clear()
		if ping_busy:
			ping_audio.stop()
			ping_busy=false
		held=false
		age=LIFE
		if sweep_audio and sweep_audio.playing:sweep_audio.stop()
	age=minf(LIFE,age+dt)
	var radius=sweep_radius()
	var reveal=1.-smoothstep(4.3,LIFE,age)
	if age<LIFE:
		if not pending.is_empty():check_returns(game.valley)
		resolve(radius)
		if samples>0 and not sounded:
			sounded=true
			game.sample_sound(chirp,origin,true,-20.,1.32)
	if age>=LIFE:visible_hits.clear()
	var sweep=Vector4(origin.x,origin.z,radius,reveal)
	var intensity=smoothstep(.09,.32,age)*(1.-smoothstep(SWEEP+.18,SWEEP+.95,age))
	# The pulse belongs to the world even when the handheld is stowed.
	cloud.visible=live and intensity>0.
	if cloud.visible:
		var mat=cloud.material_override
		mat.set_shader_parameter("radius",radius)
		mat.set_shader_parameter("reach",RANGE)
		mat.set_shader_parameter("strength",intensity)
	traces.set_shader_parameter("sweep",sweep)
	if game.snow_tracks:game.snow_tracks.set_sweep(origin,radius,reveal)
	if not game.overlay.opened and Input.is_mouse_button_pressed(2):dismiss()
	var up=live and not dismissed and game.gear!=2 and (held or age<SWEEP+.75)
	lift=move_toward(lift,1. if up else 0.,dt*4.8)
	visible=lift>0. and live and not game.overlay.opened and game.gear!=2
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
		screen.viewer=game.pos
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

var arms
func build():
	var rubber=material("252621")
	var glove=arms.surface("glove",true)
	var steel=material("8d8972")
	var field=material("636648",true)
	var cloth=arms.surface("binding",true)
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
	rounded(Vector3(.183,-.21,-.018),Vector3(.154,.37,.165),arms.surface("sleeve",true)).rotation.z=.34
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
