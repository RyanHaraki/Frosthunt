extends Control

const Bomber=preload("res://scripts/world/strike_bomber.gd")
const Blast=preload("res://scripts/world/strike_blast.gd")
const WARNING=preload("res://audio/boundary/warning.wav")
const JET=preload("res://audio/boundary/jet.wav")
const BOOM=preload("res://audio/boundary/detonation.wav")
const Film=preload("res://scripts/world/strike_film.gd")
const GRACE=5.
const FlightSky=preload("res://scripts/world/strike_sky.gd")
const Wreckage=preload("res://scripts/world/strike_wreckage.gd")
# The local camera follows the mixed dialogue, engine and blast track.
const SCORE=preload("res://audio/boundary/security.wav")
const CABIN=4.5
const REAR=12.5
const BAY=17.5
const ALERT=18.
const DROP=21.
const LOOK_UP=DROP+.92
const PASS=DROP+3.5
const JET_CUE=22.4
const END=PASS+11.
var lens=ColorRect.new()
var soundtrack=AudioStreamPlayer.new()
var radio=AudioStreamPlayer.new()
var remaining=0.
var bearing=0.
var strikes={}
var eliminated={}
var muted_world=false
var latency=0.

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	lens.mouse_filter=MOUSE_FILTER_IGNORE
	lens.show_behind_parent=true
	lens.material=ShaderMaterial.new()
	lens.material.shader=preload("res://shaders/strike_lens.gdshader")
	lens.hide()
	add_child(lens)
	lens.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(radio)
	add_child(soundtrack)
	soundtrack.stream=SCORE
	soundtrack.volume_db=-1.

# Compatibility compiles shaders on first draw. Exercise the live camera cuts
# once during startup in a tiny isolated viewport, never in the player's world.
func warm_shaders(land):
	if DisplayServer.get_name()=="headless" or get_tree().has_meta("strike_prepared"):return
	get_tree().set_meta("strike_prepared",true)
	var preview=SubViewport.new()
	preview.size=Vector2i(128,128)
	preview.own_world_3d=true
	preview.msaa_3d=get_viewport().msaa_3d
	preview.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(preview)
	var camera=Camera3D.new()
	preview.add_child(camera)
	camera.environment=land.e
	preview.add_child(land.sun.duplicate())
	camera.position=Vector3(0,60,300)
	var sky=FlightSky.new()
	preview.add_child(sky)
	sky.setup()
	sky.advance(0.,camera)
	var wing=Bomber.new()
	preview.add_child(wing)
	wing.setup(Vector3.ZERO,Vector3.FORWARD)
	wing.position=Vector3(0,65,195)
	wing.payload.position=Vector3(0,50,195)
	var blast=Blast.new()
	preview.add_child(blast)
	blast.land=land
	blast.setup(Vector3.ZERO)
	blast.advance(1.)
	blast.light.omni_range=96.
	var ground=Wreckage.new()
	preview.add_child(ground)
	ground.warm_shaders(land)
	if land.tiles.has(Vector2i.ZERO):
		preview.add_child(land.tiles[Vector2i.ZERO].duplicate())
	var post=ColorRect.new()
	post.material=lens.material
	post.size=preview.size
	preview.add_child(post)
	RenderingServer.frame_post_draw.connect(preview.queue_free,CONNECT_ONE_SHOT)

# Leave the local film and voice chat on Master. Never mute a spectator.
func restore_world():
	if muted_world:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"World"),false)
		muted_world=false

func _exit_tree():
	restore_world()

func stop_audio():
	restore_world()
	for child in get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()
			child.stream=null

func warn(active):
	radio.stop()
	remaining=GRACE if active else 0.
	if active:
		radio.stream=WARNING
		radio.volume_db=-5.
		radio.play()
	queue_redraw()

func sound(stream,db,at=null):
	var player=AudioStreamPlayer.new() if at==null else AudioStreamPlayer3D.new()
	player.bus=&"World"
	add_child(player)
	if at!=null:
		player.global_position=at
		player.unit_size=32.
		player.max_distance=650.
	player.stream=stream
	player.volume_db=db
	player.finished.connect(player.queue_free)
	player.play()

