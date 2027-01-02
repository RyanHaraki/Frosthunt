extends Control

const Bomber=preload("res://scripts/world/strike_bomber.gd")
const Blast=preload("res://scripts/world/strike_blast.gd")
const WARNING=preload("res://audio/boundary/warning.wav")
const JET=preload("res://audio/boundary/jet.wav")
const BOOM=preload("res://audio/boundary/detonation.wav")
const Cockpit=preload("res://scripts/world/strike_cockpit.gd")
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

func stop_audio():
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
	var cabin=null
	var sky=null
	if local:
		warn(false)
		cabin=Cockpit.new()
		world.add_child(cabin)
		cabin.setup()
		cabin.hide()
		sky=FlightSky.new()
		world.add_child(sky)
		sky.setup()
		soundtrack.play()
	var wing=Bomber.new()
	world.add_child(wing)
	wing.setup(at,forward)
	strikes[id]={sky=sky,wreckage=null,mask=world.cam.cull_mask,cabin=cabin,wing=wing,at=at,dir=forward,time=0.,blast=null,local=local}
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
			var cursor=soundtrack.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()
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
		if fly<8.:s.wing.advance(fly,s.at)
		if not s.local and prev<JET_CUE and t>=JET_CUE:sound(JET,-12.,s.at)
		if t>=PASS:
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
			s.cabin.visible=t>=CABIN and t<REAR
			lens.visible=t<END
			lens.material.set_shader_parameter("clock",t)
			lens.material.set_shader_parameter("portrait",1. if s.cabin.visible else 0.)
			s.sky.visible=t<PASS and not s.cabin.visible
			cam.cull_mask=Bomber.SKY_LAYER if s.sky.visible else s.mask
			game.mist.visible=t>=PASS
			cam.fov=68.
			if t<CABIN:
				cam.position=wing.global_position+wing.across*(45.-t*8.)+s.dir*44.+Vector3.UP*(21.+4.*t)
				cam.fov=44.
				cam.look_at(wing.global_position+wing.across*3.)
			elif t<REAR:
				s.cabin.advance((t-CABIN)*.75,cam)
			elif t<BAY:
				var burn=(t-REAR)*.6
				cam.position=wing.to_global(Vector3(16.-burn*6.,6.+burn,29.+burn*burn*6.))
				cam.fov=51.
				cam.look_at(wing.to_global(Vector3(0.,0.,4.)))
				cam.rotate_object_local(Vector3.FORWARD,.008*sin(burn*41.))
			elif t<LOOK_UP:
				var open=clampf((t-BAY)/(DROP-BAY),0.,1.)
				var fall=maxf(0.,t-DROP)
				cam.position=wing.to_global(Vector3(3.-2.9*open+fall*2.,-8.+2.3*open-5.*fall,5.-5.*open))
				cam.look_at(wing.payload.global_position,wing.global_basis.z)
				cam.fov=52.
			elif t<PASS:
				cam.position=s.at+Vector3.UP*1.67
				cam.cull_mask=Bomber.SKY_LAYER
				cam.fov=lerpf(17.,33.,smoothstep(1.8,3.85,fly))-21.*smoothstep(4.,6.5,fly)
				# Track the falling object and let the jet cross the frame.
				var focus=wing.payload.global_position+wing.across*39.*(1.-smoothstep(3.05,4.65,fly))
				focus.y=maxf(focus.y,cam.position.y+1.)
				cam.look_at(focus,wing.across)
			else:
				cam.cull_mask=s.mask
				var eye=s.at-s.dir*100.
				eye.y=maxf(game.valley.h(eye.x,eye.z)+32.,s.at.y+48.)
				var age=t-PASS
				var shake=exp(-age*1.65)+.55*exp(-absf(age-4.)*2.)
				cam.position=eye+Vector3(sin(t*44.),cos(t*62.),sin(t*34.))*shake*2.6
				cam.look_at(s.at+Vector3.UP*(34.-31.*smoothstep(5.,9.,age)))
				cam.fov=68.+shake*6.
				game.fall_camera=cam.transform
			if s.sky.visible:s.sky.advance(t,cam)
		if s.blast:s.blast.advance(t-PASS)
		if t>=END:
			if s.local:
				s.cabin.queue_free()
				s.sky.queue_free()
			s.wing.queue_free()
			s.blast.queue_free()
			strikes.erase(id)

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
		var line=""
		if t>=CABIN and t<REAR:
			line="You’re kidding. How far out are we?" if t<CABIN+4. else "Two miles. We’re cleared to go."
		elif t>=ALERT and t<ALERT+2.65:line="TACTICAL NUKE INCOMING!"
		elif t>=PASS and t<PASS+.67:
			draw_rect(Rect2(Vector2.ZERO,size),Color(1.,.94,.76,1.-smoothstep(PASS,PASS+.66,t)))
		elif t>=PASS+7. and t<PASS+10.55:line="Boundary violation resolved."
		if line!="":
			var base=Vector2(0,size.y*.88)
			draw_string_outline(font,base,line,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,6,Color.BLACK)
			draw_string(font,base,line,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,Color.WHITE)