func launch(world,id,at,forward):
	if eliminated.has(id):return
	eliminated[id]=true
	var local=id==multiplayer.get_unique_id()
	var film=null
	var sky=null
	if local:
		warn(false)
		film=Film.new()
		if not film.open():
			push_error("Cannot open reserve film")
			film=null
		sky=FlightSky.new()
		world.add_child(sky)
		sky.setup()
		var bus=AudioServer.get_bus_index(&"World")
		if bus>=0 and not AudioServer.is_bus_mute(bus):
			AudioServer.set_bus_mute(bus,true)
			muted_world=true
		latency=AudioServer.get_output_latency()
		soundtrack.play()
	var wing=Bomber.new()
	world.add_child(wing)
	wing.setup(at,forward)
	strikes[id]={cleared=null,sky=sky,wreckage=null,mask=world.cam.cull_mask,film=film,wing=wing,at=at,dir=forward,time=0.,blast=null,local=local}
	queue_redraw()

func filming():
	var s=strikes.get(multiplayer.get_unique_id())
	return s!=null and s.time<END

func advance(game,dt):
	if remaining>0.:
		remaining=maxf(.01,remaining-dt)
		var back=game.valley.return_point(game.pos)-game.pos
		bearing=atan2(back.x,-back.z)+game.yaw
		queue_redraw()
	for id in strikes.keys():
		var s=strikes[id]
		var prev=s.time
		if s.local and soundtrack.playing and DisplayServer.get_name()!="headless":
			var cursor=soundtrack.get_playback_position()+AudioServer.get_time_since_last_mix()-latency
			s.time=maxf(prev,cursor)
		else:
			s.time+=dt
		var t=s.time
		var fly:float
		if t<BAY:fly=-2.+(t-BAY)*.6
		elif t<DROP:fly=-2.+2.*(t-BAY)/(DROP-BAY)
		elif t<LOOK_UP:fly=t-DROP
		else:
			# Compress the descent at the camera cut. Preserve rack clearance.
			var progress=(t-LOOK_UP)/(PASS-LOOK_UP)
			fly=lerpf(LOOK_UP-DROP,Bomber.IMPACT,progress)
		if prev<PASS:s.wing.advance(minf(fly,Bomber.IMPACT),s.at)
		if not s.local and prev<JET_CUE and t>=JET_CUE:sound(JET,-12.,s.at)
		if t>=PASS:
			if s.cleared!=null:
				for item in s.cleared:
					item[0].set_instance_transform(item[1],item[2])
				s.cleared=null
			if not s.blast:
				s.blast=Blast.new()
				game.add_child(s.blast)
				s.blast.setup(s.at)
				if not s.local:sound(BOOM,-1.,s.at)
			if s.local:
				if not s.wreckage:
					s.wreckage=Wreckage.new()
					game.add_child(s.wreckage)
					s.wreckage.setup(game,s.at)
				s.wreckage.advance(t-PASS)
		if s.local:
			queue_redraw()
			var cam=game.cam
			var wing=s.wing
			if t>=LOOK_UP:
				s.film=null
			elif s.film and not s.film.present(t):
				push_error("Cannot read reserve film frame")
				s.film=null
			var prev_camera=s.get("last_view",cam.global_basis)
			lens.visible=t>=LOOK_UP and t<END
			lens.material.set_shader_parameter("clock",t)
			s.sky.visible=t<PASS and not s.film
			game.mist.visible=t>=PASS
			cam.fov=68.
			if t<LOOK_UP:
				# Keep a live chase angle as a fallback for a missing movie.
				cam.cull_mask=0 if s.film else Bomber.SKY_LAYER
				cam.position=wing.to_global(Vector3(24.,11.,39.))
				cam.look_at(wing.global_position)
			elif t<PASS:
				if game.others.has(id):game.others[id].hide()
				if s.cleared==null:s.cleared=clear_sightline(game.valley,s.at,wing.across)
				cam.cull_mask=s.mask|Bomber.SKY_LAYER
				cam.position=s.at+Vector3.UP*1.67
				var elapsed=t-LOOK_UP
				var lift=smoothstep(0.,.38,elapsed)
				var lock_on=smoothstep(2.4,3.6,fly)
				cam.fov=lerpf(69.,26.,lift)-19.*smoothstep(3.32,4.55,fly)+7.*smoothstep(5.85,6.95,fly)
				var focus=wing.payload.global_position+wing.across*26.*(1.-lock_on)
				var direction=(focus-cam.position).normalized()
				var horizon=(-wing.across+Vector3.UP*.095).normalized()
				cam.look_at(cam.position+horizon.slerp(direction,lift),wing.across)
				cam.rotate_object_local(Vector3.FORWARD,.016*sin(elapsed*7.)+.008*sin(elapsed*17.))
			else:
				cam.cull_mask=s.mask
				var eye=s.at-s.dir*128.
				eye.y=maxf(game.valley.h(eye.x,eye.z)+32.,s.at.y+48.)
				var age=t-PASS
				var shake=exp(-age*1.65)+.55*exp(-absf(age-4.)*2.)
				cam.position=eye+Vector3(sin(t*44.),cos(t*62.),sin(t*34.))*shake*2.6
				cam.look_at(s.at+Vector3.UP*(42.-39.*smoothstep(5.,9.,age)))
				cam.fov=68.+shake*6.
				game.fall_camera=cam.transform
			var pan=Vector2.ZERO
			if prev>=LOOK_UP and t<PASS:
				var aim=cam.global_basis.inverse()*prev_camera.z
				pan=Vector2(aim.x,-aim.y).limit_length(.085)
			lens.material.set_shader_parameter("pan",pan)
			s.last_view=cam.global_basis
			if s.sky.visible:s.sky.advance(t,cam)
		if s.blast:s.blast.advance(t-PASS)
		if t>=END:
			if s.local:
				restore_world()
				s.sky.queue_free()
			s.wing.queue_free()
			s.blast.queue_free()
			strikes.erase(id)

# Only move foliage crossing the shot. Restore it before the blast samples the forest.
func clear_sightline(land,at,across):
	var hidden=[]
	var radius=Vector3(64.,0,64.)
	var lo=land.tile(at-radius)
	var hi=land.tile(at+radius)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var tile=land.tiles.get(Vector2i(x,z))
			if not tile:continue
			for node in tile.get_children():
				if not node is MultiMeshInstance3D:continue
				var mm=node.multimesh
				if mm.mesh.get_aabb().size.y<1.:continue
				for i in mm.instance_count:
					var tr=mm.get_instance_transform(i)
					var delta=tr.origin-at
					var depth=-delta.dot(across)
					if depth< -7. or depth>61.:continue
					var lateral=absf(delta.dot(across.cross(Vector3.UP)))
					if lateral>6.8+maxf(0.,depth)*.055:continue
					hidden.append([mm,i,tr])
					mm.set_instance_transform(i,tr.translated(Vector3.DOWN*200.))
	return hidden

func _draw():
	var strike=strikes.get(multiplayer.get_unique_id())
	var font=ThemeDB.fallback_font
	var x=size.x*.5
	var y=size.y*.13
	if remaining>0.:
		draw_rect(Rect2(x-177,y-26,354,52),Color("100f0dd9"))
		draw_rect(Rect2(x-177,y+24,354*remaining/GRACE,2),Color("ff903e"))
		draw_string(font,Vector2(x-110,y+6),"RETURN TO RESERVE    %02d s"%ceili(remaining),HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("ffe2b0"))
		draw_set_transform(Vector2(x-144,y),bearing)
		draw_colored_polygon(PackedVector2Array([Vector2(0,-14),Vector2(11,10),Vector2(0,5),Vector2(-11,10)]),Color("ffb75c"))
	elif strike:
		var t=strike.time
		if strike.film:
			var movie=strike.film.texture
			var extent=movie.get_size()
			var scaled=extent*minf(size.x/extent.x,size.y/extent.y)
			draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
			draw_texture_rect(movie,Rect2((size-scaled)*.5,scaled),false)
		var line=""
		if t>=CABIN+.28 and t<CABIN+2.95:line="You’re kidding. How far out are we?"
		elif t>=CABIN+4.35 and t<CABIN+7.1:line="Two miles. Let’s get this motherfucker."
		elif t>=ALERT and t<ALERT+2.65:line="TACTICAL NUKE INCOMING!"
		elif t>=PASS-.045 and t<PASS+.67:
			draw_rect(Rect2(Vector2.ZERO,size),Color(1.,.94,.76,1.-smoothstep(PASS,PASS+.66,t)))
		elif t>=PASS+7.04 and t<PASS+8.68:line="Boundary violation resolved."
		elif t>=PASS+8.68 and t<PASS+10.55:line="B-2 returning to base."
		if line!="":
			var base=Vector2(0,size.y*.88)
			draw_string_outline(font,base,line,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,6,Color.BLACK)
			draw_string(font,base,line,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,Color.WHITE)
